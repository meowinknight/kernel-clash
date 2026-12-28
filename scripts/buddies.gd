class_name Buddies
# Pidgin's own things: smileys, a group chat with four old messengers, and the buddy list at the end.

const PINGS := [["hi", 3, Vector2(2.5, 0)], ["you there?", 3, Vector2(2.5, 0)], ["HELLO???", 6, Vector2(6, 3)]]
const PING_WAIT := 70          # frames after which it starts with "hi" again
const CRY_TIME := 190
const ANGRY_TIME := 540
const GROUP_TIME := 480
const PETAL := {"damage": 2, "stun": 12, "push": Vector2(1.5, 0), "no_meter": true, "small": true}
const DIVE := {"damage": 4, "stun": 18, "push": Vector2(3, 3), "no_meter": true}
const RUN := {"damage": 3, "stun": 16, "push": Vector2(3, 2), "no_meter": true}
const DROP := {"damage": 6, "stun": 24, "push": Vector2(3, 5), "no_meter": true}
const NAMES := ["flower", "butterfly", "runner", "#irc"]

static func ping(d: Duel, f: Fighter) -> void:
	var n := f.said if f.said_left > 0 else 0
	f.said = (n + 1) % PINGS.size()
	f.said_left = PING_WAIT
	var p: Array = PINGS[n]
	d.add_thing("ping", Fx.bubble(p[0], f.info.color), {"owner": f, "pos": f.pos + Vector2(f.facing * 0.4, 0.95), "vel": Vector2(f.facing * 13.0, 0), "life": 32, "big": 1.0 + n * 0.18,
		"move": {"damage": p[1], "stun": 12 + n * 5, "push": p[2]}})
	d.sound.emit("throw")

# The stick chose which one: 0 happy, 1 sad, -1 angry.
static func smiley(d: Duel, f: Fighter, m: Dictionary) -> void:
	var foe := d.foe_of(f)
	d.sound.emit("throw")
	match f.chosen:
		0:
			for i in 3:
				d.add_thing("homing", Fx.smiley(0), {"owner": f, "move": m, "pos": f.pos + Vector2(f.facing * 0.4, 1.1),
					"vel": Exact.turned(Vector2(f.facing * 6.0, 0), (i - 1) * 1.0), "life": 150 + i * 10})
		1: d.add_thing("cry", Fx.smiley(1), {"owner": f, "pos": f.pos + Vector2(f.facing * 0.5, 1.8), "life": CRY_TIME, "age": 0})
		_:
			for t in d.things:   # one at a time
				if t.kind == "angry" and t.owner == f:
					t.life = 0
			var fly := Vector2(f.facing * (4.0 if absf(foe.pos.x - f.pos.x) > 2.0 else 2.0), 4.0)
			d.add_thing("angry", Fx.smiley(2), {"owner": f, "pos": f.pos + Vector2(f.facing * 0.5, 1.0), "vel": fly, "life": ANGRY_TIME, "age": 0})

static func group(d: Duel, f: Fighter) -> void:
	for n in 4:
		d.add_thing("buddy", Fx.messenger(n), {"owner": f, "n": n, "pos": f.pos + Vector2((n - 1.5) * 1.0, 2.6 if n != 2 else 0.0), "vel": Vector2.ZERO, "life": GROUP_TIME, "age": -20 - n * 14, "dir": f.facing, "rest": 0, "ground": f.pos.y})
	Fx.pop(d, Vector3(f.pos.x, f.pos.y + 2.4, 0.6), "/join #fight", f.info.color)

static func step(d: Duel, t: Dictionary, foe: Fighter) -> void:
	if d.phase != "fight":
		t.life = 0
		return
	t.age += 1
	match t.kind:
		"cry": step_cry(d, t, foe)
		"angry": step_angry(d, t, foe)
		"buddy": step_buddy(d, t, foe)

# Floats over the foe and cries. Whoever stands in it is slow, and it hurts a little, but never kills.
static func step_cry(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var want := Vector2(foe.pos.x, over(d, foe) + 2.7)
	t.pos = t.pos.lerp(want, 0.05 if t.age > 12 else 0.02)
	t.node.position = Vector3(t.pos.x, t.pos.y + sin(t.age * 0.12) * 0.06, 0.1)
	t.node.rotation.z = sin(t.age * 0.5) * 0.12
	t.node.scale = Vector3.ONE * 1.35 * clampf(minf(t.age / 8.0, t.life / 10.0), 0.05, 1.0)
	if t.age < 25:
		return
	if t.age % 3 == 0:
		Fx.tear(d, Vector3(t.pos.x + randf_range(-0.5, 0.5), t.pos.y - 0.3, randf_range(-0.2, 0.4)), 2.6)
	if absf(foe.pos.x - t.pos.x) < 0.85 and foe.pos.y < t.pos.y and foe.state != "ko" and foe.invuln == 0 and foe.depth == 0.0:
		foe.slowed = 6
		if t.age % 24 == 0 and foe.hp > 1:
			foe.hp -= 1
			foe.rig.flash = 0.35
	if foe.hitbox().has_area() and struck(t.pos, 0.5, foe):   # cheered up
		t.life = 0
		d.burst(Vector3(t.pos.x, t.pos.y, 0.3), Color(0.5, 0.8, 1), 14, 1.1)

# The floor below the foe: who jumps gets closer to what hangs in the air.
static func over(d: Duel, foe: Fighter) -> float:
	return minf(d.arena.nearest(foe.pos, 0.0).y, foe.pos.y)

static func struck(at: Vector2, r: float, foe: Fighter) -> bool:
	return foe.hitbox().intersects(Rect2(at - Vector2(r, r), Vector2(r, r) * 2))

# Sits there and gets angrier: the longer, the redder, the bigger, the harder.
static func step_angry(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var mad := clampf(1.0 - t.life / float(ANGRY_TIME - 60), 0.0, 1.0)
	var r := 0.3 + mad * 0.2
	if t.has("on"):
		t.pos = Vector2(t.on.mid() + t.off, t.on.top + r)
	else:
		t.vel.y -= 20.0 * Fighter.DT
		t.pos += t.vel * Fighter.DT
		var ground: Arena.Floor = d.arena.landed(t.pos, r, t.vel.y <= 0.0)
		if ground:
			t.on = ground
			t.off = t.pos.x - ground.mid()
		elif t.pos.y < -7.0:
			t.life = 0
	var shake := sin(t.age * 1.9) * 0.03 * (0.4 + mad * 1.6)
	t.node.position = Vector3(t.pos.x + shake, t.pos.y, 0.1)
	t.node.scale = Vector3.ONE * r / 0.3
	Fx.anger(t.node, mad)
	if t.life <= 1 or t.has("on") and t.age > 25 and Skills.touches(t.pos, r + 0.05, foe):
		var m := {"damage": 8 + int(mad * 10.0), "stun": 32, "push": Vector2(6, 10)}
		if Skills.touches(t.pos, r + 0.5, foe) and d.strike(foe, m, 1 if foe.pos.x >= t.pos.x else -1) == "miss":
			t.life = maxi(t.life, 2)
			return
		t.life = 0
		Fx.explosion(d, Vector3(t.pos.x, t.pos.y + 0.2, 0.4), 1.2 + mad)
		d.sound.emit("explosion")

# Four old messengers in one room. Each has its own way to be annoying, and leaves after one hit.
static func step_buddy(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var k := t.age as int
	var aim := foe.pos + Vector2(0, 0.9)
	t.rest = maxi(t.rest - 1, 0)
	var r := 0.45
	var hits := {}
	match t.n:
		0:   # throws petals from the side
			var side := 1.0 if t.pos.x >= foe.pos.x else -1.0
			t.pos = t.pos.lerp(Vector2(foe.pos.x + side * 3.0, over(d, foe) + 2.1 + Exact.sine(k * 0.05) * 0.3), 0.05)
			t.node.rotation.z = sin(k * 0.09) * 0.25 if k % 80 < 60 else sin(k * 0.9) * 0.3   # shakes before it throws
			if k > 30 and k % 80 == 0:
				d.add_thing("ping", Fx.petal(), {"owner": t.owner, "move": PETAL, "pos": t.pos, "vel": (aim - t.pos).normalized() * 9.0, "life": 48})
				d.sound.emit("throw")
		1:   # flutters above, and dives through the foe
			var beat := k % 140
			if k < 40 or beat < 90:
				t.pos = t.pos.lerp(Vector2(foe.pos.x + Exact.sine(k * 0.045) * 2.2, over(d, foe) + 2.8), 0.07)
				t.vel = (aim - t.pos).normalized() * 10.0
			elif beat < 104:   # draws back
				t.pos -= t.vel * 0.12 * Fighter.DT
			elif beat < 128:
				t.pos += t.vel * Fighter.DT
				hits = DIVE
		2:   # runs to and fro on the floor
			var under := d.arena.floor_under(t.pos.x, t.pos.y + 0.2)
			if under == null or absf(foe.pos.y - t.pos.y) > 1.6 and foe.grounded and t.rest == 0:
				var spot := d.arena.nearest(foe.pos - Vector2(t.dir * 2.5, 0))
				t.pos = spot
				t.rest = 40
				Fx.smoke(d, Vector3(spot.x, spot.y + 0.6, 0.3))
			else:
				t.pos.y = under.top
				if (t.pos.x - foe.pos.x) * t.dir > 2.6 or not under.over(t.pos.x + t.dir * 0.4):
					t.dir = 1 if foe.pos.x > t.pos.x else -1
				if k > 0 and under.over(t.pos.x + t.dir * 0.2):
					t.pos.x += t.dir * 5.0 * Fighter.DT
			hits = RUN
		3:   # hangs over the foe, and drops
			var beat := k % 160
			if k < 40 or beat < 100:
				var ground := d.arena.nearest(foe.pos, 0.0).y
				t.ground = ground
				t.pos = t.pos.lerp(Vector2(foe.pos.x, ground + 3.0), 0.06)
				t.vel = Vector2.ZERO
			elif beat < 122:   # shakes, and stays there
				t.node.rotation.z = Exact.sine(beat * 1.3) * 0.15
			elif beat < 150:
				t.node.rotation.z = 0.0
				if t.pos.y > t.ground + 0.5:
					t.vel.y -= 50.0 * Fighter.DT
					t.pos.y = maxf(t.pos.y + t.vel.y * Fighter.DT, t.ground + 0.5)
					hits = DROP
					if t.pos.y <= t.ground + 0.5:
						d.shake = maxf(d.shake, 0.14)
						d.sound.emit("cube")
	var mid: Vector2 = t.pos + (Vector2(0, 0.6) if t.n == 2 else Vector2.ZERO)
	t.node.position = Vector3(t.pos.x, t.pos.y, 0.1)
	t.node.scale = Vector3.ONE * clampf(minf((k + 60) / 20.0, t.life / 12.0), 0.05, 1.0)
	Fx.pose_messenger(t.node, t.n, k, t.dir)
	if t.rest == 0 and foe.hitbox().has_area() and struck(mid, r, foe):   # thrown out
		t.life = 0
		d.burst(Vector3(mid.x, mid.y, 0.4), Color.WHITE, 16, 1.3)
		Fx.pop(d, Vector3(mid.x, mid.y + 0.5, 0.6), "%s left the room" % NAMES[t.n], Color(1, 0.35, 0.3))
		d.sound.emit("hit")
	elif t.rest == 0 and not hits.is_empty() and k > 0 and Skills.touches(mid, r, foe):
		if d.strike(foe, hits, (1 if t.vel.x >= 0 else -1) if t.n == 1 else t.dir if t.n == 2 else 1 if foe.pos.x >= t.pos.x else -1) != "miss":
			t.rest = 50

# ---- the end: everybody signs off ----

const ROWS := 6
const OUT_FROM := 34      # frames since the knock-out: when the first of the others leaves
const OUT_EVERY := 13
const BACK := 168         # and when they are all there again, if there is another round

static func dot(on: Control, c: Vector2, there: bool) -> void:
	if there:
		on.draw_circle(c, 8, Color(0.25, 0.5, 0.12), true, -1, true)
		on.draw_circle(c, 7, Color(0.45, 0.78, 0.22), true, -1, true)
		on.draw_circle(c - Vector2(0, 2.2), 4.4, Color(0.75, 0.95, 0.55), true, -1, true)
	else:
		on.draw_circle(c, 8, Color(0.6, 0.6, 0.6), true, -1, true)
		on.draw_circle(c, 7, Color(0.78, 0.78, 0.78), true, -1, true)
		for s in [-1, 1]:
			on.draw_line(c + Vector2(-3, -3 * s), c + Vector2(3, 3 * s), Color.WHITE, 2.5, true)

static func list(on: Control, to: Vector2, area: Vector2, t: int, ends: bool, faces: Dictionary, me: String, winner: String) -> void:
	const SIZE := Vector2(268, 372)
	const INK := Color(0.1, 0.1, 0.1)
	var up := smoothstep(0.0, 1.0, clampf((t - 10) / 12.0, 0, 1))
	if up <= 0.0:
		return
	var at := (to - Vector2(SIZE.x / 2, 150)).clamp(Vector2(10, 338), area - SIZE - Vector2(10, 8)).round() + Vector2(0, (1.0 - up) * 60.0)
	DrKonqi.box(on, Rect2(at + Vector2(3, 4), SIZE), Color(0, 0, 0, 0.35 * up), Color.TRANSPARENT, 6)
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.93, 0.93, 0.91), Color(0.15, 0.3, 0.55), 5)
	# The title bar, with the bird
	DrKonqi.box(on, Rect2(at + Vector2(1, 1), Vector2(SIZE.x - 2, 25)), Color(0.27, 0.51, 0.83), Color.TRANSPARENT, 5)
	on.draw_rect(Rect2(at + Vector2(3, 3), Vector2(SIZE.x - 6, 9)), Color(0.45, 0.66, 0.93))
	on.draw_circle(at + Vector2(15, 15), 7, Color(0.45, 0.3, 0.6), true, -1, true)
	on.draw_circle(at + Vector2(17, 11), 5, Color(0.55, 0.4, 0.7), true, -1, true)
	on.draw_circle(at + Vector2(18.5, 10), 1.6, Color.WHITE, true, -1, true)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(21, 10), at + Vector2(27, 12), at + Vector2(21, 14)]), Color(1, 0.7, 0.2))
	KDialog.say(on, at + Vector2(SIZE.x / 2 - 8, 19), "Buddy List", 1.0, Color.WHITE, 14, true)
	var right := at + Vector2(SIZE.x, 13)
	on.draw_line(right + Vector2(-58, 4), right + Vector2(-50, 4), Color.WHITE, 2.0)
	on.draw_rect(Rect2(right + Vector2(-39, -4), Vector2(9, 8)), Color.WHITE, false, 1.6)
	for s in [-1, 1]:
		on.draw_line(right + Vector2(-19, -4 * s), right + Vector2(-11, 4 * s), Color.WHITE, 2.0, true)
	var x := 10.0
	for word in ["Buddies", "Accounts", "Tools", "Help"]:
		KDialog.say(on, at + Vector2(x, 43), word, 1.0, INK, 13)
		on.draw_line(at + Vector2(x, 45), at + Vector2(x + 8, 45), INK, 1.0)
		x += ThemeDB.fallback_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14
	# Everybody who fights here
	on.draw_rect(Rect2(at + Vector2(3, 52), Vector2(SIZE.x - 6, 278)), Color.WHITE)
	on.draw_rect(Rect2(at + Vector2(3, 52), Vector2(SIZE.x - 6, 278)), Color(0.7, 0.7, 0.7), false, 1.0)
	var who := [me, winner] if winner != me else [me]
	for id in Roster.ORDER:
		if who.size() < ROWS and id not in who:
			who.append(id)
	who = [who[0]] + who.slice(2) + [who[1]]   # whoever won stays longest
	var back := not ends and t >= BACK
	var left := 0
	for i in who.size():
		var y := 54.0 + i * 46.0
		var out := 12 if i == 0 else OUT_FROM + i * OUT_EVERY
		var there := t < out or back
		left += int(there)
		if t >= out and t < out + 9 or back and t < BACK + 9:   # just now
			on.draw_rect(Rect2(at + Vector2(4, y), Vector2(SIZE.x - 24, 45)), Color(0.2, 0.6, 1, 0.35))
		dot(on, at + Vector2(20, y + 23), there)
		var called: String = Roster.DATA[who[i]].name.capitalize()
		if there:
			KDialog.say(on, at + Vector2(38, y + 28), called, 1.0, INK, 15)
		else:
			KDialog.say(on, at + Vector2(38, y + 21), called, 1.0, Color(0.5, 0.5, 0.5), 15)
			KDialog.say(on, at + Vector2(38, y + 37), "Offline", 1.0, Color(0.6, 0.6, 0.6), 12)
		if faces.has(who[i]):
			var r := Rect2(at + Vector2(SIZE.x - 66, y + 2), Vector2(41, 41))
			DrKonqi.box(on, r, Color(0.55, 0.62, 0.72) if there else Color(0.72, 0.72, 0.72), Color(0.4, 0.4, 0.4), 4)
			on.draw_texture_rect(faces[who[i]], r.grow(-1), false, Color.WHITE if there else Color(0.55, 0.55, 0.55, 0.45))
	on.draw_rect(Rect2(at + Vector2(SIZE.x - 18, 53), Vector2(14, 276)), Color(0.88, 0.88, 0.86))
	DrKonqi.box(on, Rect2(at + Vector2(SIZE.x - 17, 66), Vector2(12, 150)), Color(0.96, 0.96, 0.95), Color(0.65, 0.65, 0.65), 2)
	# The status
	DrKonqi.box(on, Rect2(at + Vector2(8, 337), Vector2(SIZE.x - 58, 28)), Color(0.97, 0.97, 0.96), Color(0.35, 0.55, 0.8), 3)
	dot(on, at + Vector2(23, 351), back)
	KDialog.say(on, at + Vector2(38, 356), "Available" if back else "Offline" if left == 0 else "Signed off", 1.0, INK, 14)
	on.draw_polyline(PackedVector2Array([at + Vector2(SIZE.x - 70, 348), at + Vector2(SIZE.x - 65, 353), at + Vector2(SIZE.x - 60, 348)]), INK, 2.0, true)
	if faces.has(me):
		var r := Rect2(at + Vector2(SIZE.x - 42, 334), Vector2(34, 34))
		DrKonqi.box(on, r, Color(0.72, 0.72, 0.72), Color(0.4, 0.4, 0.4), 4)
		on.draw_texture_rect(faces[me], r.grow(-1), false, Color.WHITE if back else Color(0.55, 0.55, 0.55, 0.5))
