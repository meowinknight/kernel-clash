class_name Online
# Playing over the internet, from the lobby list to the rematch. Net finds and connects the
# other player, Lockstep keeps both games the same, and this ties them to the app's screens.
#
# Both sides send their whole situation many times a second instead of single events, so lost
# packets never matter. Every match has a number, which tells old packets from new ones.

const SELECT := 16      # match, fighter, ultimate, locked
const START := 17       # match, seed, map, sudo, fighters, ultimates, delay, rounds, time, damage
const INPUT := 18       # match, then see Lockstep.write
const AFTER := 19       # match, wants a rematch
const CHAT := 20        # -, message number, encrypted text
const HEARD := 21       # -, message number
const LONGEST := 120    # letters in a message
const HURRY := 400      # ms between two messages
const SETTINGS := "user://online.cfg"
const FIRST := ["Lazy", "Free", "Busy", "Tiny", "Brave", "Stable", "Rolling", "Nightly", "Silent", "Verbose", "Forked", "Static", "Dynamic", "Atomic", "Root", "Lucky"]
const LISTED := 6
# What a host can choose: [name, values, their names]. The map comes from Maps.
const RULES := {
	"wins": ["Rounds to win", [1, 2, 3, 5], ["1", "2", "3", "5"]],
	"time": ["Time", [30, 60, 99, 0], ["30 seconds", "60 seconds", "99 seconds", "No limit"]],
	"damage": ["Damage", [0.5, 1.0, 1.5, 2.0], ["0.5x", "Normal", "1.5x", "2x"]],
	"sudo": ["Sudo pickup", [false, true], ["Off", "On"]],
}
const USUAL := {"map": 0, "wins": 1, "time": 2, "damage": 1, "sudo": 0}   # places in those lists
const LONGEST_CODE := 12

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
var rules := USUAL.duplicate()   # of our own lobby
var playing_by := USUAL.duplicate()   # of the lobby we are in
var code := ""          # of our own lobby; not saved
var tip: Label          # below that, on the waiting screen
var banner: Label       # says that the lobby is open, while warming up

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
	var kept = file.get_value("online", "rules", {})
	rules = read_rules(kept if kept is Dictionary else {})

func save() -> void:
	var file := ConfigFile.new()
	file.set_value("online", "name", net.name)
	file.set_value("online", "talk", talk)
	file.set_value("online", "rules", rules)
	file.save(SETTINGS)

# Whatever is missing or odd is as usual: this also comes from other people.
static func read_rules(from: Dictionary) -> Dictionary:
	var out := USUAL.duplicate()
	for k in out:
		var v = from.get(k)
		var most: int = Maps.NAMES.size() if k == "map" else RULES[k][1].size() - 1   # one past the maps: a random one
		if (v is float or v is int) and v >= 0 and v <= most:
			out[k] = int(v)
	return out

static func value(of: Dictionary, k: String): return RULES[k][1][of[k]]

# The map, and everything that is not as usual.
func about(of: Dictionary) -> String:
	var all := [app.MAPS[of.map]]
	if of.wins != USUAL.wins:
		all.append("first to %d" % value(of, "wins"))
	if of.time != USUAL.time:
		all.append("no time limit" if value(of, "time") == 0 else "%d seconds" % value(of, "time"))
	if of.damage != USUAL.damage:
		all.append(RULES.damage[2][of.damage] + " damage")
	if of.sudo != USUAL.sudo:
		all.append("sudo")
	return ", ".join(all)

# A name for whoever has not picked one, or whose name should not be shown.
static func call_sign(n: int) -> String:
	return "%s %s" % [FIRST[n % FIRST.size()], Roster.DATA[Roster.ORDER[(n / 16) % Roster.ORDER.size()]].name.capitalize()]

func shown_name(real: String) -> String:
	return real if talk else call_sign(absi(hash(real)))

func meet() -> void:
	number = 1
	playing_by = rules.duplicate() if net.me == 0 else (net.wanted.get("rules", USUAL)).duplicate()
	if DisplayServer.get_name() != "headless" and not app.get_window().has_focus():
		app.get_window().request_attention()   # they may be doing something else while waiting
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
	note = Ui.label(app.ui, message, 20, Rect2(520, 112, 660, 90), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	note.set_meta("message", message)
	boxes = null
	shown = "?"
	net.browse()
	refresh_list()

func refresh_list() -> void:
	var ids: Array = net.lobbies.keys().slice(0, LISTED)
	var state := "Open lobbies" if not ids.is_empty() else ("Connecting..." if net.searching() else "No open lobbies right now. Host one!")
	var newer: int = net.others.values().filter(func(o): return o.newer).size()
	var older: int = net.others.size() - newer
	var up: Updater = app.updater
	if newer > 0:
		up.look_again(Updater.SOON)
	var offer: bool = up.news() != "" or (newer > 0 and not up.installed())
	var now: String = state + str(ids) + str([newer, older, offer, up.row() if offer else ""])
	if now == shown:
		return
	shown = now
	var on_offer: bool = app.cursor < app.items.size() and app.items[app.cursor].has("offer")
	var chosen = app.items[app.cursor].get("lobby") if app.cursor < app.items.size() else null
	var was: int = app.cursor
	if boxes:
		boxes.queue_free()
	boxes = Control.new()
	app.ui.add_child(boxes)
	app.menu(boxes, [
		[app.fixed("Host a lobby"), show_setup],
		[func(): return "Name: " + net.name, edit_name],
		[func(): return "Others' names, chat: " + ("On" if talk else "Off"), null, func(_d): talk = not talk; save(); shown = "?"],
		[app.fixed("Back"), app.show_title],
	], 112, 84, Vector2.ZERO)
	Ui.label(boxes, state, 24, Rect2(86, 340, 700, 40), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	var rows := []
	for id in ids:
		var l: Dictionary = net.lobbies[id]
		rows.append([app.fixed("%s   |   %s%s" % [shown_name(l.name), about(l.rules), "   |   code" if l.locked else ""]), pick_lobby.bind(id)])
	app.menu(boxes, rows, 384, 84, Vector2.ZERO, 1110, 52, true)
	for i in ids.size():
		app.items[4 + i].lobby = ids[i]
	var about_others := []
	if newer > 0:
		about_others.append("%s on a newer version. Update to join!" % ("1 lobby is" if newer == 1 else "%d lobbies are" % newer))
	elif offer:
		about_others.append("There is a new version. People who have it may not see you.")
	if older > 0:
		about_others.append("%s on an older version and can't be joined." % ("1 lobby is" if older == 1 else "%d lobbies are" % older))
	Ui.label(boxes, "\n".join(about_others), 20, Rect2(520, 206, 680, 56), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT, Color(1, 0.85, 0.3) if newer > 0 or offer else Ui.LIGHT)
	if offer:
		app.menu(boxes, [[up.row, up.press] if up.installed() else [app.fixed("Get the newest version"), func(): OS.shell_open(Updater.PAGE)]], 270, 520, Vector2.ZERO, 420, 56, true)
		app.items.back().offer = true
	app.cursor = app.items.size() - 1 if on_offer and offer else was if was < 4 else 4 + maxi(ids.find(chosen), 0)
	app.cursor = mini(app.cursor, app.items.size() - 1)
	app.paint_menu()

func wait_screen(head: String, text: String) -> void:
	app.change("waiting")
	Ui.label(app.ui, head, 56, Rect2(-560, 90, 1120, 80))
	note = Ui.label(app.ui, text, 24, Rect2(-480, 190, 960, 130))
	app.menu(app.ui, [[app.fixed("Cancel"), func(): show_lobbies()]], 350, -200, Vector2(0.5, 0))

# The settings of a lobby, before it opens.
func show_setup() -> void:
	close()
	app.change("setup")
	Ui.label(app.ui, "Your lobby", 56, Rect2(84, 24, 700, 76), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	var rows := [[app.fixed("Open the lobby"), host],
		[func(): return "Map: " + app.MAPS[rules.map], null, func(d): turn("map", d, app.MAPS.size())]]
	for k in RULES:
		rows.append([func(): return "%s: %s" % [RULES[k][0], RULES[k][2][rules[k]]], null, func(d): turn(k, d, RULES[k][1].size())])
	rows += [[func(): return "Code: " + (code if code != "" else "none, open to everyone"), edit_code], [app.fixed("Back"), show_lobbies]]
	app.menu(app.ui, rows, 128, 84, Vector2.ZERO, 560)
	app.leave = show_lobbies
	Ui.label(app.ui, "With a code, only people who know it can join. The list shows that there is one, not what it is.", 20, Rect2(690, 128, 480, 100), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT, Ui.LIGHT)

func turn(k: String, by: int, many: int) -> void:
	rules[k] = posmod(rules[k] + by, many)
	save()

func edit_code() -> void:
	open_typing("A code for your lobby. Leave it empty to let everyone in", code, LONGEST_CODE, 84, 20, 0.0, uses_pad(), func(t):
		code = Chat.clean(t, LONGEST_CODE)
		app.paint_menu())

func host() -> void:
	net.host(rules, code)
	show_waiting()

func hosting() -> bool:
	return net.me == 0 and net.state in ["host", "punch"]

func show_waiting() -> void:
	app.mode = "cpu"
	app.change("waiting")
	app.sfx.song(Sfx.MENU_SONG)
	Ui.label(app.ui, "Lobby open", 56, Rect2(-560, 70, 1120, 80))
	note = Ui.label(app.ui, "", 24, Rect2(-560, 160, 1120, 130))
	tip = Ui.label(app.ui, "Warm up while you wait. The lobby stays open, and the match starts as soon as someone joins.", 20, Rect2(-480, 300, 960, 40), Vector2(0.5, 0), HORIZONTAL_ALIGNMENT_CENTER, Ui.LIGHT)
	app.menu(app.ui, [[app.fixed("Training"), func(): app.show_select("training")], [app.fixed("Fight the CPU"), func(): app.show_select("cpu")],
		[app.fixed("Close the lobby"), show_setup]], 360, -200, Vector2(0.5, 0))

# Warming up: the lobby goes on behind the fight.
func run_behind() -> void:
	clock += 1
	net.poll()   # may start the match
	if not hosting():
		return
	if not is_instance_valid(banner) or banner.get_parent() != app.ui:
		banner = Ui.label(app.ui, "", 20, Rect2(-300, 72, 600, 30) if app.screen == "select" else Rect2(-400, -42, 800, 34), Vector2(0.5, 0 if app.screen == "select" else 1), HORIZONTAL_ALIGNMENT_CENTER, Color(0.5, 1, 0.55))
	banner.text = "%s is joining..." % shown_name(net.them) if net.state == "punch" else "Lobby open, waiting for someone to join" + ("" if net.online() else " (connecting...)")

func pick_lobby(id: String) -> void:
	if net.lobbies.has(id) and net.lobbies[id].locked:
		open_typing("The code of this lobby", "", LONGEST_CODE, 84, 20, 0.0, uses_pad(), func(t): join(id, Chat.clean(t, LONGEST_CODE)))
	else:
		join(id)

func join(id: String, password := "") -> void:
	if not net.lobbies.has(id):
		return
	var who := shown_name(net.lobbies[id].name)
	net.join(id, password)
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
		"setup":
			if not typing:
				app.run_menu(app.both_menus())
		"waiting":
			if net.state == "host":
				if app.updater.waiting():
					tip.text = "Update %s is here! People who have it may not see this lobby. Get it in the main menu." % app.updater.found.version
					tip.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
				note.text = "%s   |   %s%s\n%s" % [net.name, about(rules), "\nCode: " + code if code != "" else "",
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
	Ui.label(app.ui, about(playing_by), 17, Rect2(-300, 74, 600, 28), Vector2(0.5, 0), HORIZONTAL_ALIGNMENT_CENTER, Ui.LIGHT)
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
	start_info = {"seed": randi() | 1, "map": rules.map if rules.map < Maps.NAMES.size() else randi() % Maps.NAMES.size(), "sudo": value(rules, "sudo"),
		"wins": rules.wins, "time": rules.time, "damage": rules.damage,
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
	for v in [start_info.map, int(start_info.sudo), start_info.picks[0], start_info.picks[1], start_info.ults[0], start_info.ults[1], start_info.delay,
			start_info.wins, start_info.time, start_info.damage]:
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
			if net.me == 0 or b.get_available_bytes() != 14 or ahead < 0 or (ahead == 0 and stage != "select"):
				return
			var info := {"seed": b.get_u32(), "map": b.get_u8() % Maps.NAMES.size(), "sudo": b.get_u8() == 1}
			info.picks = [b.get_u8() % Roster.ORDER.size(), b.get_u8() % Roster.ORDER.size()]
			info.ults = [b.get_u8() % 2, b.get_u8() % 2]
			info.delay = clampi(b.get_u8(), 1, Lockstep.LONGEST)
			info.merge(read_rules({"wins": b.get_u8(), "time": b.get_u8(), "damage": b.get_u8()}))   # keeps its own map and sudo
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
