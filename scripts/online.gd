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
const FIRST := ["Lazy", "Free", "Busy", "Tiny", "Brave", "Stable", "Rolling", "Nightly", "Silent", "Verbose", "Forked", "Static", "Dynamic", "Atomic", "Root", "Lucky"]
const LISTED := 7

var app
var net := Net.new()
var step: Lockstep
var stage := ""         # select, fight, after: only while connected
var number := 1         # of the current or coming match
var title := [randi() % FIRST.size(), randi() % Roster.ORDER.size()]
var shown := ""         # what the list looks like right now
var boxes: Control
var note: Label
var start_info := {}
var guest_ready := false
var again := [false, false]
var clock := 0

func _init(the_app) -> void:
	app = the_app
	net.linked.connect(func(): number = 1; go_select())
	net.packet.connect(receive)
	net.failed.connect(func(why): show_lobbies(why))
	net.lost.connect(func(why): show_lobbies(why))

# Names are made of two known words, so nobody can put just any text on your screen.
static func call_sign(n: Array) -> String:
	return "%s %s" % [FIRST[n[0] % FIRST.size()], Roster.DATA[Roster.ORDER[n[1] % Roster.ORDER.size()]].name]

func close() -> void:
	stage = ""
	step = null
	net.leave()

func tell(kind: int, values: Array) -> void:
	net.send(kind, PackedByteArray([number & 255] + values))

# ---- finding someone ----

func show_lobbies(message := "") -> void:
	close()
	app.change("lobbies")
	app.sfx.song("music_menu")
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
		[func(): return "You are: " + call_sign(title), null, func(_d): title = [randi() % FIRST.size(), randi() % Roster.ORDER.size()]],
		[app.fixed("Back"), app.show_title],
	], 112, 84, Vector2.ZERO)
	Ui.label(boxes, state, 24, Rect2(86, 288, 700, 40), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	var rows := []
	for id in ids:
		var l: Dictionary = net.lobbies[id]
		var map: String = app.MAPS[l.map] if l.map >= 0 and l.map < app.MAPS.size() else "?"
		rows.append([app.fixed("%s   |   %s%s" % [call_sign(l.name), map, "   |   sudo" if l.sudo else ""]), join.bind(id)])
	app.menu(boxes, rows, 332, 84, Vector2.ZERO, 700, 52, true)
	for i in ids.size():
		app.items[3 + i].lobby = ids[i]
	app.cursor = was if was < 3 else 3 + maxi(ids.find(chosen), 0)
	app.cursor = mini(app.cursor, app.items.size() - 1)
	app.paint_menu()

func wait_screen(head: String, text: String) -> void:
	app.change("waiting")
	Ui.label(app.ui, head, 56, Rect2(-560, 90, 1120, 80))
	note = Ui.label(app.ui, text, 24, Rect2(-480, 190, 960, 130))
	app.menu(app.ui, [[app.fixed("Cancel"), func(): show_lobbies()]], 350, -200, Vector2(0.5, 0))

func host() -> void:
	wait_screen("Lobby open", "")
	net.host(title, app.map, app.pickups)

func join(id: String) -> void:
	if not net.lobbies.has(id):
		return
	var who := call_sign(net.lobbies[id].name)
	net.join(id)
	wait_screen("Joining " + who, "Looking for a way through...")

# ---- every frame ----

func run() -> void:
	clock += 1
	net.poll()   # may change the screen
	match app.screen:
		"lobbies":
			refresh_list()
			app.run_menu(app.both_menus())
		"waiting":
			if net.state == "host":
				note.text = "%s   |   %s%s\n%s" % [call_sign(title), app.MAPS[app.map], "   |   sudo" if app.pickups else "",
					"Connecting to the lobby list..." if net.searching() else "Waiting for someone to join"]
			elif net.state == "punch":
				note.text = "Found each other. Connecting..."
			app.run_menu(app.both_menus())
		"select":
			run_select()
		"fight":
			run_fight()

func go_select() -> void:
	stage = "select"
	step = null
	app.show_select("online")

func run_select() -> void:
	var me := net.me
	var m: Dictionary = app.controls[0].menu()
	if m.start or (m.back and not app.locked[me]):
		app.sfx.play("back")
		show_lobbies("You left.")
		return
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
	app.start_match(info)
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
	var m: Dictionary = app.both_menus()
	if app.paused:   # the menu is open, but the fight goes on
		if m.start and stage == "fight":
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
		var both := step.step(func(): return {} if app.paused else app.controls[0].human())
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
	return [[app.fixed("Resume"), app.close_pause], [app.fixed("Leave the match"), func(): show_lobbies("You left.")]]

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
		AFTER:
			if ahead == 0 and stage == "after":
				again[other] = b.get_u8() == 1
