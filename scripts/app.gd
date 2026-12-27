extends Node3D
# The game shell: title menu, character select, matches, pause menu and camera.

const LEVELS := ["Easy", "Normal", "Hard"]
const MAPS := Maps.NAMES + ["Random"]
const CARD := 124
const CARD_LEFT := -617

var stage := Stage.new()
var cam := Camera3D.new()
var layer := CanvasLayer.new()
var sfx := Sfx.new()
var controls := [Controls.new(0), Controls.new(1)]
var faces := {}
var screen := ""        # title, howto, lobbies, waiting, select, fight
var ui: Control         # everything belonging to the current screen
var hud: Hud
var duel: Duel
var mode := "cpu"       # cpu, arcade, versus, training, online
var level := 1
var map := 0
var items := []         # current menu: [label, text callable, action callable, adjust callable]
var cursor := 0
var paused := false
var pickups := false
var ladder := []        # arcade: opponents left, the current one first
var beaten := 0
var pause_ui: Control
var picks := [0, 1]
var locked := [false, false]
var ult_picks := [0, 0]
var cards := []
var tags := []
var infos := []
var models := [null, null]
var select_wait := 0
var clock := 0.0
var fade: ColorRect
var online := Online.new(self)
var dummy := Dummy.new()

func _ready() -> void:
	Engine.physics_ticks_per_second = 60
	add_child(stage)
	add_child(cam)
	cam.fov = 42
	add_child(sfx)
	add_child(layer)
	fade = ColorRect.new()
	fade.color = Ui.INK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.z_index = 10
	layer.add_child(fade)
	for id in Roster.ORDER:
		faces[id] = portrait(id)
	show_title()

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
	rig.pose("menu", 1.0, 0.0, 0.0)
	rig.rotation.y = 0.5
	var at := rig.skel.global_transform * rig.skel.get_bone_global_pose(rig.bone(rig.info.head)).origin
	var top: float = Roster.DATA[id].height + rig.pivot.position.y
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = maxf((top - at.y) * 1.5, 0.95)
	c.position = Vector3(at.x + 0.05, (at.y + top) / 2 - 0.04, 5)
	if rig.info.get("all_face", false):   # Puffy is one big head
		c.size = Roster.DATA[id].height * 1.25
		c.position = Vector3(0, top - Roster.DATA[id].height * 0.52, 5)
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
	pause_ui = null
	if ui:
		ui.queue_free()
	if duel:
		duel.queue_free()
		duel = null
	stage.show_arena(null)
	stage.show_boot(-1.0)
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
	r.position.x = x
	r.rotation.y = turn
	models[i] = r

# ---- menus ----

func menu(parent: Control, entries: Array, top: float, left: float, anchor: Vector2, wide := 400, pitch := 56, more := false) -> void:
	if not more:   # otherwise these are added to the menu that is there
		items = []
		cursor = 0
	for n in entries.size():
		var e: Array = entries[n]
		var box := Ui.panel(parent, Rect2(left, top + n * pitch, wide, pitch - 6), Ui.style(Ui.GRAY), anchor)
		var l := Ui.label(box, "", 26, Rect2(22, 0, wide - 40, pitch - 6), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
		items.append({"box": box, "label": l, "text": e[0], "action": e[1], "adjust": e[2] if e.size() > 2 else null})
	paint_menu()

func paint_menu() -> void:
	for n in items.size():
		var it: Dictionary = items[n]
		var on: bool = n == cursor
		it.label.text = ("< %s >" if it.adjust else "%s") % it.text.call()
		it.label.add_theme_color_override("font_color", Ui.INK if on else Color.WHITE)
		it.box.add_theme_stylebox_override("panel", Ui.style(Ui.LIGHT if on else Ui.GRAY))

func run_menu(m: Dictionary) -> void:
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
	online.close()
	change("title")
	sfx.song(Sfx.MENU_SONG)
	var pair := range(Roster.ORDER.size())
	pair.shuffle()
	stand(0, Roster.ORDER[pair[0]], 0.7, 0.55)
	stand(1, Roster.ORDER[pair[1]], 2.7, -0.35)
	Ui.label(ui, "Kernel Clash", 56, Rect2(84, 34, 600, 80), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	menu(ui, [
		[fixed("Fight the CPU"), func(): show_select("cpu")],
		[fixed("Arcade: fight everyone"), func(): show_select("arcade")],
		[fixed("Two players"), func(): show_select("versus")],
		[fixed("Play online"), func(): online.show_lobbies()],
		[fixed("Training"), func(): show_select("training")],
		[func(): return "CPU: " + LEVELS[level], null, func(d): level = posmod(level + d, 3)],
		[func(): return "Map: " + MAPS[map], null, func(d): map = posmod(map + d, MAPS.size())],
		[func(): return "Sudo pickup: " + ("On" if pickups else "Off"), null, func(_d): pickups = not pickups],
		[func(): return "Volume: %d" % sfx.volume, null, func(d): sfx.set_volume(sfx.volume + d)],
		[fixed("How to play"), show_howto],
		[fixed("Quit"), func(): get_tree().quit()],
	], 118, 84, Vector2.ZERO, 400, 53)

func show_howto() -> void:
	change("howto")
	Ui.panel(ui, Rect2(-560, 40, 1120, 640), Ui.style(Ui.INK))
	Ui.label(ui, "How to play", 46, Rect2(-500, 56, 1000, 60), Vector2(0.5, 0))
	var rows := [["", "GAMEPAD", "PLAYER 1", "PLAYER 2"], ["Move", "Stick / D-pad", "A  D", "←  →"], ["Jump (twice in the air)", "A", "W", "↑"], ["Light attack", "X", "J", "Num 1"],
		["Heavy attack", "Y", "K", "Num 2"], ["Launcher / sweep", "Up / down + Y", "W / S + K", "↑ / ↓ + Num 2"], ["Special / ultimate", "B", "L", "Num 3"], ["Special, saving the ultimate", "LT", "I", "Num 5"], ["Dash / evade a stun", "LB", "Space", "Num Enter"], ["Block", "RB / RT", "Shift", "Num 0"], ["Pause", "Start", "Esc", ""], ["Chat, when online", "Back", "T", ""]]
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
	for n in Roster.ORDER.size():
		var d: Dictionary = Roster.DATA[Roster.ORDER[n]]
		var card := Ui.panel(ui, Rect2(CARD_LEFT + n * CARD, -160, CARD - 6, 132), Ui.style(Ui.INK), Vector2(0.5, 1))
		var face := TextureRect.new()
		face.texture = faces[Roster.ORDER[n]]
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		Ui.place(card, face, Rect2(11, 4, 96, 96), Vector2.ZERO)
		Ui.label(card, d.name, 17, Rect2(0, 99, CARD - 6, 32), Vector2.ZERO)
		cards.append(card)
	for i in 2:
		infos.append(Ui.label(ui, "", 16, Rect2(36, 80, 330, 380) if i == 0 else Rect2(-366, 80, 330, 380), Vector2(i, 0),
			HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT))
		infos[i].vertical_alignment = VERTICAL_ALIGNMENT_TOP
		tags.append(Ui.label(ui, "", 24, Rect2(0, -196, CARD - 6, 34), Vector2(0.5, 1), HORIZONTAL_ALIGNMENT_CENTER, [Color(0.45, 0.8, 1), Color(1, 0.55, 0.5)][i]))
	paint_select()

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
		var choice: int = ult_picks[i] % d.ults.size()
		infos[i].text = "%s  %s%s\n%s\n\n%sSpecial: %s\n%s\n\nUltimate: %s\n%s" % [full, d.name, "  ✓" if locked[i] else "", d["class"], "Heavy: %s\n%s\n\n" % [d.skill_name, d.skill_about] if d.has("skill") else "", d.special_name, d.about, d.ults[choice][0], d.ults[choice][1]]
		if d.ults.size() > 1:
			infos[i].text += "\n(%d of %d, up/down to change)" % [choice + 1, d.ults.size()]
		var together: bool = picks[0] == picks[1]
		tags[i].text = who + (" ✓" if locked[i] else "")
		tags[i].offset_left = CARD_LEFT + picks[i] * CARD + ((-34 if i == 0 else 34) if together else 0)
		tags[i].offset_right = tags[i].offset_left + CARD - 6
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
	duel.training = mode == "training"
	duel.pickups = shared.get("sudo", pickups)
	duel.match_seed = shared.get("seed", 0)
	var place: String = (Maps.NAMES[shared.map] if shared else MAPS[map] if map < Maps.NAMES.size() and mode != "arcade" else Maps.NAMES[randi() % Maps.NAMES.size()])
	duel.arena = Maps.make(place)
	sfx.song(Maps.SONGS[place])
	stage.show_arena(duel.arena)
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
	if mode == "training":
		toast("Pause to change what the dummy does", 124)
	if hud.you == 1:   # you always use the first controls
		duel.glyphs.reverse()

func open_pause(title: String) -> void:
	paused = true
	pause_ui = Control.new()
	pause_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(pause_ui)
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.55 if title != "" else 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_ui.add_child(shade)
	Ui.label(pause_ui, title, 80, Rect2(-500, 170, 1000, 110))
	if mode == "online":
		menu(pause_ui, online.after_menu() if title == "" else online.fight_menu(), 380, -200, Vector2(0.5, 0))
		return
	if mode == "arcade" and title == "":
		var won: bool = duel.wins[0] > duel.wins[1]
		if won:
			beaten += 1
			ladder.pop_front()
		var over := won and ladder.is_empty()
		Ui.label(pause_ui, "Arcade cleared! All %d beaten" % beaten if over else "Beaten: %d of %d" % [beaten, Roster.ORDER.size() - 1], 30, Rect2(-400, 326, 800, 44))
		var go := [fixed("Play again"), start_arcade] if over else ([fixed("Next: " + Roster.DATA[Roster.ORDER[ladder[0]]].name), next_opponent] if won else [fixed("Try again"), next_opponent])
		menu(pause_ui, [go, [fixed("Main menu"), show_title]], 380, -200, Vector2(0.5, 0))
		return
	var first := [fixed("Rematch"), func(): close_pause(); duel.rematch()] if title == "" else [fixed("Resume"), close_pause]
	var rows := [first, [fixed("Character select"), func(): show_select(mode)], [fixed("Main menu"), show_title]]
	if mode == "training":
		menu(pause_ui, rows.slice(0, 1) + dummy.options() + rows.slice(1), 310, -260, Vector2(0.5, 0), 520)
		return
	menu(pause_ui, rows, 380, -200, Vector2(0.5, 0))

func close_pause() -> void:
	paused = false
	if pause_ui:
		pause_ui.queue_free()
		pause_ui = null
	items = []

func run_fight() -> void:
	var m := both_menus()
	if paused:
		if m.start and duel.phase != "match":
			close_pause()
		else:
			run_menu(m)
		return
	if m.start and duel.phase != "match":
		open_pause("Paused")
		return
	if slow_motion():
		return
	var a: Dictionary = controls[0].human()
	var b := {}
	if mode == "versus":
		b = controls[1].human()
	elif mode in ["cpu", "arcade"] and duel.phase == "fight" and duel.freeze == 0:
		b = controls[1].cpu(duel.fighters[1], duel.fighters[0], duel.danger_for(duel.fighters[1]))
	elif mode == "training" and duel.freeze == 0:
		b = dummy.command(duel, duel.fighters[1], duel.fighters[0], controls[1])
	duel.tick(a, b)
	if duel.phase == "match" and duel.phase_frame > 50:
		open_pause("")

# After a knock-out only every third frame is played. True: skip this one.
func slow_motion() -> bool:
	if duel.slow <= 0:
		return false
	duel.slow -= 1
	return duel.slow % 3 != 0

func _exit_tree() -> void:
	online.close()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and e.physical_keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _physics_process(dt: float) -> void:
	match screen:
		"title":
			run_menu(both_menus())
		"howto":
			var m := both_menus()
			if m.ok or m.back or m.start:
				sfx.play("back")
				show_title()
		"lobbies", "waiting":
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
