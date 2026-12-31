class_name Skills
# The moves that make each class different: the "skill" that replaces heavy, and Pidgin's shots.
# begin() is called when such a move comes out, step() every frame for what it left behind.

const PROJECTILES := ["program", "message", "lob", "ping", "homing", "runner", "prim", "glyph", "package", "fish", "file", "folder"]
const BALLS := 2
const SENT := ["program", "lob", "ping", "homing", "message", "glyph", "package", "file", "folder"]   # what Konqi's tail sends back
const MOST_BUILT := 132
const PACKAGE_GROWS := 3        # damage added by every parry
# What Larry is compiling: name, frames it takes, height in metres, damage
const PACKAGES := [["app-editors/nano", 0, 0.42, 4], ["dev-vcs/git", 16, 0.6, 6], ["dev-lang/python", 36, 0.8, 9], ["sys-devel/gcc", 62, 1.05, 13],
	["www-client/firefox", 94, 1.35, 17], ["dev-qt/qtwebengine", MOST_BUILT, 1.7, 22]]
const STROKES := 2
const PAINTS := [Color(1, 0.22, 0.2), Color(0.25, 0.5, 1), Color(1, 0.85, 0.12)]   # burns, slows, sticks
const MIXES := {1: Color(0.6, 0.25, 0.85), 2: Color(1, 0.5, 0.1), 3: Color(0.25, 0.78, 0.3)}   # by the sum of both
const DRY := 75                # a stroke to stand on no longer hurts when it has this long left
const FLAT := 0.35              # strokes less steep than this can be stood on
# What she places, one after the other, and how it flies: mesh, speed, up, gravity, what a bounce leaves of it, hit
const SHAPES := [
	{"mesh": 1, "speed": 11.0, "up": 4.0, "falls": 20.0, "bounce": 0.92, "hit": {"damage": 9, "stun": 28, "push": Vector2(5, 6)}},
	{"mesh": 0, "speed": 8.0, "up": 4.5, "falls": 20.0, "bounce": 0.3, "hit": {"damage": 14, "stun": 34, "push": Vector2(8, 6)}},
	{"mesh": 2, "speed": 17.0, "up": 0.0, "falls": 0.0, "bounce": 1.0, "hit": {"damage": 8, "stun": 26, "push": Vector2(5, 3)}},
]
const AGAINST := {"damage": 5, "stun": 30, "push": Vector2(5, 7)}   # a rigid body against a shape

static func mine(d: Duel, f: Fighter, kind: String) -> Array:
	return d.things.filter(func(t): return t.owner == f and t.kind == kind and t.life > 15)

static func begin(d: Duel, f: Fighter, m: Dictionary) -> void:
	match m.act:
		"open": Files.open(d, f)
		"ping": Buddies.ping(d, f)
		"smiley": Buddies.smiley(d, f, m)
		"compile":
			d.add_thing("package", Fx.package(), {"owner": f, "pos": f.pos + Vector2(0, 2), "vel": Vector2.ZERO, "life": 400, "held": true, "tall": PACKAGES[0][2], "n": -1, "returns": 0, "rest": 0, "time": 0.0})
		"stroke":
			var old := mine(d, f, "stroke")
			if old.size() >= (STROKES * 2 if f.echo_left > 0 else STROKES) and f.multi == 0:
				old[0].life = 15
			var from := f.pos + Vector2(0, 0.95)
			var color := Color.from_hsv(d.rng.randf(), 0.7, 1.0)
			for n in Ultimates.MULTI if f.multi > 0 else 1:
				var aim := Exact.turned(f.aim, TAU * n / Ultimates.MULTI) if n > 0 else f.aim
				var points := []
				var board: bool = n == 0 and absf(aim.y) < FLAT and f.id == "kiki" and (f.grounded or not f.drawn)
				var under := board and not f.grounded   # painted right below her feet, once before she stands on real ground
				if under:
					f.drawn = true
					aim = Vector2(signf(aim.x), 0)
				for i in 11:
					points.append((f.pos - Vector2(0, 0.25) + aim * (i * 0.25 - 0.55)) if under else from + aim * (0.4 + i * 0.22) + aim.orthogonal() * Exact.sine(i * 0.31) * (0.03 if board else 0.22))
				var node := MeshInstance3D.new()
				var t := {"owner": f, "move": m, "pos": points[5], "points": points, "color": color, "life": 170 if board else 110, "done": false}
				if board:
					var s := Arena.Floor.new()
					s.kind = "thin"
					s.x0 = minf(points[0].x, points[-1].x)
					s.x1 = maxf(points[0].x, points[-1].x)
					s.top = (points[0].y + points[-1].y) / 2.0 + 0.18
					t.board = s
				d.add_thing("stroke", node, t)
				node.position = Vector3.ZERO   # its points are places on the map
				Fx.stroke(node, points, 0.55, color)
			if not f.grounded:
				f.vel.y = maxf(f.vel.y, 2.5)
		"ball":
			var old := mine(d, f, "prim").filter(func(t): return t.vel == Vector2.ZERO)
			if old.size() >= BALLS:
				old[0].life = 15
			d.add_thing("prim", Fx.shape(SHAPES[f.hue % 3].mesh, f.info.color), {"owner": f, "sort": f.hue % 3, "pos": f.pos + Vector2(f.facing * 1.05, 0.95),
				"vel": Vector2.ZERO, "life": 480, "age": 0})
			f.hue = (f.hue + 1) % SHAPES.size()
			d.sound.emit("bell")
		"clone":
			var old := mine(d, f, "clone")
			if old.is_empty():
				var rig := Rig.new()
				d.add_thing("clone", rig, {"owner": f, "move": m, "pos": f.pos, "life": 480, "done": false})
				rig.setup(f.id)
				rig.rotation.y = f.facing * deg_to_rad(66)
				d.sound.emit("bell")
				return
			# Swap places. The clone, now where he was, strikes and is gone.
			var c: Dictionary = old[0]
			var to: Vector2 = c.pos
			c.pos = f.pos
			c.done = true
			c.life = 15
			f.pos = to
			f.vel = Vector2.ZERO
			f.grounded = f.supported()
			f.air_jump = true
			for at in [to, c.pos]:
				Fx.smoke(d, Vector3(at.x, at.y + 0.8, 0.5))
			d.sound.emit("blink")
			var foe := d.foe_of(f)
			if Rect2(c.pos - Vector2(1.3, 0), Vector2(2.6, 1.7)).intersects(foe.hurtbox()):
				d.strike(foe, m, 1 if foe.pos.x >= c.pos.x else -1)

# Konqi's tail: whatever flies at him while he spins goes back to where it came from.
static func send_back(d: Duel, f: Fighter) -> void:
	if f.state != "attack" or not f.move.has("returns") or f.frame < 6 or f.frame > f.move.startup + f.move.active:
		return
	var foe := d.foe_of(f)
	var to := foe.pos + Vector2(0, 0.9)
	var some := false
	for t in d.things:
		if t.owner == f or t.kind not in SENT or t.life <= 0 or t.get("held", false) or t.get("lying", false) or t.get("delay", 0) > 0 or t.get("lock", 0) > 0 or not Rect2(f.pos - Vector2(1.5, 0.2), Vector2(3.0, 2.3)).has_point(t.pos):
			continue
		some = true
		match t.kind:
			"glyph":
				Ultimates.return_glyph(d, t, f)
				continue
			"package":
				return_package(d, t, f)
				continue
			"program", "lob":
				var time := 0.5
				t.vel = Vector2(clampf(to.x - t.pos.x, -12.0, 12.0) / time, (11.0 if t.kind == "lob" else 10.0) * time + (to.y - t.pos.y) / time)
				t.life = 140
				t.back = false
				t.sent = true
			_:
				t.vel = (to - t.pos).normalized() * maxf(t.vel.length() * 1.15, 7.0)
				t.life = 150 if t.kind != "ping" else 48
		t.owner = f
	if some:
		d.burst(Vector3(f.pos.x + f.facing * 0.8, f.pos.y + 0.9, 0.4), f.info.color, 12, 1.2)
		if f.sent_at != f.swings:
			f.sent_at = f.swings
			Fx.pop(d, Vector3(f.pos.x, f.pos.y + 2.0, 0.6), "kdeconnect-cli --share", f.info.color)

static func touches(at: Vector2, r: float, f: Fighter) -> bool:
	return Rect2(at - Vector2(r, r), Vector2(r, r) * 2).intersects(f.hurtbox())

static func step(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var fighting := d.phase == "fight"
	match t.kind:
		"ping", "homing":
			if t.kind == "homing":
				var want: float = angle_difference(Exact.angle(t.vel), Exact.angle(foe.pos + Vector2(0, 0.9) - t.pos))
				t.vel = Exact.turned(t.vel, clampf(want, -0.05, 0.05))
				var swat := foe.hitbox()
				if swat.has_area() and not foe.move.has("returns") and swat.intersects(Rect2(t.pos - Vector2(0.25, 0.25), Vector2(0.5, 0.5))):   # can be hit away
					t.life = 0
					d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.owner.info.color, 8, 0.7)
					return
			t.pos += t.vel * Fighter.DT
			t.node.position = Vector3(t.pos.x, t.pos.y, 0.1)
			t.node.scale = Vector3.ONE * (0.75 * t.get("big", 1.0) if t.kind == "ping" else 0.85) * clampf(t.life / 6.0, 0.05, 1)
			if fighting and touches(t.pos, 0.2, foe) and d.strike(foe, t.move, 1 if t.vel.x >= 0 else -1) != "miss":
				t.life = 0
			elif d.arena.landed(t.pos, 0.05, t.vel.y < 0):
				t.life = 0
		"stroke":
			t.node.material_override.albedo_color.a = clampf(t.life / 15.0, 0, 1) * (0.55 if t.done or t.has("board") and t.life < DRY else 1.0)
			if t.life < 15:
				if t.has("board"):
					t.board.on = false
				return
			if t.has("board") and t.life < DRY:   # dry: only something to stand on
				return
			for o in d.things:   # paint over whatever the foe throws
				if o.owner != t.owner and o.kind in PROJECTILES and not o.get("held", false) and o.life > 0 and t.points.any(func(p): return p.distance_to(o.pos) < 0.45):
					o.life = 0
					d.burst(Vector3(o.pos.x, o.pos.y, 0.4), t.color, 8, 0.8)
			var body := foe.hurtbox().grow(0.1)
			if fighting and not t.done and t.points.any(func(p): return body.has_point(p)):
				t.done = d.strike(foe, t.move, 1 if foe.pos.x >= t.owner.pos.x else -1) != "miss"
		"package":
			step_package(d, t, foe)
		"prim":
			t.age += 1
			var sort: Dictionary = SHAPES[t.sort]
			var waiting: bool = t.vel == Vector2.ZERO
			for f in d.fighters:   # whoever hits it sends it at the other one
				var h: Rect2 = f.hitbox()
				if (waiting or f != t.owner) and f.move.get("act", "") != "ball" and h.has_area() and h.intersects(Rect2(t.pos - Vector2(0.35, 0.35), Vector2(0.7, 0.7))):
					var push: Vector2 = f.move.push
					t.vel = Vector2(f.facing * sort.speed, sort.up) if absf(push.y) < 8.0 else Vector2(f.facing * 8.0, 11.0 * signf(push.y))
					t.owner = f
					t.life = 110
					d.sound.emit("hit")
					d.burst(Vector3(t.pos.x, t.pos.y, 0.4), Color.WHITE, 8, 0.8)
					foe = d.foe_of(f)
					break
			if waiting and fighting and foe.rigid > 0 and foe.state == "hit" and touches(t.pos, 0.35, foe):   # physics
				if d.strike(foe, AGAINST, 1 if foe.pos.x >= t.pos.x else -1) != "miss":
					t.life = 0
			if t.vel != Vector2.ZERO:
				t.vel.y = maxf(t.vel.y - sort.falls * Fighter.DT, -16.0)
			t.pos += t.vel * Fighter.DT
			if t.vel != Vector2.ZERO:
				if t.sort == 2:   # the point goes first
					t.node.rotation = Vector3(0, 0, Vector2(t.vel.x, t.vel.y).angle() - PI / 2)
				else:
					t.node.rotation += Vector3(0.1, 0.15, 0.2)
				var ground := d.arena.landed(t.pos, 0.28, t.vel.y <= 0.0)
				if ground and t.vel.y < 0:
					t.pos.y = ground.top + 0.28
					t.vel.y = absf(t.vel.y) * sort.bounce
					if t.sort == 1:   # too heavy to go on for long
						t.vel.x *= 0.6
						t.life = mini(t.life, 25)
				if fighting and touches(t.pos, 0.3, foe) and d.strike(foe, sort.hit, 1 if t.vel.x >= 0 else -1) != "miss":
					t.life = 0
			t.node.position = Vector3(t.pos.x, t.pos.y + (sin(t.age * 0.08) * 0.06 if t.vel == Vector2.ZERO else 0.0), 0)
			t.node.material_override.albedo_color.a = clampf(t.life / 15.0, 0, 1)
		"clone":
			t.node.position = Vector3(t.pos.x, t.pos.y, -0.05)
			t.node.overlay.albedo_color = Color(0.75, 0.68, 0.5)
			t.node.flash = 0.75
			t.node.pose("smash" if t.done else "idle", 0.5, d.clock, 0.0)
			if t.life < 8:
				t.node.scale = Vector3.ONE * maxf(t.life / 8.0, 0.05)

static func step_package(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var f: Fighter = t.owner
	if t.held:
		if f.state != "attack" or not f.move.has("compile"):   # he was hit
			d.say(f, "* ERROR: %s failed" % PACKAGES[maxi(t.n, 0)][0].get_slice("/", 1))
			d.sound.emit("error")
			d.burst(Vector3(t.pos.x, t.pos.y, 0.3), Color(1, 0.3, 0.25), 14, 1.2)
			Rubble.make(d, t.pos, t.tall, 0.0, Vector2.ZERO, t.node.get_child(0).material_override.albedo_color)
			t.life = 0
			return
		var n := 0
		while n + 1 < PACKAGES.size() and f.built >= PACKAGES[n + 1][1]:
			n += 1
		if n != t.n:
			t.n = n
			Fx.name_package(t.node, PACKAGES[n][0])
			if n > 0:
				d.sound.emit("blink")
		t.life = 400
		t.tall = move_toward(t.tall, PACKAGES[n][2], 0.06)
		t.pos = f.pos + Vector2(f.facing * 0.45, 1.75 + t.tall / 2)
		if f.frame > f.move.startup:   # let go: thrown so that it comes down on the foe
			t.held = false
			t.tall = PACKAGES[n][2]
			t.life = 150
			throw_package(t, foe, f.facing * clampf(absf(foe.pos.x - t.pos.x), 1.5, 8.0), 0.42 + t.tall * 0.22)
			t.move = {"damage": PACKAGES[n][3], "stun": 18 + n * 4, "push": Vector2(3 + n, 2 + n * 1.2)}
			d.sound.emit("throw")
	else:
		t.time -= Fighter.DT
		t.rest = maxi(t.rest - 1, 0)
		if t.returns > 0 and t.time > 0.12:   # a returned one follows the foe a little
			t.vel.x = move_toward(t.vel.x, (foe.pos.x - t.pos.x) / t.time, 0.5)
		t.vel.y -= 20.0 * Fighter.DT
		t.pos += t.vel * Fighter.DT
		var half := Vector2(t.tall * 0.75, t.tall * 0.5)
		if d.phase == "fight" and t.rest == 0 and Rect2(t.pos - half * 0.9, half * 1.8).intersects(foe.hurtbox()):
			match d.strike(foe, t.move, 1 if t.vel.x >= 0 else -1):
				"miss": pass
				"parry":
					return_package(d, t, foe)
					return
				_: t.life = 0
		if t.life > 0 and d.arena.landed(t.pos, half.y, t.vel.y <= 0.0):
			t.life = 0
			if t.n >= 3:
				d.shake = maxf(d.shake, 0.08 * t.n)
			d.sound.emit("cube")
		if t.life <= 0:
			Rubble.make(d, t.pos, t.tall, t.node.rotation.z, t.vel, t.node.get_child(0).material_override.albedo_color)
	Fx.pose_package(t.node, t.tall, t.held, f.built / float(MOST_BUILT))
	t.node.position = Vector3(t.pos.x, t.pos.y, 0.05)
	t.node.rotation.z = 0.0 if t.held else -signf(t.vel.x) * (150 - t.life) * 0.05
	if t.returns >= Ultimates.GLYPH_BURNS and t.life > 0:
		Fx.trail(t.node, t.vel, 8 + mini(t.returns, 8))

# So that it comes down on somebody after that many seconds.
static func throw_package(t: Dictionary, foe: Fighter, far: float, time: float) -> void:
	t.time = time
	t.vel = Vector2(far / time, 10.0 * time - (t.pos.y - foe.pos.y - 0.8) / time)

# Parried: it goes back, faster and harder, as the next revision. Every one needs its own press.
static func return_package(d: Duel, t: Dictionary, who: Fighter) -> void:
	who.parry_left = 0
	who.parry_chain = false
	t.owner = who
	t.returns += 1
	t.life = 150
	t.rest = 10
	t.move = t.move.duplicate()
	t.move.damage += PACKAGE_GROWS
	var foe := d.foe_of(who)
	t.pos.y = maxf(t.pos.y, who.pos.y + 0.9)
	throw_package(t, foe, clampf(foe.pos.x - t.pos.x, -14.0, 14.0), maxf((0.5 + t.tall * 0.22) * Exact.power(0.92, t.returns), 0.4))
	Fx.name_package(t.node, "%s-r%d" % [PACKAGES[t.n][0], t.returns])
	t.node.get_child(0).material_override.albedo_color = who.info.color.lerp(Color(0.6, 0.6, 0.6), 0.35)
	if t.returns > 1:
		d.say(who, "RALLY %d" % t.returns)

# Frames until it reaches a fighter, for the CPU.
static func package_time(t: Dictionary, f: Fighter) -> int:
	var way: float = f.pos.x - t.pos.x
	if way * t.vel.x < 0.0 and absf(way) > t.tall * 0.7 + Fighter.HALF_WIDTH:
		return Fighter.NO_GLYPH
	var side := maxf(absf(way) - Fighter.HALF_WIDTH - t.tall * 0.675, 0.0) / maxf(absf(t.vel.x), 1.0)
	var high: float = t.pos.y - t.tall * 0.45 - f.pos.y - 1.6   # its bottom above the head
	var down: float = (t.vel.y + sqrt(maxf(t.vel.y * t.vel.y + 40.0 * high, 0.0))) / 20.0 if high > 0.0 else 0.0
	return maxi(int(maxf(side, down) * 60.0), t.rest)

# Where a fighter's waiting ball or clone is, for the CPU.
static func marker(d: Duel, f: Fighter) -> Vector2:
	for t in d.things:
		if t.owner == f and t.kind == "program" and t.get("lying", false) and signf(t.pos.x - d.foe_of(f).pos.x) == signf(d.foe_of(f).pos.x - f.pos.x):
			return t.pos   # behind the foe
		if t.owner == f and (t.kind == "clone" or t.kind == "prim" and t.vel == Vector2.ZERO) and t.life > 15:
			return t.pos
	return Vector2.INF

# What the CPU does with its class. Empty: nothing special right now.
static func plan(me: Fighter, foe: Fighter, gap: float, toward: float, r: float) -> Dictionary:
	var level_with := absf(foe.pos.y - me.pos.y) < 1.0
	match Made.whose(me, "skill"):
		"konqi":
			if gap < 1.5 and r < 0.3:
				return {"heavy": true, "y": 0.0}
		"gnu":
			if me.tools > 0 and me.lent_left == 0 and me.marker != Vector2.INF and level_with and r < 0.5:
				return {"normal": true}
			if gap < 2.2 and foe.state == "attack" and r < 0.5:
				return {"heavy": true, "y": 0.0}
		"pidgin":   # keep away and shoot
			var out := -toward if me.pos.x * -toward < 4.0 else toward
			if gap < 1.5 and me.grounded and r > 0.6:   # a nudge, or the wings
				return {"heavy": true, "y": 0.0} if r > 0.8 else {"light": true}
			if gap < 2.0:
				return {"heavy": true, "x": out, "y": 1.0} if r < 0.45 else ({"light": true} if r < 0.75 else {})
			if me.cooldown == 0 and r < 0.25:   # which smiley
				return {"normal": true, "y": 1.0} if gap > 2.5 and r < 0.1 else {"normal": true, "y": -1.0} if gap < 4.0 and r < 0.17 else {"normal": true}
			if gap < 5.5:
				return {"light": true} if r < 0.6 and level_with else {"x": out if gap < 3.5 else 0.0}
		"tux":
			if gap > 1.2 and gap < 2.8 and r < 0.4 and foe.state != "attack":
				return {"heavy": true, "y": 0.0}
		"xue":
			if gap < 3.0 and r < 0.3 and me.arena.top_at(me.pos.x + toward * 3.2, me.pos.y) != Arena.NONE:
				return {"heavy": true, "x": toward, "y": 0.0}
		"emule":
			if gap < 1.7 and r < 0.3:
				return {"heavy": true, "y": 0.0}
			if gap > 2.2 and gap < 6.0 and level_with and r < 0.35:
				return {"heavy": true, "y": 0.0}
		"puffy":
			if gap > 2.4 and foe.grounded and me.grounded and r < 0.3:
				return {"heavy": true, "y": 0.0}
		"kiki":
			if gap > 0.9 and gap < 3.0 and r < 0.4:
				return {"heavy": true, "x": toward, "y": 0.0}
		"suzanne":
			if me.marker != Vector2.INF and (me.marker.x - me.pos.x) * me.facing > 0.0 and me.marker.distance_to(me.pos) < 1.7:
				return {"light": true} if r < 0.7 else {}
			if me.cubed != Vector2.INF and foe.pos.distance_to(me.cubed - Vector2(0, 0.7)) < 1.7 and foe.state != "hit" and r < 0.5:
				return {"normal": true}
			if me.marker == Vector2.INF and gap > 1.7 and gap < 6.0 and r < 0.45:
				return {"heavy": true, "y": 0.0}
		"yumi":
			if gap < 1.9 and r < 0.3:
				return {"heavy": true, "x": 0.0, "y": 0.0}
			if gap > 2.0 and gap < 5.0 and level_with and me.grounded and r < 0.35:
				return {"heavy": true, "x": toward, "y": 0.0}
		"geeko":
			if gap < 1.7 and r < 0.3 or gap > 2.0 and gap < 4.8 and level_with and me.grounded and r < 0.4:
				return {"heavy": true, "y": 0.0}
		"ferris":   # an unwrap has to hit
			if gap < 1.5 and level_with and foe.invuln == 0 and (foe.state in ["hit", "dizzy"] or r < 0.15):
				return {"heavy": true, "y": 0.0}
			if gap < 1.5:
				return {"light": true} if r < 0.6 else {"x": -toward}
		"larry":
			if gap > 1.6 and gap < 5.0 and r < 0.35 and foe.state != "attack":
				return {"heavy": true, "y": 0.0}
		"wilber":
			if me.marker == Vector2.INF:
				return {"heavy": true, "y": 0.0} if gap > 1.0 and r < 0.35 else {}
			if gap < 1.3 and me.marker.distance_to(me.pos) > 1.2 and r < 0.35:
				return {"heavy": true, "x": -toward, "y": 0.0}
			if me.alpha > 0 and gap > 1.0:
				return {"x": toward}
	return {}
