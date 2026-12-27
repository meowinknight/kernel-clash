class_name Online
# Playing over the internet, from the lobby list to the rematch. Net finds and connects the
# other player, Lockstep keeps both games the same, and this ties them to the app's screens.
#
# Both sides send their whole situation many times a second instead of single events, so lost
# packets never matter. Every match has a number, which tells old packets from new ones.

const SELECT := 16      # match, fighter, ultimate, locked
const START := 17       # match, seed, map, sudo, fighters, ultimates, delay
const INPUT := 18       # match, then see Lockstep.write
const AFTER := 19       # match, wants a rematch
const CHAT := 20        # -, message number, encrypted text
const HEARD := 21       # -, message number
const LONGEST := 120    # letters in a message
const HURRY := 400      # ms between two messages
const SETTINGS := "user://online.cfg"
const FIRST := ["Lazy", "Free", "Busy", "Tiny", "Brave", "Stable", "Rolling", "Nightly", "Silent", "Verbose", "Forked", "Static", "Dynamic", "Atomic", "Root", "Lucky"]
const LISTED := 6

var app
var net := Net.new()
var step: Lockstep
var stage := ""         # select, fight, after: only while connected
var number := 1         # of the current or coming match
var names := ["", ""]
var talk := true        # show the names and messages of others
var typing: Typing
var view: Chat
var lines := []         # everything said, see Chat
var unsent := []        # [number, encrypted text]; the first is repeated until it is confirmed
var said := 0
var heard := 0
var heard_at := 0
var chat_held := true
var shown := ""         # what the list looks like right now
var boxes: Control
var note: Label
var start_info := {}
var guest_ready := false
var again := [false, false]
var clock := 0

func _init(the_app) -> void:
	app = the_app
	net.linked.connect(meet)
	net.packet.connect(receive)
	net.failed.connect(func(why): show_lobbies(why))
	net.lost.connect(func(why): show_lobbies(why))

	var file := ConfigFile.new()
	file.load(SETTINGS)
	net.name = Net.read_name(str(file.get_value("online", "name", call_sign(randi()))))
	talk = file.get_value("online", "talk", true) == true

func save() -> void:
	var file := ConfigFile.new()
	file.set_value("online", "name", net.name)
	file.set_value("online", "talk", talk)
	file.save(SETTINGS)

# A name for whoever has not picked one, or whose name should not be shown.
static func call_sign(n: int) -> String:
	return "%s %s" % [FIRST[n % FIRST.size()], Roster.DATA[Roster.ORDER[(n / 16) % Roster.ORDER.size()]].name.capitalize()]

func shown_name(real: String) -> String:
	return real if talk else call_sign(absi(hash(real)))

func meet() -> void:
	number = 1
	names[net.me] = net.name
	names[1 - net.me] = shown_name(net.them)
	lines.clear()
	unsent.clear()
	said = 0
	heard = 0
	add_line(2, "Connected to %s.%s" % [names[1 - net.me], " Chat: T, or Back on a gamepad" if talk else ""])
	go_select()

func close() -> void:
	stage = ""
	step = null
	view = null
	net.leave()

func tell(kind: int, values: Array) -> void:
	net.send(kind, PackedByteArray([number & 255] + values))

# ---- finding someone ----

func show_lobbies(message := "") -> void:
	close()
	app.change("lobbies")
	app.sfx.song(Sfx.MENU_SONG)
	Ui.label(app.ui, "Play online", 56, Rect2(84, 24, 700, 76), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	note = Ui.label(app.ui, message, 20, Rect2(520, 112, 660, 130), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	note.set_meta("message", message)
	boxes = null
	shown = "?"
	net.browse()
	refresh_list()

func refresh_list() -> void:
	var ids: Array = net.lobbies.keys().slice(0, LISTED)
	var state := "Open lobbies" if not ids.is_empty() else ("Connecting..." if net.searching() else "No open lobbies right now. Host one!")
	if state + str(ids) == shown:
		return
	shown = state + str(ids)
	var chosen = app.items[app.cursor].get("lobby") if app.cursor < app.items.size() else null
	var was: int = app.cursor
	if boxes:
		boxes.queue_free()
	boxes = Control.new()
	app.ui.add_child(boxes)
	app.menu(boxes, [
		[app.fixed("Host a lobby"), host],
		[func(): return "Name: " + net.name, edit_name],
		[func(): return "Others' names, chat: " + ("On" if talk else "Off"), null, func(_d): talk = not talk; save(); shown = "?"],
		[app.fixed("Back"), app.show_title],
	], 112, 84, Vector2.ZERO)
	Ui.label(boxes, state, 24, Rect2(86, 340, 700, 40), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	var rows := []
	for id in ids:
		var l: Dictionary = net.lobbies[id]
		var map: String = app.MAPS[l.map] if l.map >= 0 and l.map < app.MAPS.size() else "?"
		rows.append([app.fixed("%s   |   %s%s" % [shown_name(l.name), map, "   |   sudo" if l.sudo else ""]), join.bind(id)])
	app.menu(boxes, rows, 384, 84, Vector2.ZERO, 700, 52, true)
	for i in ids.size():
		app.items[4 + i].lobby = ids[i]
	app.cursor = was if was < 4 else 4 + maxi(ids.find(chosen), 0)
	app.cursor = mini(app.cursor, app.items.size() - 1)
	app.paint_menu()

func wait_screen(head: String, text: String) -> void:
	app.change("waiting")
	Ui.label(app.ui, head, 56, Rect2(-560, 90, 1120, 80))
	note = Ui.label(app.ui, text, 24, Rect2(-480, 190, 960, 130))
	app.menu(app.ui, [[app.fixed("Cancel"), func(): show_lobbies()]], 350, -200, Vector2(0.5, 0))

func host() -> void:
	wait_screen("Lobby open", "")
	net.host(app.map, app.pickups)

func join(id: String) -> void:
	if not net.lobbies.has(id):
		return
	var who := shown_name(net.lobbies[id].name)
	net.join(id)
	wait_screen("Joining " + who, "Looking for a way through...")

# ---- every frame ----

func run() -> void:
	clock += 1
	net.poll()   # may change the screen
	match app.screen:
		"lobbies":
			refresh_list()
			if not typing:
				app.run_menu(app.both_menus())
		"waiting":
			if net.state == "host":
				note.text = "%s   |   %s%s\n%s" % [net.name, app.MAPS[app.map], "   |   sudo" if app.pickups else "",
					"Connecting to the lobby list..." if net.searching() else "Waiting for someone to join"]
			elif net.state == "punch":
				note.text = "Found each other. Connecting..."
			app.run_menu(app.both_menus())
		"select":
			run_select()
		"fight":
			run_fight()
	if app.screen in ["select", "fight"] and app.mode == "online" and view:
		run_chat()

func go_select() -> void:
	stage = "select"
	step = null
	var draft := drafted()
	app.show_select("online")
	show_chat(-Typing.WIDE / 2.0, 204, 0.5, draft)

func run_select() -> void:
	var me := net.me
	var m: Dictionary = {} if busy() else app.controls[0].menu()
	if not m.is_empty() and (m.start or (m.back and not app.locked[me])):
		app.sfx.play("back")
		show_lobbies("You left.")
		return
	if not m.is_empty():
		app.steer_select(me, m)
	if clock % 3 == 0:
		tell(SELECT, [app.picks[me], app.ult_picks[me], int(app.locked[me])])
	if app.locked[0] and app.locked[1]:
		app.select_wait += 1
		if me == 0 and app.select_wait > 45:
			new_match()
	else:
		app.select_wait = 0

# Only the host decides about these things.
func new_match() -> void:
	start_info = {"seed": randi() | 1, "map": app.map if app.map < Maps.NAMES.size() else randi() % Maps.NAMES.size(), "sudo": app.pickups,
		"picks": app.picks.duplicate(), "ults": app.ult_picks.duplicate(), "delay": clampi(ceili(net.rtt / 2.0 / 16.7) + 1, 2, 12)}
	begin(start_info)

func begin(info: Dictionary) -> void:
	stage = "fight"
	guest_ready = false
	again = [false, false]
	step = Lockstep.new(net.me, info.delay)
	app.picks = info.picks.duplicate()
	app.ult_picks = info.ults.duplicate()
	var draft := drafted()
	app.start_match(info)
	show_chat(20, 20, 0.0, draft)
	net.report("match %d on %s, delay %d" % [number, Maps.NAMES[info.map], info.delay])
	note = Ui.label(app.ui, "", 26, Rect2(-400, 130, 800, 40))

func send_start() -> void:
	var b := StreamPeerBuffer.new()
	b.put_u8(number & 255)
	b.put_u32(start_info.seed)
	for v in [start_info.map, int(start_info.sudo), start_info.picks[0], start_info.picks[1], start_info.ults[0], start_info.ults[1], start_info.delay]:
		b.put_u8(v)
	net.send(START, b.data_array)

func run_fight() -> void:
	var duel: Duel = app.duel
	var m: Dictionary = {} if busy() else app.both_menus()
	if m.is_empty():
		pass
	elif app.paused:   # the menu is open, but the fight goes on
		if m.start and stage == "fight" and app.asking.is_empty():
			app.close_pause()
		else:
			app.run_menu(m)
			if app.screen != "fight" or app.duel != duel:
				return
	elif m.start:
		app.open_pause("Menu")
	if net.me == 0 and not guest_ready and clock % 4 == 0:
		send_start()
	if stage == "fight" and not app.slow_motion():
		var both := step.step(func(): return {} if app.paused or busy() else app.controls[0].human())
		if not both.is_empty():
			duel.tick(both[0], both[1])
			step.note(duel.checksum())
			if duel.phase == "match" and duel.phase_frame > 50:
				stage = "after"
				net.report("match over after %d frames, delay %d" % [step.frame, step.delay])
				app.close_pause()
				app.open_pause("")
		note.text = "Waiting for the other player..." if step.stalled > 30 else ""
	var b := StreamPeerBuffer.new()
	b.put_u8(number & 255)
	step.write(b)
	net.send(INPUT, b.data_array)
	if step.split:
		net.report("OUT OF SYNC at frame %d" % step.frame)
		number += 1
		go_select()
		app.toast("The two games were no longer the same, so the match was stopped.")
		return
	if stage == "after":
		if clock % 6 == 0:
			tell(AFTER, [int(again[net.me])])
		note.text = "The other player wants a rematch" if again[1 - net.me] and not again[net.me] else ""
		if net.me == 0 and again[0] and again[1]:
			number += 1
			new_match()

func after_menu() -> Array:
	return [[func(): return "Rematch: waiting..." if again[net.me] else "Rematch", func(): again[net.me] = true; app.paint_menu()],
		[app.fixed("Character select"), func(): number += 1; go_select()],
		[app.fixed("Leave"), func(): show_lobbies("You left.")]]

func fight_menu() -> Array:
	return [[app.fixed("Resume"), app.close_pause], [app.fixed("Options"), app.pause_options], [app.fixed("Leave the match"), func(): show_lobbies("You left.")]]

# ---- names and chat ----

func edit_name() -> void:
	open_typing("Your name. Everyone who looks at the list can see it", net.name, Net.LONGEST_NAME, 84, 20, 0.0, uses_pad(), func(t):
		if Chat.clean(t, Net.LONGEST_NAME) != "":
			net.name = Net.read_name(t)
			save()
			app.paint_menu())

# Was the gamepad used just now?
func uses_pad() -> bool:
	var p: int = app.controls[0].pad()
	return p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_A)

# The gamepad is typing, so it does not play or move through menus.
func busy() -> bool:
	return typing != null and typing.by_pad

func open_typing(head: String, text: String, most: int, left: float, bottom: float, anchor: float, pad: bool, then: Callable) -> void:
	stop_typing()
	typing = Typing.new()
	Ui.place(app.ui, typing, Rect2(left, -bottom - Typing.tall(pad), Typing.WIDE, Typing.tall(pad)), Vector2(anchor, 1))
	typing.done.connect(func(t): stop_typing(); then.call(t))
	typing.cancelled.connect(stop_typing)
	typing.setup(app.controls[0], pad, head, text, most)
	for c in app.controls:
		c.deaf = true

func stop_typing() -> void:
	if typing == null:
		return
	typing.over = true
	typing.queue_free()
	typing = null
	chat_held = true
	for c in app.controls:
		c.deaf = false
		c.swallow()

# What is being typed while the screen changes, so that it is not lost: [text, with the gamepad]
func drafted() -> Array:
	return [typing.field.text, typing.by_pad] if typing else []

func show_chat(left: float, bottom: float, anchor: float, draft: Array) -> void:
	view = Chat.new()
	app.ui.add_child(view)
	view.setup(lines, left, bottom, anchor)
	view.set_meta("place", [left, bottom, anchor])
	if not draft.is_empty():
		open_chat(draft[1], draft[0])

func open_chat(pad: bool, text := "") -> void:
	var p: Array = view.get_meta("place")
	var low: float = minf(p[1], 20.0)
	open_typing("Start: send   Back: close   B: delete   X: space   Y: shift" if pad else "Chat with %s   (Enter sends, Esc closes)" % names[1 - net.me], text, LONGEST, p[0], low, p[2], pad, say)

func say(text: String) -> void:
	text = Chat.clean(text, LONGEST)
	if text == "" or unsent.size() > 10:
		return
	said += 1
	unsent.append([said, net.seal(text).to_ascii_buffer()])
	net.last.erase("chat")
	add_line(net.me, "%s: %s" % [names[net.me], text])

func add_line(who: int, text: String) -> void:
	lines.append({"who": who, "text": text, "time": Time.get_ticks_msec(), "id": lines.back().id + 1 if not lines.is_empty() else 1})
	if lines.size() > 50:
		lines.pop_front()

func run_chat() -> void:
	var p: int = app.controls[0].pad()
	var pad: bool = p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_BACK)
	var down: bool = pad or Input.is_physical_key_pressed(KEY_T)
	if talk and typing == null and down and not chat_held:
		open_chat(pad)
	chat_held = down
	view.awake = typing != null
	var place: Array = view.get_meta("place")
	view.raise(place[1] if typing == null else minf(place[1], 20.0) + Typing.tall(typing.by_pad) + 6)
	view.refresh()
	if not unsent.is_empty() and net.due("chat", 200):
		var b := StreamPeerBuffer.new()
		b.put_u8(number & 255)
		b.put_u32(unsent[0][0])
		b.put_data(unsent[0][1])
		net.send(CHAT, b.data_array)

func hear(at: int, box: String) -> void:
	if at == heard + 1:
		if Time.get_ticks_msec() - heard_at < HURRY:
			return   # not confirmed, so it comes again
		var text := Chat.clean(net.unseal(box), LONGEST)
		heard = at
		heard_at = Time.get_ticks_msec()
		if talk and text != "":
			add_line(1 - net.me, "%s: %s" % [names[1 - net.me], text])
			app.sfx.play("move")
	if at <= heard:
		var b := StreamPeerBuffer.new()
		b.put_u8(number & 255)
		b.put_u32(at)
		net.send(HEARD, b.data_array)

# ---- what the other side says ----

func receive(kind: int, b: StreamPeerBuffer) -> void:
	if b.get_available_bytes() < 2:
		return
	var other := 1 - net.me
	var ahead := wrapi(b.get_u8() - number, -128, 128)   # how much newer their match is
	match kind:
		SELECT:
			if b.get_available_bytes() != 3 or ahead < 0 or (ahead == 0 and stage != "select"):
				return
			var pick := b.get_u8() % Roster.ORDER.size()
			var ult := b.get_u8() % 2
			var lock := b.get_u8() == 1
			if ahead > 0:   # they went back to choosing
				number += ahead
				go_select()
			if app.picks[other] != pick or app.ult_picks[other] != ult or app.locked[other] != lock:
				if lock and not app.locked[other]:
					app.sfx.play("ok")
				app.picks[other] = pick
				app.ult_picks[other] = ult
				app.locked[other] = lock
				app.paint_select()
		START:
			if net.me == 0 or b.get_available_bytes() != 11 or ahead < 0 or (ahead == 0 and stage != "select"):
				return
			var info := {"seed": b.get_u32(), "map": b.get_u8() % Maps.NAMES.size(), "sudo": b.get_u8() == 1}
			info.picks = [b.get_u8() % Roster.ORDER.size(), b.get_u8() % Roster.ORDER.size()]
			info.ults = [b.get_u8() % 2, b.get_u8() % 2]
			info.delay = clampi(b.get_u8(), 1, Lockstep.LONGEST)
			number += ahead
			begin(info)
		INPUT:
			if ahead == 0 and step:
				guest_ready = true
				step.read(b)
		CHAT:
			if b.get_available_bytes() > 4 and b.get_available_bytes() < 1200:
				var at := b.get_u32()
				hear(at, b.get_data(b.get_available_bytes())[1].get_string_from_ascii())
		HEARD:
			if b.get_available_bytes() == 4 and not unsent.is_empty() and b.get_u32() == unsent[0][0]:
				unsent.pop_front()
				net.last.erase("chat")
		AFTER:
			if ahead == 0 and stage == "after":
				again[other] = b.get_u8() == 1
