class_name Typing
extends Control
# A field to type in, for the name and the chat. The real keyboard always works. Opened with a
# gamepad there is also a keyboard on the screen, which the gamepad moves around on.

signal done(text: String)
signal cancelled

const ROWS := ["1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm,.?", "-_!:;/()@+"]
const LAST := ["Shift", "Space", "Delete", "Done"]
const KEY := 54
const WIDE := 560
const BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START, JOY_BUTTON_BACK]
const SIDES := {"left": Vector2i(-1, 0), "right": Vector2i(1, 0), "up": Vector2i(0, -1), "down": Vector2i(0, 1)}

var controls: Controls
var by_pad := false
var field := LineEdit.new()
var keys := []          # rows of panels
var at := Vector2i(0, 1)
var upper := false
var held := {}
var repeat := 0
var fresh := true       # the key that opened this may still be down
var over := false

static func tall(pad: bool) -> float:
	return 90.0 + (6 * 46 if pad else 0)

func setup(the_controls: Controls, pad: bool, title: String, text: String, most: int) -> void:
	controls = the_controls
	by_pad = pad
	var back := Ui.panel(self, Rect2(0, 0, WIDE, tall(pad)), Ui.style(Color(Ui.INK, 0.94)), Vector2.ZERO)
	Ui.label(back, title, 17, Rect2(12, 4, WIDE - 24, 26), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	field.max_length = most
	field.text = text
	field.context_menu_enabled = false
	field.add_theme_font_size_override("font_size", 22)
	Ui.place(back, field, Rect2(10, 34, WIDE - 20, 46), Vector2.ZERO)
	field.text_submitted.connect(func(_t): finish(true))
	if pad:
		for y in ROWS.size() + 1:
			var row := []
			var names: Array = Array(ROWS[y].split("")) if y < ROWS.size() else LAST
			var w: float = (WIDE - 20.0) / names.size()
			for x in names.size():
				var p := Ui.panel(back, Rect2(10 + x * w + 2, 88 + y * 46, w - 4, 42), Ui.style(Ui.GRAY), Vector2.ZERO)
				Ui.label(p, names[x], 20, Rect2(0, 0, w - 4, 42), Vector2.ZERO)
				row.append(p)
			keys.append(row)
		paint()
	held = pressed()
	field.grab_focus()
	field.edit()
	field.caret_column = text.length()

func finish(ok: bool) -> void:
	if over:
		return
	over = true
	if ok:
		done.emit(field.text)
	else:
		cancelled.emit()

func _input(e: InputEvent) -> void:
	if over:
		return
	if e is InputEventJoypadButton or e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()   # or it would move the focus away
	elif e is InputEventKey:
		if e.physical_keycode == KEY_ESCAPE and e.pressed:
			get_viewport().set_input_as_handled()
			finish(false)
		elif fresh and e.is_echo():
			get_viewport().set_input_as_handled()
		elif e.pressed:
			fresh = false

func pressed() -> Dictionary:
	var out := {}
	var p := controls.pad()
	for b in BUTTONS:
		out[b] = p >= 0 and Input.is_joy_button_pressed(p, b)
	for d in SIDES:
		var axis := JOY_AXIS_LEFT_X if d in ["left", "right"] else JOY_AXIS_LEFT_Y
		out[d] = p >= 0 and (Input.is_joy_button_pressed(p, Controls.DPAD[d]) or Input.get_joy_axis(p, axis) * (1 if d in ["right", "down"] else -1) > 0.55)
	return out

func _physics_process(_dt: float) -> void:
	if by_pad and not over:
		steer(pressed())

# Holding a direction or delete repeats it.
func steer(now: Dictionary) -> void:
	var any := false
	for k in now:
		any = any or (now[k] and (k is String or k == JOY_BUTTON_B))
	repeat = repeat + 1 if any else 0
	var again := repeat > 22 and repeat % 5 == 0
	var was := held
	held = now
	for k in now:
		if not now[k] or (was.get(k, false) and not (again and (k is String or k == JOY_BUTTON_B))):
			continue
		if k is String:
			move(SIDES[k])
			continue
		match k:
			JOY_BUTTON_A: press()
			JOY_BUTTON_B: delete()
			JOY_BUTTON_X: insert(" ")
			JOY_BUTTON_Y: shift()
			JOY_BUTTON_START: finish(true)
			JOY_BUTTON_BACK: finish(false)
		if over:
			return

func move(by: Vector2i) -> void:
	var y := posmod(at.y + by.y, keys.size())
	var x := at.x
	if y != at.y:   # the last row has fewer, wider keys
		x = int((x + 0.5) * keys[y].size() / keys[at.y].size())
	at = Vector2i(posmod(x + by.x, keys[y].size()), y)
	paint()

func press() -> void:
	if at.y < ROWS.size():
		var c: String = ROWS[at.y][at.x]
		insert(c.to_upper() if upper else c)
		if upper:
			shift()
		return
	match LAST[at.x]:
		"Shift": shift()
		"Space": insert(" ")
		"Delete": delete()
		"Done": finish(true)

func insert(c: String) -> void:
	field.insert_text_at_caret(c)

func delete() -> void:
	if field.caret_column > 0:
		field.delete_char_at_caret()

func shift() -> void:
	upper = not upper
	paint()

func paint() -> void:
	for y in keys.size():
		for x in keys[y].size():
			var on := Vector2i(x, y) == at
			keys[y][x].add_theme_stylebox_override("panel", Ui.style(Ui.LIGHT if on else (Color(0.5, 0.5, 0.5) if upper and y == ROWS.size() and x == 0 else Ui.GRAY)))
			var l: Label = keys[y][x].get_child(0)
			l.add_theme_color_override("font_color", Ui.INK if on else Color.WHITE)
			if y < ROWS.size():
				l.text = ROWS[y][x].to_upper() if upper else ROWS[y][x]
