class_name Skills
# The moves that make each class different: the "skill" that replaces heavy, and Pidgin's shots.
# begin() is called when such a move comes out, step() every frame for what it left behind.

const PROJECTILES := ["program", "message", "lob", "ping", "homing", "runner", "prim", "glyph"]
const BALLS := 2
const STROKES := 2
const BALL_HIT := {"damage": 10, "stun": 28, "push": Vector2(6, 5)}

static func mine(d: Duel, f: Fighter, kind: String) -> Array:
	return d.things.filter(func(t): return t.owner == f and t.kind == kind and t.life > 15)

static func begin(d: Duel, f: Fighter, m: Dictionary) -> void:
	match m.act:
		"ping":
			d.add_thing("ping", Fx.bubble("!", f.info.color), {"owner": f, "move": m, "pos": f.pos + Vector2(f.facing * 0.4, 0.95),
				"vel": Vector2(f.facing * 13.0, 0), "life": 32})
			d.sound.emit("throw")
		"homing":
			for i in 3:
				var text: String = ["hi", "wb", "omg", "sup", "nope", ":)"][d.rng.randi() % 6]
				d.add_thing("homing", Fx.bubble(text, f.info.color), {"owner": f, "move": m, "pos": f.pos + Vector2(f.facing * 0.4, 1.1),
					"vel": Exact.turned(Vector2(f.facing * 6.0, 0), (i - 1) * 1.0), "life": 150 + i * 10})
			d.sound.emit("throw")
		"stroke":
			var old := mine(d, f, "stroke")
			if old.size() >= STROKES:
				old[0].life = 15
			var points := []
			var from := f.pos + Vector2(0, 0.95)
			for i in 11:
				points.append(from + f.aim * (0.4 + i * 0.22) + f.aim.orthogonal() * Exact.sine(i * 0.31) * 0.22)
			var node := MeshInstance3D.new()
			var color := Color.from_hsv(d.rng.randf(), 0.7, 1.0)
			d.add_thing("stroke", node, {"owner": f, "move": m, "pos": points[5], "points": points, "color": color, "life": 110, "done": false})
			node.position = Vector3.ZERO   # its points are places on the map
			Fx.stroke(node, points, 0.55, color)
			if not f.grounded:
				f.vel.y = maxf(f.vel.y, 2.5)
		"ball":
			var old := mine(d, f, "prim").filter(func(t): return t.vel == Vector2.ZERO)
			if old.size() >= BALLS:
				old[0].life = 15
			d.add_thing("prim", Fx.shape(d.rng.randi() % 3, f.info.color), {"owner": f, "pos": f.pos + Vector2(f.facing * 1.05, 0.95),
				"vel": Vector2.ZERO, "life": 480, "age": 0})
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
				if swat.has_area() and swat.intersects(Rect2(t.pos - Vector2(0.25, 0.25), Vector2(0.5, 0.5))):   # can be hit away
					t.life = 0
					d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.owner.info.color, 8, 0.7)
					return
			t.pos += t.vel * Fighter.DT
			t.node.position = Vector3(t.pos.x, t.pos.y, 0.1)
			t.node.scale = Vector3.ONE * (0.75 if t.kind == "ping" else 0.85) * clampf(t.life / 6.0, 0.05, 1)
			if fighting and touches(t.pos, 0.2, foe) and d.strike(foe, t.move, 1 if t.vel.x >= 0 else -1) != "miss":
				t.life = 0
			elif d.arena.landed(t.pos, 0.05, t.vel.y < 0):
				t.life = 0
		"stroke":
			t.node.material_override.albedo_color.a = clampf(t.life / 15.0, 0, 1) * (0.55 if t.done else 1.0)
			if t.life < 15:
				return
			for o in d.things:   # paint over whatever the foe throws
				if o.owner != t.owner and o.kind in PROJECTILES and not o.get("held", false) and o.life > 0 and t.points.any(func(p): return p.distance_to(o.pos) < 0.45):
					o.life = 0
					d.burst(Vector3(o.pos.x, o.pos.y, 0.4), t.color, 8, 0.8)
			var body := foe.hurtbox().grow(0.1)
			if fighting and not t.done and t.points.any(func(p): return body.has_point(p)):
				t.done = d.strike(foe, t.move, 1 if foe.pos.x >= t.owner.pos.x else -1) != "miss"
		"prim":
			t.age += 1
			var waiting: bool = t.vel == Vector2.ZERO
			for f in d.fighters:   # whoever hits it sends it at the other one
				var h: Rect2 = f.hitbox()
				if (waiting or f != t.owner) and f.move.get("act", "") != "ball" and h.has_area() and h.intersects(Rect2(t.pos - Vector2(0.35, 0.35), Vector2(0.7, 0.7))):
					var push: Vector2 = f.move.push
					t.vel = Vector2(f.facing * 13.0, 0) if absf(push.y) < 8.0 else Vector2(f.facing * 8.0, 10.0 * signf(push.y))
					t.owner = f
					t.life = 90
					d.sound.emit("hit")
					d.burst(Vector3(t.pos.x, t.pos.y, 0.4), Color.WHITE, 8, 0.8)
					foe = d.foe_of(f)
					break
			t.pos += t.vel * Fighter.DT
			if t.vel != Vector2.ZERO:
				t.node.rotation += Vector3(0.1, 0.15, 0.2)
				var ground := d.arena.landed(t.pos, 0.28, t.vel.y <= 0.0)
				if ground and t.vel.y < 0:
					t.pos.y = ground.top + 0.28
					t.vel.y = absf(t.vel.y)
				if fighting and touches(t.pos, 0.3, foe) and d.strike(foe, BALL_HIT, 1 if t.vel.x >= 0 else -1) != "miss":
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

# Where a fighter's waiting ball or clone is, for the CPU.
static func marker(d: Duel, f: Fighter) -> Vector2:
	for t in d.things:
		if t.owner == f and (t.kind == "clone" or t.kind == "prim" and t.vel == Vector2.ZERO) and t.life > 15:
			return t.pos
	return Vector2.INF

# What the CPU does with its class. Empty: nothing special right now.
static func plan(me: Fighter, foe: Fighter, gap: float, toward: float, r: float) -> Dictionary:
	var level_with := absf(foe.pos.y - me.pos.y) < 1.0
	match me.id:
		"pidgin":   # keep away and shoot
			var out := -toward if me.pos.x * -toward < 4.0 else toward
			if gap < 2.0:
				return {"heavy": true, "x": out, "y": 1.0} if r < 0.45 else ({"light": true} if r < 0.75 else {})
			if gap < 5.5:
				return {"light": true} if r < 0.6 and level_with else {"x": out if gap < 3.5 else 0.0}
		"tux":
			if gap > 1.2 and gap < 2.8 and r < 0.4 and foe.state != "attack":
				return {"heavy": true, "y": 0.0}
		"xue":
			if gap < 3.0 and r < 0.3 and me.arena.top_at(me.pos.x + toward * 3.2, me.pos.y) != Arena.NONE:
				return {"heavy": true, "x": toward, "y": 0.0}
		"kiki":
			if gap > 0.9 and gap < 3.0 and r < 0.4:
				return {"heavy": true, "x": toward, "y": 0.0}
		"suzanne":
			if me.marker != Vector2.INF and (me.marker.x - me.pos.x) * me.facing > 0.0 and me.marker.distance_to(me.pos) < 1.7:
				return {"light": true} if r < 0.7 else {}
			if me.marker == Vector2.INF and gap > 1.6 and gap < 6.0 and r < 0.45:
				return {"heavy": true, "y": 0.0}
		"wilber":
			if me.marker == Vector2.INF:
				return {"heavy": true, "y": 0.0} if gap > 1.0 and r < 0.35 else {}
			if gap < 1.3 and me.marker.distance_to(me.pos) > 1.2 and r < 0.55:
				return {"heavy": true, "y": 0.0}
	return {}
