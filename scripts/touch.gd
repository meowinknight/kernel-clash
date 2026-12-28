class_name Touch
extends Control
# Buttons on the screen of a phone. They pretend to be the first gamepad, so everything that works with one
# works with them: fights, menus and the keyboard for names. A real gamepad hides them.

const BUTTONS := {   # from the bottom right corner, and how big
	"light": [Vector2(-265, -150), 66], "heavy": [Vector2(-125, -215), 66], "jump": [Vector2(-130, -75), 62], "special": [Vector2(-262, -298), 60],
	"block": [Vector2(-405, -95), 56], "dash": [Vector2(-405, -225), 48], "normal": [Vector2(-118, -352), 40]}
const PAUSE := Vector2(0, 104)   # from the top middle
const REACH := 92.0              # how far the stick goes
const HOME := Vector2(190, -170) # where it waits, from the bottom left corner

var app: Node
var fingers := {}        # finger -> "stick", or the button it is on
var from := Vector2.ZERO # where the stick was put down
var to := Vector2.ZERO
var down := {}           # button -> true

static func wanted() -> bool:
	return OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	use(true)

func use(on: bool) -> void:
	visible = on
	app.controls[0].forced_pad = 0 if on else -1

func fighting() -> bool:
	return app.screen == "fight" and not app.paused and app.duel != null and app.duel.phase != "match"

func shown() -> Dictionary:
	if fighting():
		return BUTTONS
	if app.screen == "select":   # between the two fighters, away from their pictures
		var mid := Vector2(-size.x / 2, -size.y)
		return {"special": [mid + Vector2(0, 150), 46], "ult": [mid + Vector2(0, 262), 46], "jump": [mid + Vector2(0, 386), 56]}
	return {"jump": BUTTONS.jump, "special": BUTTONS.light}   # yes and no

# In menus the rows themselves are the buttons.
func needs_stick() -> bool:
	return fighting() or app.screen in ["lobbies", "setup", "waiting"] or app.online.typing != null or app.screen == "select" and app.mode == "online"

func place(b: String) -> Vector2:
	return Vector2(size.x / 2, 0) + PAUSE if b == "pause" else size + shown()[b][0]

func button_at(p: Vector2) -> String:
	if app.screen == "fight" and p.distance_to(place("pause")) < 44:
		return "pause"
	var best := ""
	var near := INF
	for b in shown():
		var away: float = p.distance_to(place(b)) / shown()[b][1]
		if away < minf(near, 1.35):
			best = b
			near = away
	return best

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton and e.device == 0 and not e.has_meta("touch") and e.pressed:
		use(false)
	elif e is InputEventScreenTouch:
		if not visible:
			use(true)
		if e.pressed:
			var p := local(e.position)
			var b := button_at(p)
			if b == "" and tap(p):
				return
			if b != "":
				fingers[e.index] = b
			elif needs_stick() and p.x < size.x * 0.45 and "stick" not in fingers.values():
				fingers[e.index] = "stick"
				from = p
				to = p
		else:
			fingers.erase(e.index)
		tell()
	elif e is InputEventScreenDrag and fingers.has(e.index):
		var p := local(e.position)
		if fingers[e.index] == "stick":
			to = p
			if to.distance_to(from) > REACH * 1.3:   # follows a thumb that wanders off
				from = to + (from - to).limit_length(REACH * 1.3)
		elif fighting():   # slides from one button to the next
			fingers[e.index] = button_at(p) if button_at(p) != "pause" else ""
		tell()

func local(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * p

# Straight onto a row of a menu.
func tap(p: Vector2) -> bool:
	if app.screen == "select" and app.mode != "online":   # a fighter's picture: choose, and once more to take it
		for i in app.cards.size():
			if app.cards[i].get_global_rect().has_point(p):
				var who := 0 if not app.locked[0] else 1
				if app.locked[who]:
					return true
				if app.picks[who] == i:
					app.locked[who] = true
					app.models[who].flash = 0.7
				app.picks[who] = i
				app.sfx.play("ok" if app.locked[who] else "move")
				app.paint_select()
				return true
	if not app.asking.is_empty() or app.items.is_empty() or app.screen == "fight" and not app.paused:
		return false
	for i in app.items.size():
		var it: Dictionary = app.items[i]
		if not is_instance_valid(it.box) or not it.box.is_visible_in_tree():
			continue
		var r: Rect2 = it.box.get_global_rect()
		if r.has_point(p):
			app.cursor = i
			app.sfx.play("ok")
			if it.adjust:
				it.adjust.call(1 if p.x > r.get_center().x else -1)
				app.paint_menu()
			elif it.action:
				it.action.call()
			else:
				app.paint_menu()
			return true
	return false

func stick() -> Vector2:
	var v := (to - from) / REACH if "stick" in fingers.values() else Vector2.ZERO
	return v.limit_length(1.0) if v.length() > 0.2 else Vector2.ZERO

# Whatever changed, as a gamepad would say it.
func tell() -> void:
	var s := stick()
	axis(JOY_AXIS_LEFT_X, s.x)
	axis(JOY_AXIS_LEFT_Y, s.y)
	axis(JOY_AXIS_RIGHT_X, s.x)   # aims Kiki's line and Larry's plane too
	axis(JOY_AXIS_RIGHT_Y, s.y)
	var now := {}
	for b in fingers.values():
		if b not in ["", "stick"]:
			now[b] = true
	for b in down:   # a quick tap is still a press for everyone who looks once per frame
		if not now.has(b) and Engine.get_physics_frames() - since.get(b, 0) < SHORTEST:
			now[b] = true
			late = true
	for b in now.keys() + down.keys():
		if now.has(b) == down.has(b):
			continue
		var code: int = JOY_BUTTON_START if b == "pause" else Controls.pads.get(b, [JOY_BUTTON_DPAD_UP])[0]
		if not fighting() and b != "pause":
			code = {"jump": JOY_BUTTON_A, "ult": JOY_BUTTON_DPAD_UP}.get(b, JOY_BUTTON_B)
		if now.has(b):
			held[b] = code
			since[b] = Engine.get_physics_frames()
			Input.vibrate_handheld(12)
		else:
			code = held.get(b, code)   # the screen may be another one by now
		send(code, now.has(b))
	down = now
	queue_redraw()

const SHORTEST := 4   # frames
var held := {}
var since := {}      # when it went down
var late := false    # something is let go a bit later

func send(code: int, pressed: bool) -> void:
	if code >= Controls.TRIGGER:
		axis(code - Controls.TRIGGER, 1.0 if pressed else 0.0)
		return
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = code as JoyButton
	e.pressed = pressed
	e.set_meta("touch", true)
	Input.parse_input_event(e)

func axis(which: int, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = which as JoyAxis
	e.axis_value = value
	Input.parse_input_event(e)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and app:   # Android's own back
		var code := JOY_BUTTON_START if app.screen == "fight" else JOY_BUTTON_B
		send(code, true)
		await get_tree().create_timer(0.08).timeout
		send(code, false)
	elif what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and not fingers.is_empty():
		fingers.clear()
		tell()

func _physics_process(_dt: float) -> void:
	if late:
		late = false
		tell()

func _process(_dt: float) -> void:
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var on: bool = "stick" in fingers.values()
	var mid := from if on else Vector2(0, size.y) + HOME
	if on or needs_stick():
		draw_circle(mid, REACH, Color(1, 1, 1, 0.10), true, -1, true)
		draw_arc(mid, REACH, 0, TAU, 48, Color(1, 1, 1, 0.35), 3, true)
		draw_circle(mid + stick() * REACH, 40, Color(1, 1, 1, 0.55 if on else 0.28), true, -1, true)
	for b in shown():
		var r: float = shown()[b][1]
		var c: Color = Duel.BUTTON_COLORS.get(b, Color(0.8, 0.8, 0.85))
		var text: String = b if fighting() else {"jump": "OK", "ult": "Ult"}.get(b, "Back")
		if b == "normal":
			text = "sp."
		draw_circle(place(b), r, Color(c, 0.6 if down.has(b) else 0.2), true, -1, true)
		draw_arc(place(b), r, 0, TAU, 48, Color(c, 0.85), 3, true)
		var pt := 20 if r > 45 else 17
		draw_string_outline(font, place(b) + Vector2(-r, 7), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2, pt, 6, Color(0, 0, 0, 0.7))
		draw_string(font, place(b) + Vector2(-r, 7), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2, pt, Color.WHITE)
	if app.screen == "fight":
		var p := place("pause")
		draw_circle(p, 26, Color(0, 0, 0, 0.35), true, -1, true)
		for n in 2:
			draw_rect(Rect2(p + Vector2(-9 + n * 11, -11), Vector2(7, 22)), Color(1, 1, 1, 0.8))
