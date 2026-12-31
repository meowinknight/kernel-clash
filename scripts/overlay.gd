class_name Overlay
extends Control
# Things drawn over the fight: popup windows and paint in a player's view.
# Someone playing alone gets them across the whole screen. Two players share the screen, so
# there (and for the CPU) they cover the victim and the space around them.

var duel: Duel
var faces := {}
var alone := [false, false]
var blobs := []
var grown := [0.0, 0.0]   # KWallet, from small to big
var splat: Texture2D = load("res://art/splat.png")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Splats on a loose 4 by 3 grid: [place, size, angle, how far it runs down]. Together they cover the view.
	for i in 12:
		var cell := Vector2((i % 4 + 0.5) / 4.0 - 0.5, (i / 4 + 0.5) / 3.0 - 0.5)
		blobs.append([cell + Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.05, 0.05)), rng.randf_range(0.72, 0.92), rng.randf() * TAU, rng.randf_range(0.03, 0.12)])

func over(f: Fighter, height: float) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	return cam.unproject_position(f.get_parent().to_global(Vector3(f.pos.x, f.pos.y + height, 0))) if cam else Vector2.ZERO

# Wilber's selection: dashes that march around the part of the map that will go.
func draw_selection() -> void:
	var arena := duel.arena
	var cam := get_viewport().get_camera_3d()
	if arena.going < 0 or cam == null:
		return
	var t := arena.third(arena.going)
	t = Vector2(maxf(t.x, arena.span.x), minf(t.y, arena.span.y))
	var open := smoothstep(0.0, 1.0, clampf((arena.crop_in - 60) / 35.0, 0, 1)) * 5.0   # closes in
	var at := []
	for p in [Vector2(t.x - open, 5.2 + open), Vector2(t.y + open, 5.2 + open), Vector2(t.y + open, -1.7 - open), Vector2(t.x - open, -1.7 - open)]:
		at.append(cam.unproject_position(arena.to_global(Vector3(p.x, p.y, 2.5))))
	const DASH := 12.0
	for i in 4:
		var from: Vector2 = at[i]
		var to: Vector2 = at[(i + 1) % 4]
		var long := from.distance_to(to)
		var way := (to - from).normalized()
		draw_line(from, to, Color.BLACK, 4.0)
		var x := fmod(duel.clock * 40.0, DASH * 2) - DASH * 2
		while x < long:
			if x + DASH > 0.0:
				draw_line(from + way * maxf(x, 0.0), from + way * minf(x + DASH, long), Color.WHITE, 4.0)
			x += DASH * 2

func _draw() -> void:
	draw_selection()
	for i in 2:
		var f: Fighter = duel.fighters[i]
		if f.paint > 0:
			draw_paint(f, alone[i])
		if f.crashed > 0:
			draw_crash(f)
		if f.unmade > 0 and duel.since_ko() > 24:
			draw_end(f)
		if f.id == "kiki" and f.dumped and duel.dump > 30 and duel.phase in ["over", "match"]:
			var s := KDialog.SIZE * 1.1
			var at := (over(f, 0.9) - s / 2).clamp(Vector2(10, 370), size - s - Vector2(10, 10))
			KDialog.autosave(self, at.round(), 1.1, clampf((duel.since_ko() - 70) / 110.0, 0, 1))
		if f.cropped and f.id == "xue" and duel.phase in ["over", "match"]:
			draw_hung(f)
		if f.cropped and f.id == "puffy" and duel.since_ko() > Fighter.LEAK_GONE + 4:
			Ddb.draw(self, size, duel.since_ko() - Fighter.LEAK_GONE - 4, int(duel.clock * 60), duel.decided())
		if f.cropped and f.ascii and duel.since_ko() > 0:
			var foot := over(f, 0.0)
			f.ascii.draw_on(self, foot, foot.y - over(f, 1.0).y, duel.since_ko(), duel.decided())
		if f.cropped and f.id == "tux" and duel.since_ko() > Fighter.PANIC_AT + 4:
			Ddb.panic(self, size, duel.since_ko() - Fighter.PANIC_AT - 4, int(duel.clock * 60), duel.decided(), faces.get("tux"))
		if f.cropped and f.id == "ferris" and duel.since_ko() > 0:
			Ferris.panic(self, over(f, -0.6), duel.since_ko(), int(duel.clock * 60), duel.decided(), duel.foe_of(f).id)
		if f.cropped and f.id == "geeko" and duel.since_ko() > 0:
			Geeko.removal(self, over(f, -0.5), duel.since_ko(), int(duel.clock * 60), duel.decided())
		if f.cropped and f.id == "pidgin" and duel.since_ko() > 0:
			Buddies.list(self, over(f, 0.4) + Vector2(190, 0), size, duel.since_ko(), duel.decided(), faces, f.id, duel.foe_of(f).id)
		if f.cropped and f.id == "emule" and duel.phase in ["over", "match"]:
			Files.transfer(self, over(f, -0.3), over(f, 0.9), size, duel.since_ko(), duel.decided())
		if duel.phase == "fight" and f.state != "ko":
			var top := over(f, f.info.height + f.info.hover + 0.25)
			prompts(f, duel.foe_of(f), top, duel.notes[i].visible and duel.notes[i].text != "")
			if f.shared > 0:
				Files.link(self, over(duel.foe_of(f), 0.9), over(f, 0.9), duel.clock, f.shared)
		if f.wallet > 0 and f.state != "ko" and duel.phase == "fight":
			draw_wallet(f, i, alone[i])
		else:
			grown[i] = 0.0
		for n in f.locks:
			draw_window(f, n, alone[i], duel.glyphs[i].call("light"), n == f.locks - 1)

# Everything that lasts for a while, in a terminal over the head. More than one: on top of each other.
func prompts(f: Fighter, foe: Fighter, top: Vector2, text_above: bool) -> void:
	var rows := []   # what, how much of it is left, colour, colour of the words, shaking
	if f.id == "emule" and not text_above:
		var n := Files.count(f)
		var lost := f.lost_at > 0
		var bar := ""
		for k in Files.PARTS:
			bar += "#" if f.have & (1 << k) else "-"
		rows.append(["part corrupted" if lost else "%s %d/%d" % [Files.LIST[n][0], n, Files.PARTS], bar, Prompt.RED if lost else Color(1, 0.8, 0.25) if n == Files.PARTS else f.info.color,
			Prompt.RED if lost else Color(0.55, 0.78, 1) if f.got_at > 0 else Prompt.WHITE, sin(f.lost_at * 1.4) * f.lost_at * 0.25])
	if f.ota > 0 and not text_above:
		var k := clampf(f.ota / float(Yumi.OTA_NEED), 0.0, 1.0)
		rows.append(["%s %d%%" % ["installing" if k > 0.75 else "downloading", int(k * 100)], Prompt.cells(k), f.info.color, Prompt.WHITE, 0.0])
	if f.crab > 0:
		rows.append(["forbid(unsafe_code)", f.crab / float(Ferris.CRAB), foe.info.color, Prompt.WHITE, 0.0])
	elif f.moved != "" and foe.loan_left < Ferris.LOAN - 60:   # after the text has risen
		rows.append(["E0382: " + Ferris.path(f, f.moved).get_slice(".", 1), foe.loan_left / float(Ferris.LOAN), Prompt.RED, Prompt.RED, 0.0])
	if f.loan != "" and f.crab == 0 and f.loan_left < Ferris.LOAN - 20:
		rows.append(["&mut " + Ferris.path(foe, f.loan), f.loan_left / float(Ferris.LOAN), f.info.color, Prompt.WHITE, 0.0])
	if foe.stuck > 0:
		rows.append(["mash to peel off", Prompt.cells(foe.peel / float(Geeko.PEELS)), foe.info.color, Prompt.WHITE, sin(foe.peel * 2.0 + duel.clock * 40.0) * 2.0])
	if f.snap_left > 0:
		rows.append(["snapper rollback", f.snap_left / float(Geeko.SNAP), f.info.color, Prompt.WHITE, 0.0])
	if f.lawless > 0:
		rows.append(["unsafe { }", f.lawless / float(Ferris.UNSAFE), Prompt.RED, Prompt.RED, 0.0])
	if f.looped > 0:
		var since := Yumi.LOOP - f.looped
		var k := since % Yumi.LOOP_EVERY
		var down := k < Yumi.LOOP_DOWN
		rows.append(["booting, try %d" % (since / Yumi.LOOP_EVERY + 1) if down else "welcome", Prompt.cells(k / float(Yumi.LOOP_DOWN)), foe.info.color, Prompt.WHITE if down else Color(0.5, 1, 0.5), sin(since * 2.0) * maxf(6.0 - k, 0.0) if down else 0.0])
	if f.queued > 0:
		rows.append(["queue rank %d" % int(f.queued * 9.82), Prompt.cells(1.0 - f.queued / float(Ultimates.QUEUE_TIME)), foe.info.color, Prompt.WHITE, 0.0])
	if f.pledge > 0:
		var hot := f.pledge_rest > 20
		rows.append(["SIGABRT: " + f.broke.replace("normal", "special") if hot else "pledge walk block light", f.pledge / float(Ultimates.PLEDGE_TIME), Prompt.RED if hot else foe.info.color, Prompt.RED if hot else Prompt.WHITE, sin(f.pledge * 1.9) * 4.0 if hot else 0.0])
	var at := top if f.crab == 0 else over(f, 1.15)
	at.y = maxf(at.y, 118 + Prompt.HIGH * maxi(rows.size(), 1))
	for r in rows:
		if r[1] is String:
			Prompt.draw(self, at, r[0], r[1], r[2], r[3], r[4])
		else:
			Prompt.timer(self, at, r[0], r[1], r[2], duel.clock, r[3], r[4])
		at.y -= Prompt.HIGH + 4

func draw_window(f: Fighter, n: int, whole: bool, button: String, top: bool) -> void:
	var z := size.x * 0.5 / KDialog.SIZE.x if whole else 0.92
	var s := KDialog.SIZE * z
	var at := Vector2(size.x * (0.02 + n * 0.23), size.y * (0.17 + n * 0.15)) if whole else over(f, 0.9) - s / 2 + Vector2((n - 1) * 46, (n - 1) * 52)
	# Wobbly windows, whenever one is closed
	var k := f.lock_wait / 12.0 * 0.09
	var mid := at + s / 2
	draw_set_transform_matrix(Transform2D(Vector2(1.0 + sin(duel.clock * 31.0 + n) * k, sin(duel.clock * 26.0 + n) * k * 0.5), Vector2(sin(duel.clock * 37.0 + n) * k * 2.0, 1.0 - sin(duel.clock * 31.0 + n) * k), mid))
	KDialog.ask(self, at - mid, z, n, button if top else "")
	draw_set_transform_matrix(Transform2D.IDENTITY)

# KWallet, above whoever has to use it, for as long as that lasts. Someone playing alone gets it big once
# it wants the password.
func draw_wallet(f: Fighter, i: int, whole: bool) -> void:
	var asks := f.asking != ""
	grown[i] = lerpf(grown[i], 1.0 if asks and whole else 0.0, 0.3)
	var z := lerpf(0.8 if not asks or whole else 0.92, size.x * 0.46 / KDialog.WALLET.x, grown[i])
	var s := KDialog.WALLET * z
	var at := over(f, f.info.height + f.info.hover + 0.15) - Vector2(s.x / 2, s.y)
	at = at.lerp(Vector2(size.x / 2 - s.x / 2, 116), grown[i])
	at.x += sin(f.mistyped * 1.3) * f.mistyped * 0.5   # shakes its head
	at = at.clamp(Vector2(10, 112), size - s - Vector2(10, 10))
	var glyph: Callable = duel.glyphs[i]
	if not asks:
		KDialog.wallet_waits(self, at.round(), z, [[glyph.call("heavy"), Duel.BUTTON_COLORS.heavy], [glyph.call("special"), Duel.BUTTON_COLORS.special]], ceili(f.wallet / 60.0))
		return
	var keys := []
	for n in f.password.size():
		keys.append([glyph.call(f.password[n]), Duel.BUTTON_COLORS[f.password[n]], n < f.typed])
	KDialog.wallet(self, at.round(), z, f.move_name("ultimate" if f.asking == "special" and f.meter >= Fighter.MAX_METER else "special" if f.asking == "normal" else f.asking), keys, f.mistyped > 0)

# Xfce about Xue, who does not answer: the mouse says yes, and the window goes into the panel.
func draw_hung(f: Fighter) -> void:
	var t := duel.since_ko()
	var click := Fighter.HUNG_GONE - 30
	var button := Xfwm.panel(self, size, clampf((t - 6) / 12.0, 0, 1), "xue", t < Fighter.HUNG_GONE + 6)
	if t >= 24 and t < click + 6:
		var s := Xfwm.SIZE * 1.05
		var at := (over(f, 0.2) - Vector2(s.x / 2, 0)).clamp(Vector2(10, 330), size - s - Vector2(10, 50))
		Xfwm.warning(self, at.round(), 1.05, "Xue", smoothstep(0.0, 1.0, clampf((t - 44) / float(click - 52), 0, 1)), t >= click)
	elif t >= click + 6 and t < Fighter.HUNG_GONE:   # outlines on the way down, as xfwm4 draws them
		var from := Rect2(over(f, 1.0) - Vector2(80, 110), Vector2(160, 220))
		for n in 4:
			var k := clampf((t - click - 6) / 24.0 - n * 0.09, 0, 1)
			draw_rect(Rect2(from.position.lerp(button.position, k), from.size.lerp(button.size, k)), Color(1, 1, 1, 0.8 - n * 0.18), false, 2.0)

# KDE's crash handler, above whoever crashed.
func draw_crash(f: Fighter) -> void:
	var s := DrKonqi.SIZE * DrKonqi.K
	var at := over(f, f.info.height + f.info.hover + 0.1) - Vector2(s.x / 2, s.y)
	at = at.clamp(Vector2(10, 112), size - s - Vector2(10, 10))
	DrKonqi.draw(self, at.round(), f.info.name.capitalize(), 1.0 - f.crashed / float(Ultimates.CRASH_TIME))

# Konqi himself, in the place where he was. He is only restarted if there is another round.
func draw_end(f: Fighter) -> void:
	var s := DrKonqi.SIZE * DrKonqi.K
	var at := (over(f, 0.9) - s / 2).clamp(Vector2(10, 330), size - s - Vector2(10, 10))
	DrKonqi.draw(self, at.round(), f.info.name.capitalize(), clampf((duel.since_ko() - 24) / 130.0, 0, 1), duel.lost() == f and duel.decided())

func draw_paint(f: Fighter, whole: bool) -> void:
	var c := Color(f.paint_color, clampf(f.paint / 40.0, 0, 1))
	var mid := size / 2 if whole else over(f, 0.9)
	var area := size * Vector2(1.05, 1.05) if whole else Vector2(400, 330)
	var since := Ultimates.PAINT_TIME - f.paint
	for i in blobs.size():   # one splash after the other, and all of it runs down
		var b: Array = blobs[(i * 5) % blobs.size()]
		var here := since - i * 3
		if here < 0:
			continue
		var wide: float = b[1] * area.y * (1.0 + 0.25 * exp(-here * 0.25) * cos(here * 0.5)) * minf(0.4 + here * 0.15, 1.0)
		var at: Vector2 = mid + b[0] * area + Vector2(0, b[3] * area.y * here / 200.0)
		draw_set_transform(at, b[2])
		draw_texture_rect(splat, Rect2(-wide / 2, -wide / 2, wide, wide), false, c)
		draw_set_transform(Vector2.ZERO)
		for k in 3:
			var x: float = at.x + (k - 1) * wide * 0.2 + sin(i * 7.0 + k * 3.0) * wide * 0.06
			var thick: float = area.y * (0.012 + 0.008 * absf(sin(i * 3.0 + k)))
			var down: float = wide * 0.25 + minf(here * (0.5 + absf(sin(i * 5.0 + k * 2.0))), 160.0) * area.y / 420.0
			draw_line(Vector2(x, at.y), Vector2(x, at.y + down), c, thick * 2)
			draw_circle(Vector2(x, at.y + down), thick * 1.25, c)
	draw_set_transform(Vector2.ZERO)
