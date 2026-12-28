class_name Files
# What eMule does: every hit gets him one of the 9 parts of a file, and his special opens what he has.
# The more parts, the bigger the file, and each one does something else.

const PARTS := 9
const ALL := (1 << PARTS) - 1
const LENT := 4           # what Gnu opens with a copy of this special
const MINE_TIME := 600
const DISC_AIMS := 30     # frames gentoo.iso follows the foe before it falls
const DISC_WIDE := 1.25
const FOLDER_HIT := {"damage": 8, "stun": 26, "push": Vector2(4, 3), "no_meter": true}
const PEER_HIT := {"damage": 2, "stun": 9, "push": Vector2(0.8, 2), "no_meter": true, "small": true, "no_part": true}
const SHARED_TIME := 480
const LIST := [   # by the number of parts: name, what it does, damage, stun, push
	["untitled.part", "shot", 3, 16, Vector2(2, 1)],
	["readme.txt", "shot", 5, 20, Vector2(3, 2)],
	["cat.gif", "hop", 8, 24, Vector2(4, 5)],
	["song.mp3", "wave", 9, 26, Vector2(4, 3)],
	["photos.zip", "zip", 5, 22, Vector2(2, 4)],
	["setup.exe", "mine", 15, 36, Vector2(6, 11)],
	["movie.avi", "roll", 14, 32, Vector2(7, 6)],
	["fonts.rar", "zip", 6, 24, Vector2(2, 5)],
	["all_seasons.mkv", "roll", 19, 36, Vector2(9, 8)],
	["gentoo.iso", "disc", 27, 44, Vector2(8, 11)],
]
const INSIDE := {4: ["1.jpg", "2.jpg", "3.jpg"], 7: ["A", "a", "g", "&", "?"]}

static func count(f: Fighter) -> int:
	if f.id != "emule":
		return LENT
	var n := 0
	for i in PARTS:
		n += (f.have >> i) & 1
	return n

# A hit moves parts: eMule gets one for his, and loses one when a combo starts on him.
static func scored(d: Duel, by: Fighter, victim: Fighter, m: Dictionary) -> void:
	if by.id == "emule" and not m.has("no_part") and by.have != ALL:
		by.have |= 1 << pick(by, false)
		by.got_at = 14
		Fx.chunk(d, Vector3(victim.pos.x, victim.pos.y + 1.0, 0.5), by)
	if victim.id == "emule" and victim.combo == 1 and victim.have > 0:
		victim.have &= ~(1 << pick(victim, true))
		victim.lost_at = 24

static func pick(f: Fighter, there: bool) -> int:
	var all := range(PARTS).filter(func(i): return bool(f.have & (1 << i)) == there)
	return all[f.rng.randi() % all.size()]

static func hit(n: int) -> Dictionary:
	return {"damage": LIST[n][2], "stun": LIST[n][3], "push": LIST[n][4], "no_part": true}

static func open(d: Duel, f: Fighter) -> void:
	var foe := d.foe_of(f)
	var n := count(f)
	f.have = 0
	var how: String = LIST[n][1]
	var from := f.pos + Vector2(f.facing * 0.6, 1.2)
	var t := {"owner": f, "n": n, "how": how, "move": hit(n), "pos": from, "vel": Vector2(f.facing * 13.0, 1.5), "life": 90, "age": 0, "size": 0.25}
	match how:
		"hop": t.merge({"vel": Vector2(f.facing * 7.5, 4.0), "life": 130}, true)
		"wave": t.merge({"vel": Vector2(f.facing * 8.5, 0), "life": 110}, true)
		"zip":
			var far := f.facing * clampf(absf(foe.pos.x - from.x), 1.5, 8.0)
			t.merge({"vel": Vector2(far / 0.55, 5.5), "life": 100, "size": 0.35}, true)
		"mine":
			for q in d.things:   # one at a time
				if q.kind == "file" and q.owner == f and q.how == "mine":
					q.life = 0
			t.merge({"vel": Vector2(f.facing * 4.5, 4.0), "life": MINE_TIME, "size": 0.35}, true)
		"roll": t.merge({"vel": Vector2(f.facing * (8.0 if n == 6 else 9.0), 2.0), "life": 150, "size": 0.45 if n == 6 else 0.7}, true)
		"disc": t.merge({"pos": Vector2(foe.pos.x, foe.pos.y + 5.2), "vel": Vector2.ZERO, "life": 200, "ground": foe.pos.y, "done": false}, true)
	d.add_thing("disc" if how == "disc" else "file", Fx.file(n), t)
	d.say(f, "open " + LIST[n][0])
	d.sound.emit("throw" if n < 9 else "bell")

static func step(d: Duel, t: Dictionary, foe: Fighter) -> void:
	match t.kind:
		"file": step_file(d, t, foe)
		"disc": step_disc(d, t, foe)
		"folder": step_folder(d, t, foe)
		"torrent": step_torrent(d, t, foe)

static func step_file(d: Duel, t: Dictionary, foe: Fighter) -> void:
	t.age += 1
	var fighting := d.phase == "fight"
	var r: float = t.size
	if t.get("lying", false):
		t.pos = Vector2(t.on.mid() + t.off, t.on.top + r)
		t.node.position = Vector3(t.pos.x, t.pos.y, 0.0)
		t.node.visible = t.life > 90 or (t.life / 6) % 2 == 0
		if fighting and t.age > 20 and Skills.touches(t.pos, r + 0.1, foe):
			var what := d.strike(foe, t.move, 1 if foe.pos.x >= t.pos.x else -1)
			if what != "miss":
				t.life = 0
				if what != "parry":
					Fx.pop(d, Vector3(t.pos.x, t.pos.y + 1.5, 0.6), "it was a virus", Color(1, 0.35, 0.3))
				Fx.explosion(d, Vector3(t.pos.x, t.pos.y + 0.3, 0.4), 1.5)
				d.sound.emit("explosion")
		return
	match t.how:
		"shot": t.vel.y -= 5.0 * Fighter.DT
		"hop", "zip", "mine", "piece": t.vel.y -= 20.0 * Fighter.DT
		"roll": t.vel.y -= 24.0 * Fighter.DT
		"wave":   # up and down, and a little after the foe
			t.vel.y = Exact.cosine(t.age * 0.22) * 5.0 + clampf((foe.pos.y + 0.9 - t.pos.y) * 1.5, -2.5, 2.5)
	t.pos += t.vel * Fighter.DT
	var dir := 1 if t.vel.x >= 0 else -1
	if fighting and Skills.touches(t.pos, r, foe) and (t.how != "piece" or t.age > 5):
		if d.strike(foe, t.move, dir) != "miss":
			if t.how == "zip":
				unzip(d, t)
			t.life = 0
	var ground: Arena.Floor = d.arena.landed(t.pos, r, t.vel.y <= 0.0)
	if t.life > 0 and ground:
		match t.how:
			"hop":
				t.pos.y = ground.top + r
				t.vel.y = 7.0
				d.sound.emit("jump")
			"roll":
				if t.pos.y < ground.top - 0.1:   # ran into a wall
					t.life = 0
				else:
					t.pos.y = ground.top + r
					t.vel.y = 0.0
			"zip":
				unzip(d, t)
				t.life = 0
			"mine":
				t.lying = true
				t.node.get_child(0).rotation.z = 0.0
				t.age = 0
				t.on = ground
				t.off = t.pos.x - ground.mid()
				t.vel = Vector2.ZERO
			_: t.life = 0
	if t.pos.y < -7.0:
		t.life = 0
	if t.life <= 0:
		d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.owner.info.color, 8, 0.8)
	t.node.position = Vector3(t.pos.x, t.pos.y, 0.1)
	var body: Node3D = t.node.get_child(0)
	match t.how:
		"roll": body.rotation.z -= t.vel.x * Fighter.DT / r
		"zip", "mine", "piece": body.rotation.z -= dir * 0.14
		"hop": t.node.scale = Vector3(1.0 - t.vel.y * 0.02, 1.0 + t.vel.y * 0.02, 1.0)

static func unzip(d: Duel, t: Dictionary) -> void:
	var all: Array = INSIDE[t.n]
	for i in all.size():
		var out := (i - (all.size() - 1) / 2.0)
		d.add_thing("file", Fx.file_piece(t.n, all[i]), {"owner": t.owner, "n": t.n, "how": "piece", "move": t.move, "pos": t.pos + Vector2(out * 0.25, 0.4),
			"vel": Vector2(out * 2.6, 7.5 - absf(out) * 0.8), "life": 90, "age": 0, "size": 0.25})
	d.sound.emit("break")

# The biggest one does not fly: it comes down on the foe, flat side to the front.
static func step_disc(d: Duel, t: Dictionary, foe: Fighter) -> void:
	t.age += 1
	if t.age < DISC_AIMS:
		var goal := d.arena.nearest(foe.pos, 0.0)
		t.pos = t.pos.lerp(goal + Vector2(0, 5.2), 0.2)
		t.ground = goal.y
	elif not t.get("done", false):
		t.vel.y = maxf(t.vel.y - 60.0 * Fighter.DT, -22.0)
		t.pos.y += t.vel.y * Fighter.DT
		if d.phase == "fight" and t.age > DISC_AIMS + 3 and Rect2(t.pos - Vector2(DISC_WIDE, DISC_WIDE), Vector2(DISC_WIDE, DISC_WIDE) * 2).intersects(foe.hurtbox()):
			t.done = d.strike(foe, t.move, 1 if foe.pos.x >= t.pos.x else -1) != "miss"
		if t.pos.y <= t.ground + DISC_WIDE:
			t.pos.y = t.ground + DISC_WIDE
			t.done = true
		if t.done:
			t.life = 40
			d.shake = maxf(d.shake, 0.5)
			d.sound.emit("boom")
			for i in 7:
				d.burst(Vector3(t.pos.x - 1.2 + i * 0.4, t.ground + 0.1, 0.6), Color(0.8, 0.8, 0.9), 5, 1.1)
	else:   # tips over like a coin
		t.pos.y = move_toward(t.pos.y, t.ground + DISC_WIDE * clampf(t.life / 40.0, 0.05, 1.0), 0.1)
		t.node.rotation.x = -PI / 2 * (1.0 - t.life / 40.0)
	t.node.position = Vector3(t.pos.x, t.pos.y, 0.0)
	t.node.get_child(0).rotation.z += 0.2 if not t.get("done", false) else 0.0

# ---- Shared folder ----

static func step_folder(d: Duel, t: Dictionary, foe: Fighter) -> void:
	t.pos += t.vel * Fighter.DT
	t.node.position = Vector3(t.pos.x, t.pos.y, 0.2)
	t.node.rotation.y += 0.3
	if d.phase != "fight" or not Skills.touches(t.pos, 0.45, foe):
		return
	var what := d.strike(foe, FOLDER_HIT, 1 if t.vel.x >= 0 else -1)
	if what == "miss":
		return
	t.life = 0
	if what in ["hit", "break"]:
		foe.shared = SHARED_TIME
		Fx.pop(d, Vector3(foe.pos.x, foe.pos.y + 2.2, 0.6), "folder is now shared", t.owner.info.color)
		d.sound.emit("bell")

# What eMule loses, the foe loses half of. It never kills.
static func share(d: Duel, f: Fighter, lost: int) -> void:
	var foe := d.foe_of(f)
	if foe.shared == 0 or f.id != "emule" or lost <= 0 or foe.hp <= 1:
		return
	var half := ceili(lost / 2.0)
	foe.hp = maxi(foe.hp - half, 1)
	foe.rig.flash = 0.7
	Fx.pop(d, Vector3(foe.pos.x, foe.pos.y + 1.9, 0.6), "shared: -%d" % half, f.info.color)

# ---- Peer to peer ----

# The file over the foe that the peers put together. It falls once no peer is left.
static func step_torrent(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var f: Fighter = t.owner
	t.age += 1
	var coming := f.state == "ult" or d.things.any(func(q): return q.get("torrent") == t and q.life > 0)
	if t.wait >= 0 or not coming:
		t.wait += 1
	if t.wait < 26:
		t.life = 200
		var goal := d.arena.nearest(foe.pos, 0.0)
		t.pos = t.pos.lerp(Vector2(foe.pos.x, maxf(goal.y, foe.pos.y) + 2.75), 0.12)
		if t.wait == 0 and t.got == 0:
			d.say(f, "no sources")
			t.life = 0
	else:
		t.vel -= 55.0 * Fighter.DT
		t.pos.y += t.vel * Fighter.DT
		var half := Vector2(0.45 + t.got * 0.1, 0.4 + t.got * 0.05)
		if d.phase == "fight" and Rect2(t.pos - half, half * 2).intersects(foe.hurtbox()):
			var m := {"damage": 7 + t.got * 3, "stun": 40, "push": Vector2(7, 10), "no_meter": true, "no_part": true, "fresh": true}
			if d.strike(foe, m, 1 if foe.pos.x >= f.pos.x else -1) != "miss":
				t.life = 0
		if d.arena.landed(t.pos, half.y, true) or t.pos.y < -7.0:
			t.life = 0
		if t.life == 0:
			d.shake = maxf(d.shake, 0.08 * t.got)
			d.sound.emit("boom")
			Rubble.make(d, t.pos, 0.6 + t.got * 0.12, 0.0, Vector2.ZERO, Color(0.3, 0.5, 1))
	t.node.position = Vector3(t.pos.x, t.pos.y + sin(t.age * 0.1) * 0.05, 0.1)
	for i in 6:
		t.node.get_child(i).visible = i < t.got
	t.node.get_child(6).text = "%d of 6 parts" % t.got if t.wait < 0 else "complete" if t.got == 6 else "good enough"

# ---- drawn over the fight ----

const BLUE := Color(0.25, 0.5, 1)
const DEEP := Color(0.02, 0.02, 1)       # eMule's own blue
const EMPTY := Color(0.09, 0.09, 0.1)

# One stretch of a progress bar, round like a tube.
static func tube(on: Control, r: Rect2, c: Color) -> void:
	var dark := c.darkened(0.6)
	var lit := c.lightened(0.12)
	var mid := r.size.y * 0.45
	for q in [[0.0, mid, dark, lit], [mid, r.size.y, lit, dark]]:
		var a := r.position + Vector2(0, q[0])
		var b := Vector2(r.end.x, r.position.y + q[1])
		on.draw_polygon(PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]), PackedColorArray([q[2], q[2], q[3], q[3]]))

# The parts he has, as eMule draws a download: with a green line on top for how much that is.
static func bar(on: Control, r: Rect2, have: int, bright := 1.0) -> void:
	on.draw_rect(r.grow(2), Color(0, 0, 0, 0.8))
	var w := r.size.x / PARTS
	var n := 0
	for i in PARTS:
		var there := bool(have & (1 << i))
		n += int(there)
		tube(on, Rect2(r.position + Vector2(i * w, 0), Vector2(w - 1, r.size.y)), (Color(0.1, 0.2, 1) if there else Color(0.3, 0.3, 0.32)).lerp(Color.WHITE, 1.0 - bright))
	on.draw_rect(Rect2(r.position - Vector2(0, 1), Vector2(r.size.x * n / PARTS, 3)), Color(0.1, 0.95, 0.2))

# A sheet with a folded corner and the colour of what is in it.
static func sheet(on: Control, at: Vector2, n: int) -> void:
	const COLORS := [Color(0.6, 0.6, 0.6), Color(0.3, 0.5, 0.8), Color(1, 0.6, 0.2), Color(0.25, 0.75, 0.45), Color(0.95, 0.75, 0.2), Color(0.85, 0.2, 0.15),
		Color(0.5, 0.35, 0.8), Color(0.65, 0.3, 0.65), Color(0.35, 0.25, 0.7), Color(0.45, 0.4, 0.85)]
	on.draw_colored_polygon(PackedVector2Array([at, at + Vector2(12, 0), at + Vector2(18, 6), at + Vector2(18, 24), at + Vector2(0, 24)]), Color(0.96, 0.97, 1))
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(12, 0), at + Vector2(12, 6), at + Vector2(18, 6)]), Color(0.7, 0.74, 0.82))
	on.draw_rect(Rect2(at + Vector2(3, 11), Vector2(12, 9)), COLORS[n])

static func download(on: Control, to: Vector2, f: Fighter) -> void:
	const SIZE := Vector2(196, 40)
	var at := (to - Vector2(SIZE.x / 2, SIZE.y)).round()
	at.x += sin(f.lost_at * 1.4) * f.lost_at * 0.25
	var n := count(f)
	var full := n == PARTS
	var edge := Color(1, 0.3, 0.25) if f.lost_at > 0 else Color(0.4, 0.65, 1) if f.got_at > 0 else Color(1, 0.8, 0.25) if full else Color(0.45, 0.5, 0.6)
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.1, 0.11, 0.14, 0.88), edge, 5)
	sheet(on, at + Vector2(8, 8), n)
	KDialog.say(on, at + Vector2(33, 16), "part corrupted" if f.lost_at > 0 else LIST[n][0], 1.0, Color(1, 0.45, 0.4) if f.lost_at > 0 else Color.WHITE, 14)
	var many := "%d/%d" % [n, PARTS]
	KDialog.say(on, at + Vector2(SIZE.x - 32, 16), many, 1.0, Color(1, 0.8, 0.25) if full else Color(0.7, 0.75, 0.85), 13)
	bar(on, Rect2(at + Vector2(34, 23), Vector2(SIZE.x - 44, 10)), f.have, 1.0 - f.got_at / 20.0)

# What runs from eMule to whoever shares his folder: small folders on a glowing line.
static func link(on: Control, from: Vector2, to: Vector2, clock: float, left: int) -> void:
	if left < 60 and (left / 5) % 2 == 1:
		return
	var long := from.distance_to(to)
	var bow := func(k: float) -> Vector2:
		return from.lerp(to, k) - Vector2(0, sin(k * PI) * minf(long * 0.18, 60.0))
	var line := PackedVector2Array()
	for i in 25:
		line.append(bow.call(i / 24.0))
	on.draw_polyline(line, Color(0.3, 0.6, 1, 0.22), 9.0, true)
	on.draw_polyline(line, Color(0.55, 0.8, 1, 0.75), 2.5, true)
	var many := clampi(int(long / 90.0), 1, 6)
	for i in many:
		var k := fmod(clock * 0.7 + i / float(many), 1.0)
		var c: Vector2 = bow.call(k)
		var z := minf(minf(k, 1.0 - k) * 8.0, 1.0)
		on.draw_rect(Rect2(c + Vector2(-11, -11) * z, Vector2(9, 5) * z), Color(0.3, 0.55, 1))
		on.draw_rect(Rect2(c + Vector2(-11, -7) * z, Vector2(22, 15) * z), Color(0.3, 0.55, 1))
		on.draw_rect(Rect2(c + Vector2(-9, -3) * z, Vector2(18, 9) * z), Color(0.7, 0.85, 1))

# The small pictures in the toolbar, about 22 pixels wide.
static func icon(on: Control, n: int, c: Vector2) -> void:
	var globe := func(at: Vector2, r: float) -> void:
		on.draw_circle(at, r, Color(0.3, 0.5, 0.85), true, -1, true)
		on.draw_arc(at, r * 0.55, 0.3, 2.6, 10, Color(0.85, 0.93, 1), 2.0, true)
	var bubble := func(color: Color) -> void:
		on.draw_circle(c, 10, Color(0.25, 0.45, 0.85), true, -1, true)
		on.draw_circle(c, 8, Color(0.95, 0.97, 1), true, -1, true)
		on.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 5), c + Vector2(-1, 9), c + Vector2(-9, 12)]), Color(0.25, 0.45, 0.85))
		on.draw_rect(Rect2(c + Vector2(-1.5, -6), Vector2(3, 7)), color)
		on.draw_rect(Rect2(c + Vector2(-1.5, 3), Vector2(3, 3)), color)
	match n:
		0: on.draw_colored_polygon(PackedVector2Array([c + Vector2(2, -11), c + Vector2(-7, 2), c + Vector2(-1, 2), c + Vector2(-4, 11), c + Vector2(7, -3), c + Vector2(1, -3), c + Vector2(6, -11)]), Color(1, 0.72, 0.05))
		1: globe.call(c, 10.0)
		2:
			on.draw_rect(Rect2(c - Vector2(6, 11), Vector2(12, 22)), Color(0.6, 0.72, 0.88))
			for y in [-7, -3, 1]:
				on.draw_line(c + Vector2(-4, y), c + Vector2(4, y), Color(0.3, 0.4, 0.6), 1.5)
		3:
			on.draw_rect(Rect2(c + Vector2(-10, -2), Vector2(20, 12)), Color(0.35, 0.75, 0.2))
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -11), c + Vector2(0, -4), c + Vector2(-10, -4)]), Color(0.1, 0.6, 0.15))
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(5, -2), c + Vector2(0, -9), c + Vector2(10, -9)]), Color(0.85, 0.1, 0.1))
		4:
			on.draw_circle(c + Vector2(-2, -2), 7, Color(0.8, 0.9, 1), true, -1, true)
			on.draw_arc(c + Vector2(-2, -2), 7, 0, TAU, 20, Color(0.4, 0.4, 0.45), 2.0, true)
			on.draw_line(c + Vector2(3, 3), c + Vector2(10, 10), Color(0.45, 0.35, 0.25), 3.5, true)
		5:
			on.draw_rect(Rect2(c + Vector2(-9, -3), Vector2(18, 13)), Color(0.78, 0.5, 0.22))
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -3), c + Vector2(9, -3), c + Vector2(5, -9), c + Vector2(-5, -9)]), Color(0.92, 0.7, 0.4))
		6: bubble.call(Color(0.85, 0.15, 0.1))
		7: globe.call(c, 9.0)
		8:
			on.draw_rect(Rect2(c - Vector2(11, 9), Vector2(22, 18)), Color(0.15, 0.4, 0.65))
			on.draw_polyline(PackedVector2Array([c + Vector2(-10, 1), c + Vector2(-5, 1), c + Vector2(-2, -7), c + Vector2(2, 7), c + Vector2(5, 0), c + Vector2(10, 0)]), Color(0.5, 1, 0.9), 1.5, true)
		9:
			for k in 8:
				on.draw_line(c, c + Vector2.from_angle(k * TAU / 8) * 11, Color(0.9, 0.55, 0.1), 5.0, true)
			on.draw_circle(c, 8, Color(0.95, 0.62, 0.15), true, -1, true)
			on.draw_circle(c, 3, Color(0.85, 0.9, 1), true, -1, true)

# How it ends, in eMule's own window: every part of him arrives there, but for the last one.
# t: frames since the knock-out.
static func transfer(on: Control, to: Vector2, him: Vector2, area: Vector2, t: int, ends: bool) -> void:
	const SIZE := Vector2(676, 196)
	const CELLS := 78
	const LAST := 53
	const INK := Color(0.08, 0.08, 0.1)
	const LINE := Color(0.78, 0.8, 0.84)
	var at := (to - Vector2(SIZE.x / 2, 0)).clamp(Vector2(10, 330), area - SIZE - Vector2(10, 8)).round()
	var done := clampf((t - 16) / float(Fighter.PARTS_GONE - 16), 0, 1)
	var say := func(x: float, y: float, text: String, color := INK, points := 11) -> void:
		KDialog.say(on, at + Vector2(x, y), text, 1.0, color, points)
	var fade := func(r: Rect2, top: Color, low: Color) -> void:
		on.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([top, top, low, low]))
	# The frame
	DrKonqi.box(on, Rect2(at + Vector2(3, 4), SIZE), Color(0, 0, 0, 0.35), Color.TRANSPARENT, 7)
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.74, 0.76, 0.79), Color(0.2, 0.2, 0.22), 7)
	fade.call(Rect2(at + Vector2(3, 3), Vector2(SIZE.x - 6, 20)), Color(0.9, 0.91, 0.93), Color(0.7, 0.72, 0.75))
	donkey(on, at + Vector2(16, 14))
	say.call(28, 18, "eMule v0.50a", INK, 12)
	for q in [[88, 26, Color(0.82, 0.84, 0.87)], [62, 22, Color(0.82, 0.84, 0.87)], [40, 35, Color(0.8, 0.22, 0.14)]]:
		DrKonqi.box(on, Rect2(at + Vector2(SIZE.x - q[0], 1), Vector2(q[1], 15)), q[2], Color(0.35, 0.35, 0.4), 2)
	on.draw_line(at + Vector2(SIZE.x - 80, 11), at + Vector2(SIZE.x - 70, 11), Color(0.25, 0.25, 0.3), 2.0)
	on.draw_rect(Rect2(at + Vector2(SIZE.x - 55, 5), Vector2(8, 6)), Color(0.25, 0.25, 0.3), false, 1.5)
	for k in [-1, 1]:
		on.draw_line(at + Vector2(SIZE.x - 27, 8 - 3 * k), at + Vector2(SIZE.x - 18, 8 + 3 * k), Color.WHITE, 2.0, true)
	# The toolbar
	fade.call(Rect2(at + Vector2(5, 23), Vector2(SIZE.x - 10, 44)), Color(0.87, 0.92, 1), Color(0.55, 0.7, 0.95))
	const TOOLS := ["Disconnect", "Kad", "Servers", "Transfers", "Search", "Shared Files", "Messages", "IRC", "Statistics", "Options"]
	for n in TOOLS.size():
		var x := 40.0 + n * 66.0
		if n == 3:
			DrKonqi.box(on, Rect2(at + Vector2(x - 31, 24), Vector2(62, 42)), Color(0.5, 0.58, 0.7), Color(0.2, 0.25, 0.35), 3)
		icon(on, n, at + Vector2(x, 38))
		var wide := ThemeDB.fallback_font.get_string_size(TOOLS[n], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		say.call(x - wide / 2, 62, TOOLS[n])
	# The list
	on.draw_rect(Rect2(at + Vector2(5, 67), Vector2(SIZE.x - 10, SIZE.y - 72)), Color(0.94, 0.94, 0.95))
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(17, 81), at + Vector2(11, 75), at + Vector2(23, 75)]), Color(0.1, 0.65, 0.15))
	say.call(28, 82, "Downloads (1)")
	on.draw_rect(Rect2(at + Vector2(9, 88), Vector2(SIZE.x - 18, 80)), Color.WHITE)
	on.draw_rect(Rect2(at + Vector2(9, 88), Vector2(SIZE.x - 18, 80)), Color(0.55, 0.57, 0.62), false, 1.0)
	fade.call(Rect2(at + Vector2(10, 89), Vector2(SIZE.x - 20, 17)), Color.WHITE, Color(0.92, 0.93, 0.95))
	for q in [[16, "File Name"], [98, "Size"], [162, "Completed"], [232, "Speed"], [308, "Progress"], [472, "Sources"], [524, "Status"], [606, "Remaining"]]:
		say.call(q[0], 102, q[1])
		if q[0] > 16:
			on.draw_line(at + Vector2(q[0] - 6, 90), at + Vector2(q[0] - 6, 105), LINE, 1.0)
	on.draw_line(at + Vector2(10, 106), at + Vector2(SIZE.x - 10, 106), LINE, 1.0)
	var stuck := done >= 1.0
	say.call(16, 121, "emule.iso")
	say.call(98, 121, "700.00 MB")
	say.call(162, 121, "%.2f MB" % (done * 698.6))
	say.call(232, 121, "%.2f KB/s" % (506.1 + sin(t * 0.7) * 40.0) if not stuck else "")
	say.call(472, 121, "0" if stuck and ends else "1 (0)" if stuck else "21 (6)")
	say.call(524, 121, "Waiting" if stuck else "Downloading", Color(0.75, 0.1, 0.1) if stuck else INK)
	say.call(606, 121, "∞" if stuck else "%d secs" % ceili((1.0 - done) * 40.0))
	# Blue can be had, dark is there already, and red is what nobody has.
	var r := Rect2(at + Vector2(306, 110), Vector2(156, 14))
	on.draw_rect(r.grow(1), Color(0.1, 0.1, 0.1))
	var w := r.size.x / CELLS
	for i in CELLS:
		var there := float((i * 37) % CELLS) / CELLS < done
		tube(on, Rect2(r.position + Vector2(i * w, 0), Vector2(w + 0.3, r.size.y)), (Color(1, 0.1, 0.05) if (t / 12) % 2 == 0 else Color(0.5, 0, 0)) if absi(i - LAST) < 1 else Color(0.32, 0.32, 0.34) if there else DEEP)
	on.draw_rect(Rect2(r.position, Vector2(r.size.x * done * 0.98, 2.5)), Color(0.1, 0.95, 0.2))
	if stuck:
		say.call(306, 143, "99.8%", Color(0.75, 0.1, 0.1), 14)
		say.call(354, 143, "1 part is missing", Color(0.75, 0.1, 0.1), 12)
	# The status line
	on.draw_line(at + Vector2(6, 172), at + Vector2(SIZE.x - 6, 172), LINE, 1.0)
	say.call(12, 186, "Connection lost" if stuck else "Connection established on: DonkeyServer")
	say.call(262, 186, "Users:6.2 M | Files:769.9 M")
	say.call(430, 186, "Up: 0.2 | Down: %s" % ("0.0" if stuck else "506.1"))
	say.call(552, 186, "eD2K:%s" % ("Disconnected" if stuck else "Connected"))
	fly(on, him, r, t)

# In eMule's queue, with sudo: the number is really how long it still lasts.
static func queue(on: Control, to: Vector2, left: int, whole: int) -> void:
	const SIZE := Vector2(214, 74)
	var at := (to - Vector2(SIZE.x / 2, SIZE.y)).round()
	DrKonqi.box(on, Rect2(at + Vector2(2, 3), SIZE), Color(0, 0, 0, 0.35), Color.TRANSPARENT, 5)
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.74, 0.76, 0.79), Color(0.2, 0.2, 0.22), 5)
	donkey(on, at + Vector2(14, 11))
	KDialog.say(on, at + Vector2(26, 15), "eMule - On Queue", 1.0, Color(0.08, 0.08, 0.1), 12)
	DrKonqi.box(on, Rect2(at + Vector2(SIZE.x - 32, 1), Vector2(27, 13)), Color(0.8, 0.22, 0.14), Color(0.35, 0.35, 0.4), 2)
	for k in [-1, 1]:
		on.draw_line(at + Vector2(SIZE.x - 22, 7.5 - 3 * k), at + Vector2(SIZE.x - 15, 7.5 + 3 * k), Color.WHITE, 2.0, true)
	on.draw_rect(Rect2(at + Vector2(4, 19), SIZE - Vector2(8, 23)), Color.WHITE)
	KDialog.say(on, at + Vector2(12, 41), "Queue Rank:", 1.0, Color(0.25, 0.25, 0.3), 13)
	KDialog.say(on, at + Vector2(100, 44), str(int(left * 9.82)), 1.0, Color(0.75, 0.1, 0.1), 24)
	var r := Rect2(at + Vector2(12, 54), Vector2(SIZE.x - 24, 10))
	on.draw_rect(r.grow(1), Color(0.1, 0.1, 0.1))
	tube(on, r, Color(0.3, 0.3, 0.32))
	tube(on, Rect2(r.position, Vector2(r.size.x * (1.0 - left / float(whole)), r.size.y)), DEEP)

static func donkey(on: Control, c: Vector2) -> void:
	on.draw_circle(c, 6, Color(0.72, 0.42, 0.2), true, -1, true)
	for x in [-1, 1]:
		on.draw_line(c + Vector2(x * 3.5, -3), c + Vector2(x * 6.5, -10), Color(0.72, 0.42, 0.2), 3.5, true)
		on.draw_circle(c + Vector2(x * 2.2, -1.5), 1.5, Color.WHITE, true, -1, true)
	on.draw_circle(c + Vector2(0, 3.5), 3, Color(0.88, 0.75, 0.68), true, -1, true)

# The parts on their way from him into the bar of the window.
static func fly(on: Control, from: Vector2, bar_: Rect2, t: int) -> void:
	const MANY := 44
	for i in MANY:
		var start := 22.0 + (Fighter.PARTS_GONE - 30.0) * i / MANY
		var k := (t - start) / 20.0
		if k <= 0.0 or k >= 1.0:
			continue
		var a := from + Vector2(sin(i * 12.9) * 42.0, (float(i) / MANY - 0.5) * 165.0)
		var b := bar_.position + Vector2(bar_.size.x * (float((i * 37) % MANY) + 0.5) / MANY, bar_.size.y / 2)
		var c := a.lerp(b, k * k) + Vector2(sin(i * 7.7) * 70.0, -46.0) * sin(k * PI)
		var z := lerpf(19.0, 7.0, k)
		on.draw_rect(Rect2(c - Vector2(z, z) * 0.75, Vector2(z, z) * 1.5), Color(0.3, 0.5, 1, 0.2))
		tube(on, Rect2(c - Vector2(z, z) / 2, Vector2(z, z)), Color(0.12, 0.2, 1))
		on.draw_rect(Rect2(c - Vector2(z, z) / 2, Vector2(z, z)), Color(0.7, 0.85, 1), false, 1.5)
