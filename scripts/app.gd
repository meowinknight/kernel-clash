extends Node3D
# The game shell: title menu, character select, matches, pause menu and camera.

const LEVELS := ["Easy", "Normal", "Hard"]
const MAPS := Maps.NAMES + ["Random"]
const CARD := Vector2(105, 98)   # on the select screen, with the gap to the next one
const CARD_ROWS := 2
const ABOUT := Vector2(286, 420)  # room for the text about a fighter

var stage := Stage.new()
var cam := Camera3D.new()
var layer := CanvasLayer.new()
var sfx := Sfx.new()
var controls := [Controls.new(0), Controls.new(1)]
var faces := {}
var screen := ""        # title, options, howto, lobbies, setup, waiting, select, fight
var ui: Control         # everything belonging to the current screen
var hud: Hud
var duel: Duel
var mode := "cpu"       # cpu, arcade, versus, training, tutorial, online
var level := 1
var map := 0
var items := []         # current menu: [label, text callable, action callable, adjust callable]
var cursor := 0
var paused := false
var touch: Touch         # only on a phone
var pickups := false
var ladder := []        # arcade: opponents left, the current one first
var beaten := 0
var pause_ui: Control
var picks := [0, 1]
var locked := [false, false]
var ult_picks := [0, 0]
var view_held := false
var cards := []
var tags := []
var infos := []
var models := [null, null]
var select_wait := 0
var clock := 0.0
var fade: ColorRect
var online := Online.new(self)
var dummy := Dummy.new()
var tutorial := Tutorial.new()
var updater := Updater.new()
var news: Label          # above the fighters of the title menu: there is an update
var leave := Callable()  # what the back button does in the current menu
var sheet: Control       # the page of the options that is open
var asking := {}         # the options wait for a key or button: {who, action, pad}
var said: Label          # what the last change did

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		Controls.entered = what == NOTIFICATION_APPLICATION_FOCUS_IN

func _ready() -> void:
	Made.load_all()
	updater.changed.connect(func():
		if screen == "title":
			paint_menu()
			news.text = updater.news())
	updater.said.connect(func(text):
		if screen in ["title", "lobbies"]:
			toast(text, 660))
	add_child(updater)
	Engine.physics_ticks_per_second = 60
	add_child(stage)
	add_child(cam)
	cam.fov = 42
	add_child(sfx)
	add_child(layer)
	Settings.read(sfx)
	fade = ColorRect.new()
	fade.color = Ui.INK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.z_index = 10
	layer.add_child(fade)
	if Touch.wanted():
		var over_all := CanvasLayer.new()
		over_all.layer = 50
		add_child(over_all)
		touch = Touch.new()
		touch.app = self
		over_all.add_child(touch)
	for id in Roster.ORDER:
		faces[id] = portrait(id)
	show_title()
	if not Made.problems.is_empty():
		toast("Left out: " + ", ".join(Made.problems), 660)
	var args := OS.get_cmdline_user_args()
	var at := args.find("--try")   # from the fighter forge: straight into training
	if at >= 0 and at + 1 < args.size() and args[at + 1] in Roster.ORDER:
		picks[0] = Roster.ORDER.find(args[at + 1])
		mode = "training"
		start_match()

# Render a fighter's head once into a texture for cards and the HUD.
func portrait(id: String) -> Texture2D:
	var v := SubViewport.new()
	v.size = Vector2i(192, 192)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var rig := Rig.new()
	v.add_child(rig)
	rig.setup(id)
	rig.rotation.y = rig.view(0.5)
	rig.pose("menu", 1.0, 0.0, 0.0)
	var at := rig.skel.global_transform * rig.skel.get_bone_global_pose(rig.bone(rig.info.head)).origin
	var top: float = Roster.DATA[id].height + rig.pivot.position.y
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = maxf((top - at.y) * 1.5, 0.95)
	c.position = Vector3(at.x + 0.05, (at.y + top) / 2 - 0.04, 5)
	if rig.info.get("all_face", false):   # Puffy is one big head
		c.size = Roster.DATA[id].height * 1.25
		c.position = Vector3(0, top - Roster.DATA[id].height * 0.52, 5)
	if rig.paper:   # all of the head, with the horns
		c.size = 1.3
		c.position = Vector3(at.x + 0.12, 1.12, 5)
		if not rig.paper.long():
			c.size = 1.2
			c.position = Vector3(at.x, at.y + rig.paper.body.position.y - 0.02, 5)
		if id == "geeko":
			c.size = 1.0
			c.position = Vector3(at.x + 0.24, at.y - 0.06, 5)
	v.add_child(c)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.7
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 35, 0)
	v.add_child(sun)
	return v.get_texture()

func change(to: String) -> void:
	screen = to
	online.stop_typing()
	paused = false
	asking = {}
	leave = Callable()
	pause_ui = null
	if ui:
		ui.queue_free()
	if duel:
		duel.queue_free()
		duel = null
	stage.show_arena(null)
	stage.show_boot(-1.0)
	stage.darken(0.0)
	hud = null
	for i in 2:
		if models[i]:
			models[i].queue_free()
			models[i] = null
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	items = []
	cursor = 0
	for c in controls:
		c.split = false
	fade.color.a = 1.0

func stand(i: int, id: String, x: float, turn: float) -> void:
	if models[i]:
		if models[i].get_meta("id") == id:
			return
		models[i].queue_free()
	var r := Rig.new()
	add_child(r)
	r.setup(id)
	r.set_meta("id", id)
	r.position.x = x * (0.55 if id == "geeko" else 0.72 if id in ["ferris", "puffy"] or r.paper and r.paper.long() else 1.0)   # they are wide, and there is text next to them
	r.rotation.y = r.view(turn)
	models[i] = r

# ---- menus ----

func menu(parent: Control, entries: Array, top: float, left: float, anchor: Vector2, wide := 400, pitch := 56, more := false) -> void:
	if not more:   # otherwise these are added to the menu that is there
		items = []
		cursor = 0
		leave = Callable()
	for n in entries.size():
		var e: Array = entries[n]
		var box := Ui.panel(parent, Rect2(left, top + n * pitch, wide, pitch - 6), Ui.style(Ui.GRAY), anchor)
		var l := Ui.label(box, "", 26, Rect2(22, 0, wide - 40, pitch - 6), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
		var side: Label = Ui.label(box, "", 24, Rect2(wide / 2.0, 0, wide / 2.0 - 22, pitch - 6), Vector2.ZERO, HORIZONTAL_ALIGNMENT_RIGHT) if e.size() > 3 else null
		items.append({"box": box, "label": l, "side": side, "value": e[3] if side else null, "text": e[0], "action": e[1], "adjust": e[2] if e.size() > 2 else null})
	paint_menu()

func paint_menu() -> void:
	for n in items.size():
		var it: Dictionary = items[n]
		var on: bool = n == cursor
		it.label.text = ("< %s >" if it.adjust else "%s") % it.text.call()
		it.label.add_theme_color_override("font_color", Ui.INK if on else (Color(1, 0.85, 0.3) if it.text == updater.row and updater.waiting() else Color.WHITE))
		if it.side:
			it.side.text = it.value.call()
			it.side.add_theme_color_override("font_color", Ui.INK if on else Color.WHITE)
		it.box.add_theme_stylebox_override("panel", Ui.style(Ui.LIGHT if on else Ui.GRAY))

func run_menu(m: Dictionary) -> void:
	if not asking.is_empty():
		return
	if m.back and leave.is_valid():
		sfx.play("back")
		leave.call()
		return
	var step := int(m.down) - int(m.up)
	if step != 0:
		cursor = posmod(cursor + step, items.size())
		sfx.play("move")
		paint_menu()
	var it: Dictionary = items[cursor]
	var side := int(m.right) - int(m.left)
	if side != 0 and it.adjust:
		it.adjust.call(side)
		sfx.play("move")
		paint_menu()
	elif m.ok and it.action:
		sfx.play("ok")
		it.action.call()

func both_menus() -> Dictionary:
	var a: Dictionary = controls[0].menu()
	var b: Dictionary = controls[1].menu() if Input.get_connected_joypads().size() > 1 else {}
	for k in b:
		a[k] = a[k] or b[k]
	return a

func fixed(s: String) -> Callable:
	return func(): return s

func show_title() -> void:
	if online.hosting():   # done with warming up
		online.show_waiting()
		return
	updater.look_again(Updater.SOON)
	online.close()
	change("title")
	sfx.song(Sfx.MENU_SONG)
	var pair := range(Roster.ORDER.size())
	pair.shuffle()
	stand(0, Roster.ORDER[pair[0]], 0.7, 0.55)
	stand(1, Roster.ORDER[pair[1]], 2.7, -0.35)
	Ui.label(ui, "Kernel Clash", 56, Rect2(84, 34, 600, 80), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	news = Ui.label(ui, updater.news(), 30, Rect2(-730, 22, 700, 96), Vector2(1, 0), HORIZONTAL_ALIGNMENT_CENTER, Color(1, 0.85, 0.3))
	news.add_theme_constant_override("outline_size", 8)
	news.add_theme_color_override("font_outline_color", Ui.INK)
	menu(ui, [
		[fixed("Fight the CPU"), func(): show_select("cpu")],
		[fixed("Arcade: fight everyone"), func(): show_select("arcade")],
		[fixed("Two players"), func(): show_select("versus")],
		[fixed("Play online"), func(): online.show_lobbies()],
		[fixed("Training"), func(): show_select("training")],
		[fixed("Tutorial"), func(): tutorial.begin(self)],
		[func(): return "CPU: " + LEVELS[level], null, func(d): level = posmod(level + d, 3)],
		[func(): return "Map: " + MAPS[map], null, func(d): map = posmod(map + d, MAPS.size())],
		[func(): return "Sudo pickup: " + ("On" if pickups else "Off"), null, func(_d): pickups = not pickups],
		[fixed("Options"), show_options],
		[fixed("How to play"), show_howto],
		[updater.row, updater.press],
		[fixed("Quit"), func(): get_tree().quit()],
	], 118, 84, Vector2.ZERO, 400, 45)

# ---- options ----

func show_options() -> void:
	change("options")
	options_page("")

# In the title menu, or on top of a paused fight. The pages: "", "0" and "1" for the players' keys, "pad".
func options_page(page: String, at := 0) -> void:
	if sheet and is_instance_valid(sheet):
		sheet.queue_free()
	var inside := paused and pause_ui
	sheet = Control.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(pause_ui if inside else ui).add_child(sheet)
	Ui.label(sheet, {"": "Options", "0": "Player 1 keys", "1": "Player 2 keys", "pad": "Gamepad, both players"}[page], 44, Rect2(-500, 20, 1000, 60))
	var up := func(): options_page("", ["", "0", "1", "pad"].find(page) + 1)
	if page == "":
		up = show_title
		if inside:
			up = func(): open_pause(pause_ui.get_meta("title"))
		menu(sheet, [
			[func(): return "Music: %d" % sfx.music_volume, null, func(d): sfx.set_music(sfx.music_volume + d); Settings.save(sfx)],
			[func(): return "Sound effects: %d" % sfx.effects_volume, null, func(d): sfx.set_effects(sfx.effects_volume + d); sfx.play("explosion"); Settings.save(sfx)],
			[fixed("Player 1 keys"), options_page.bind("0")],
			[fixed("Player 2 keys"), options_page.bind("1")],
			[fixed("Gamepad"), options_page.bind("pad")],
			[fixed("Back"), up],
		], 170, -230, Vector2(0.5, 0), 460)
	else:
		var pad := page == "pad"
		var rows := []
		for a in Controls.PAD if pad else Controls.ACTIONS:
			rows.append([fixed(Controls.ABOUT[a]), ask.bind(a, page), null, func():
				if asking.get("action", "") == a:
					return "press a button" if pad else "press a key"
				return Controls.pad_name(a) if pad else Controls.key_name(Controls.keys[int(page)][a])])
		rows.append([fixed("Back to the defaults"), func(): restore(page)])
		rows.append([fixed("Back"), up])
		menu(sheet, rows, 88, -330, Vector2(0.5, 0), 660, 44)
		said = Ui.label(sheet, "", 19, Rect2(-560, 88 + rows.size() * 44, 1120, 44))
		note("The stick and the D-pad always move" if pad else "In menus the arrow keys, Enter and Backspace always work")
	cursor = at if page == "" else 0
	leave = up
	paint_menu()

func note(text: String) -> void:
	if said and is_instance_valid(said):
		said.text = text

func ask(action: String, page: String) -> void:
	asking = {"action": action, "pad": page == "pad", "who": int(page)}
	note("Start keeps the old button" if asking.pad else "Esc keeps the old key")
	paint_menu()

func restore(page: String) -> void:
	if page == "pad":
		Controls.pads = Controls.PAD.duplicate(true)
	else:   # both, as they never share a key
		Controls.keys = Controls.KEYS.duplicate(true)
	note("The gamepad has its defaults again" if page == "pad" else "Both players have their default keys again")
	Settings.save(sfx)
	paint_menu()

# The answer to ask().
func _input(e: InputEvent) -> void:
	if asking.is_empty():
		return
	var got := -1
	var stop := false
	if e is InputEventKey and e.is_pressed() and not e.is_echo():
		stop = e.physical_keycode == KEY_ESCAPE
		if not asking.pad and e.physical_keycode != KEY_NONE:
			got = e.physical_keycode
	elif e is InputEventJoypadButton and e.pressed:
		stop = e.button_index == JOY_BUTTON_START
		if asking.pad:
			got = e.button_index
	elif e is InputEventJoypadMotion and asking.pad and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and e.axis_value > 0.6:
		got = Controls.TRIGGER + e.axis
	if got < 0 and not stop:
		return
	if stop:
		note("Nothing changed")
	else:
		note(Controls.bind_pad(asking.action, got) if asking.pad else Controls.bind_key(asking.who, asking.action, got))
		Settings.save(sfx)
	asking = {}
	for c in controls:   # that press was only the answer
		c.swallow()
	get_viewport().set_input_as_handled()
	paint_menu()


func show_howto() -> void:
	change("howto")
	Ui.panel(ui, Rect2(-560, 40, 1120, 640), Ui.style(Ui.INK))
	Ui.label(ui, "How to play", 46, Rect2(-500, 56, 1000, 60), Vector2(0.5, 0))
	var names: Array = Controls.keys.map(func(k): return k.keys().reduce(func(all, a): all[a] = Controls.key_name(k[a]); return all, {}))
	var rows := [["", "GAMEPAD", "PLAYER 1", "PLAYER 2"], ["Move", "Stick / D-pad"] + names.map(func(k): return k.left + "  " + k.right)]
	for q in [["Jump, again in the air", "jump"], ["Light attack", "light"], ["Heavy attack", "heavy"], ["Launcher / sweep", ""], ["Special / ultimate", "special"], ["Special, saving the ultimate", "normal"], ["Dash / evade a stun", "dash"], ["Block", "block"]]:
		if q[1] == "":
			rows.append([q[0], "Up / down + " + Controls.pad_name("heavy")] + names.map(func(k): return "%s / %s + %s" % [k.up, k.down, k.heavy]))
		else:
			rows.append([q[0], Controls.pad_name(q[1])] + names.map(func(k): return k[q[1]]))
	rows += [["Pause", "Start", "Esc", ""], ["Chat, when online", "Back", "T", ""]]
	for r in rows.size():
		for c in 4:
			Ui.label(ui, rows[r][c], 21, Rect2(-520 + [0, 330, 590, 820][c], 112 + r * 26, 320, 26), Vector2(0.5, 0), HORIZONTAL_ALIGNMENT_LEFT)
	Ui.label(ui, "Combos: a hit can be cancelled into something stronger. Light, light, heavy, special! Many have their own heavy.\n" +
		"Blocking wears down your guard bar. If it empties, you are stunned.\n" +
		"Press block just before anything hits to parry it. Keep holding to parry the rest of a multi-hit.\n" +
		"Falling off the island costs %d health. The white bar shows when your special is ready.\n" % Duel.FALL_DAMAGE +
		"The meter fills as you deal and take damage. When it is yellow, the special button does your ultimate.\n" +
		"Getting hit during an ultimate wastes it and doubles the knockback.", 18, Rect2(-520, 430, 1040, 190), Vector2(0.5, 0), HORIZONTAL_ALIGNMENT_LEFT)
	Ui.label(ui, "Press any menu button to go back", 20, Rect2(-500, 626, 1000, 34), Vector2(0.5, 0))

func show_select(new_mode: String) -> void:
	mode = new_mode
	change("select")
	sfx.song(Sfx.MENU_SONG)
	controls[1].split = true
	controls[0].split = mode == "versus"
	locked = [false, false]
	select_wait = 0
	cards = []
	tags = []
	infos = []
	Ui.label(ui, "Choose your fighter", 44, Rect2(-500, 14, 1000, 60))
	for i in 2:
		picks[i] = mini(picks[i], choice_of() - 1)
	for n in choice_of():
		var d: Dictionary = Roster.DATA[Roster.ORDER[n]]
		var card := Ui.panel(ui, card_at(n), Ui.style(Ui.INK), Vector2(0.5, 1))
		var face := TextureRect.new()
		face.texture = faces[Roster.ORDER[n]]
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		Ui.place(card, face, Rect2((CARD.x - 6 - 68) / 2.0, 2, 68, 68), Vector2.ZERO)
		Ui.label(card, d.name, 15, Rect2(0, 68, CARD.x - 6, 24), Vector2.ZERO)
		cards.append(card)
	for i in 2:
		infos.append(Ui.label(ui, "", 16, Rect2(Vector2(36 if i == 0 else -36 - ABOUT.x, 80), ABOUT), Vector2(i, 0),
			HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT))
		infos[i].vertical_alignment = VERTICAL_ALIGNMENT_TOP
		tags.append(Ui.label(ui, "", 18, Rect2(0, 0, CARD.x - 14, 24), Vector2(0.5, 1), HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, [Color(0.45, 0.8, 1), Color(1, 0.55, 0.5)][i]))
	paint_select()

# How many fighters there are to choose from. Online only those that everybody has.
func choice_of() -> int:
	return Roster.shipped if mode == "online" else Roster.ORDER.size()

# Where a card is, from the middle of the bottom edge: in rows, each of them centred.
func card_at(n: int) -> Rect2:
	var all := choice_of()
	var each := ceili(all / float(CARD_ROWS))
	var row := n / each
	var here := mini(all - row * each, each)
	var wide := minf(CARD.x, 1260.0 / each)   # closer together when there are many
	return Rect2(Vector2((n % each - here / 2.0) * wide + 3, (row - CARD_ROWS) * CARD.y - 10), Vector2(wide, CARD.y) - Vector2(6, 6))

# The biggest font size with which that text about a fighter is not too long.
func fitting(text: String) -> int:
	var font := ThemeDB.fallback_font
	for size in range(16, 10, -1):
		var high := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, ABOUT.x, size).y
		if high + 3.0 * roundf(high / font.get_height(size)) <= ABOUT.y:   # and the gaps between the lines
			return size
	return 10

func paint_select() -> void:
	for n in cards.size():
		var on: bool = n == picks[0] or (n == picks[1] and mode != "arcade")
		cards[n].add_theme_stylebox_override("panel", Ui.style(Ui.GRAY, Color.WHITE, 4 if on else 0))
	for i in 2:
		var d: Dictionary = Roster.DATA[Roster.ORDER[picks[i]]]
		var who: String = "P1" if i == 0 else ("P2" if mode == "versus" else "CPU")
		if mode == "online":
			who = "You" if i == online.net.me else "Them"
		var full: String = online.names[i] + (" (you)" if who == "You" else "") if mode == "online" else who
		if mode == "arcade" and i == 1:   # the opponents come by themselves
			infos[1].text = ""
			tags[1].text = ""
			continue
		infos[i].text = "%s  %s%s\n%s\n\n" % [full, d.name, "  ✓" if locked[i] else "", d["class"]]
		var choice: int = ult_picks[i] % d.ults.size()
		infos[i].text += "%sSpecial: %s\n%s\n\nUltimate: %s\n%s" % ["Heavy: %s\n%s\n\n" % [d.skill_name, d.skill_about] if d.has("skill_name") else "", d.special_name, d.about, d.ults[choice][0], d.ults[choice][1]]
		if d.ults.size() > 1:
			infos[i].text += "\n(%d of %d, up/down to change)" % [choice + 1, d.ults.size()]
		infos[i].add_theme_font_size_override("font_size", fitting(infos[i].text))
		tags[i].text = who + (" ✓" if locked[i] else "")
		var on := card_at(picks[i])   # one in each corner, so both can be on the same card
		tags[i].offset_left = on.position.x + 4
		tags[i].offset_right = on.end.x - 4
		tags[i].offset_top = on.position.y + 1
		tags[i].offset_bottom = on.position.y + 25
		stand(i, Roster.ORDER[picks[i]], [-1.5, 1.5][i], [0.5, -0.5][i])

func start_arcade() -> void:
	ladder = range(Roster.ORDER.size())
	ladder.erase(picks[0])
	ladder.shuffle()
	beaten = 0
	next_opponent()

func next_opponent() -> void:
	picks[1] = ladder[0]
	ult_picks[1] = randi() % 2
	start_match()

func run_select() -> void:
	if mode == "arcade" and locked[0]:
		start_arcade()
		return
	if locked[0] and locked[1]:
		select_wait += 1
		if select_wait > 45:
			start_match()
		return
	for i in 2:
		var m: Dictionary = controls[i].menu()
		var who := i
		if mode != "versus":
			if i == 1:
				continue
			who = 0 if not locked[0] else 1   # player 1 picks the opponent too
		if m.back or m.start:
			sfx.play("back")
			if locked[who]:
				locked[who] = false
			elif who == 1 and mode != "versus":
				locked[0] = false
			else:
				show_title()
				return
			paint_select()
		else:
			steer_select(who, m)

# One player choosing a fighter.
func steer_select(who: int, m: Dictionary) -> void:
	if locked[who]:
		if m.back:
			sfx.play("back")
			locked[who] = false
			paint_select()
		return
	var step := int(m.right) - int(m.left)
	if step != 0:
		picks[who] = posmod(picks[who] + step, cards.size())
		sfx.play("move")
	elif (m.up or m.down) and Roster.DATA[Roster.ORDER[picks[who]]].ults.size() > 1:
		ult_picks[who] = 1 - ult_picks[who]
		sfx.play("move")
	elif m.ok:
		locked[who] = true
		sfx.play("ok")
		models[who].flash = 0.7
	else:
		return
	paint_select()

# A line of text that goes away by itself.
func toast(text: String, y := 74) -> void:
	var l := Ui.label(ui, text, 24, Rect2(-500, y, 1000, 40))
	l.create_tween().tween_callback(l.queue_free).set_delay(6.0)   # its own, so it ends with the screen

# ---- matches ----

# shared: what the host of an online match decided, see Online.new_match()
func start_match(shared := {}) -> void:
	var ids := [Roster.ORDER[picks[0]], Roster.ORDER[picks[1]]]
	change("fight")
	duel = Duel.new()
	duel.training = mode in ["training", "tutorial"]
	duel.pickups = shared.get("sudo", pickups)
	duel.match_seed = shared.get("seed", 0)
	var by: Dictionary = online.rules if online.hosting() and mode == "cpu" else shared   # warming up for the real thing
	if by.has("wins"):
		duel.needed = Online.value(by, "wins")
		duel.round_time = Online.value(by, "time") * 60
		duel.hurt = Online.value(by, "damage")
	var where: int = online.rules.map if online.hosting() else map
	var place: String = (Maps.NAMES[shared.map] if shared else "Gray" if mode == "tutorial" else MAPS[where] if where < Maps.NAMES.size() and mode != "arcade" else Maps.NAMES[randi() % Maps.NAMES.size()])
	duel.arena = Maps.make(place)
	sfx.song(Maps.SONGS[place])
	stage.show_arena(duel.arena)
	if duel.arena is Grub:
		duel.arena.song.connect(sfx.song)
	duel.map_changed.connect(func(other):
		stage.show_arena(duel.arena)
		sfx.song(Maps.SONGS[place if other == "" else other]))
	duel.sound.connect(sfx.play)
	stage.island.add_child(duel)
	duel.setup(ids, ult_picks)
	duel.glyphs = [controls[0].glyph, controls[1].glyph]
	controls[1].level = level if mode != "arcade" else clampi(level - 1 + beaten / 3, 0, 2)   # gets harder
	hud = Hud.new()
	hud.you = online.net.me if mode == "online" else -1
	if mode == "online":
		hud.players = online.names
	ui.add_child(hud)
	hud.setup(duel, faces)
	hud.overlay.alone = [mode != "versus", false] if mode != "online" else [hud.you == 0, hud.you == 1]
	for i in 2:
		duel.fighters[i].alone = hud.overlay.alone[i]
	if mode == "training":
		toast("Pause to change what the dummy does" + (".  View button: all bars and sudo, twice: K.O." if controls[0].pad() >= 0 else ""), 124)
	if hud.you == 1:   # you always use the first controls
		duel.glyphs.reverse()

func open_pause(title: String) -> void:
	paused = true
	if pause_ui:   # coming back from the options
		pause_ui.queue_free()
	pause_ui = Control.new()
	pause_ui.set_meta("title", title)
	pause_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(pause_ui)
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.55 if title != "" else 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_ui.add_child(shade)
	Ui.label(pause_ui, title, 80, Rect2(-500, 170, 1000, 110))
	# Not over what the last knock-out left there: above it, where the bars were. Puffy's screen has room below.
	var last := duel.finished() if title == "" else null
	var y := 80.0 if last and last.id not in ["puffy", "tux"] else 430.0 if last and last.id == "tux" else 380.0
	if mode == "online":
		menu(pause_ui, online.after_menu() if title == "" else online.fight_menu(), y, -200, Vector2(0.5, 0))
		return
	if mode == "arcade" and title == "":
		var won: bool = duel.wins[0] > duel.wins[1]
		if won:
			beaten += 1
			ladder.pop_front()
		var over := won and ladder.is_empty()
		Ui.label(pause_ui, "Arcade cleared! All %d beaten" % beaten if over else "Beaten: %d of %d" % [beaten, Roster.ORDER.size() - 1], 30, Rect2(-400, y - 54, 800, 44))
		var go := [fixed("Play again"), start_arcade] if over else ([fixed("Next: " + Roster.DATA[Roster.ORDER[ladder[0]]].name), next_opponent] if won else [fixed("Try again"), next_opponent])
		menu(pause_ui, [go, [fixed("Main menu"), show_title]], y, -200, Vector2(0.5, 0))
		return
	if mode == "tutorial":
		menu(pause_ui, tutorial.pause_menu(), 340, -200, Vector2(0.5, 0))
		return
	var first := [fixed("Rematch"), func(): close_pause(); duel.rematch()] if title == "" else [fixed("Resume"), close_pause]
	var rows := [first, [fixed("Character select"), func(): show_select(mode)], [fixed("Back to the lobby" if online.hosting() else "Main menu"), show_title]]
	if title != "":
		rows.insert(1, [fixed("Options"), pause_options])
	if mode == "training":
		menu(pause_ui, rows.slice(0, 1) + dummy.options() + rows.slice(1), minf(y, 300), -260, Vector2(0.5, 0), 520)
		return
	menu(pause_ui, rows, y, -200, Vector2(0.5, 0))

# The options over a paused fight, on a darker background and without the menu below.
func pause_options() -> void:
	for c in pause_ui.get_children().slice(1):
		c.queue_free()
	pause_ui.get_child(0).color = Color(Ui.INK, 0.9)
	options_page("")

func close_pause() -> void:
	paused = false
	asking = {}
	if pause_ui:
		pause_ui.queue_free()
		pause_ui = null
	items = []

func run_fight() -> void:
	var m := both_menus()
	if paused:
		if m.start and duel.phase != "match" and asking.is_empty():
			close_pause()
		else:
			run_menu(m)
		return
	if m.start and duel.phase != "match":
		open_pause("Paused")
		return
	if slow_motion():
		return
	if mode == "training":
		training_button()
	var a: Dictionary = controls[0].human()
	var b := {}
	if mode == "versus":
		b = controls[1].human()
	elif mode in ["cpu", "arcade"] and duel.phase == "fight" and duel.freeze == 0:
		b = controls[1].cpu(duel.fighters[1], duel.fighters[0], duel.danger_for(duel.fighters[1]))
	elif mode == "training" and duel.freeze == 0:
		b = dummy.command(duel, duel.fighters[1], duel.fighters[0], controls[1])
	elif mode == "tutorial":
		b = tutorial.foe_command()
	duel.tick(a, b)
	if mode == "tutorial":
		tutorial.advance()
	if duel.phase == "match" and duel.phase_frame > 50:
		open_pause("")

const DOUBLE_CLICK := 20   # frames
var view_wait := 0

# The View button of a gamepad (the small one on the left, - on others) fills everything player 1 has.
# Twice in a row it knocks them out on the spot.
func training_button() -> void:
	var p: int = controls[0].pad()
	var down := p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_BACK)
	view_wait = maxi(view_wait - 1, 0)
	if down and not view_held and duel.phase == "fight" and duel.fighters[0].state != "ko":
		if view_wait > 0:
			view_wait = 0
			view_held = true
			duel.drop_dead(duel.fighters[0])
			return
		view_wait = DOUBLE_CLICK
		if duel.arena.thirds_left() <= 1:   # Wilber has used up the map
			duel.arena.uncrop()
		duel.back_home()
		duel.fighters[0].fill_up()
		duel.say(duel.fighters[0], "ROOT")
		sfx.play("bell")
	view_held = down

# After a knock-out only every third frame is played. True: skip this one.
func slow_motion() -> bool:
	if duel.slow <= 0:
		return false
	duel.slow -= 1
	return duel.slow % 3 != 0

func _exit_tree() -> void:
	Made.forget()
	online.close()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.physical_keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _physics_process(dt: float) -> void:
	if screen in ["select", "fight"] and mode != "online" and online.hosting():
		online.run_behind()
	match screen:
		"title", "options":
			run_menu(both_menus())
		"howto":
			var m := both_menus()
			if m.ok or m.back or m.start:
				sfx.play("back")
				show_title()
		"lobbies", "setup", "waiting":
			online.run()
		"select", "fight" when mode == "online":
			online.run()
		"select":
			run_select()
		"fight":
			run_fight()
	present(dt)

func present(dt: float) -> void:
	clock += dt
	stage.island.position.y = sin(clock * 0.9) * 0.1   # the island floats, carrying everyone
	fade.color.a = move_toward(fade.color.a, 0.0, 0.05)
	var goal: Vector3
	var tilt := -6.0
	if duel:
		if not paused or mode == "online":
			duel.present()
			stage.show_boot(duel.boot)
			stage.darken(duel.dim)
			if stage.tty.arena:
				stage.tty.advance(dt)
		hud.refresh()
		var a: Vector2 = duel.fighters[0].pos
		var b: Vector2 = duel.fighters[1].pos
		var mid := (a + b) / 2
		var dist := clampf(absf(a.x - b.x) * 0.8 + absf(a.y - b.y) * 0.6 + 4.6, duel.arena.view, 14.0)
		goal = Vector3(clampf(mid.x, -5, 5), clampf(mid.y * 0.8, -2, 4) + 1.75 + dist * 0.05 + (duel.arena.view - 7.0) * 0.2, dist)
		if duel.phase == "match" or duel.phase == "over":   # move in on the winner
			var w: Fighter = duel.fighters[0 if duel.fighters[0].hp > duel.fighters[1].hp else 1]
			goal = Vector3(clampf(w.pos.x, -5, 5), maxf(w.pos.y, 0) + 1.6, 6.0)
			var gone: Fighter = duel.foe_of(w)
			if (duel.phase == "over" or duel.finished()) and gone == duel.lost() and not gone.flung and gone.pos.y > -3.0:   # but first watch the other one dump core
				goal = Vector3(clampf(gone.pos.x, -7, 7), maxf(gone.pos.y, 0) + 2.4, 9.0)
			elif gone.flung and duel.phase == "over":   # or leave
				goal = Vector3(clampf(gone.pos.x, -9, 9), clampf(gone.pos.y, -1.5, 5) + 1.4, 10.0)
		cam.h_offset = randf_range(-1, 1) * duel.shake
		cam.v_offset = randf_range(-1, 1) * duel.shake
	else:
		cam.h_offset = 0
		cam.v_offset = 0
		goal = Vector3(sin(clock * 0.25) * 0.5, 1.6, 5.8) if screen != "select" else Vector3(0, 1.05, 6.2)
		for i in 2:
			if models[i]:
				models[i].position.y = stage.island.position.y
				models[i].pose("win" if screen == "select" and locked[i] else "menu", 0.15, clock + i, 0.0)
	cam.position = goal if fade.color.a > 0.9 else cam.position.lerp(goal, 0.1)
	cam.rotation_degrees.x = tilt
