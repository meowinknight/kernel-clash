class_name Ferris
# Ferris, the crab of Rust: his poses, borrowing, turning the foe into a crab, unsafe, and how he panics.

const LOAN := 480              # frames a borrowed move lives
const LENT := 240              # and what a borrowed special leaves behind still belongs to him this long
const PANIC := 46              # frames of panic after unwrapping nothing
const CRAB := 300              # frames the foe has been rewritten
const CRAB_SIZE := 0.62
const CRAB_WALK := 0.85
const CRAB_TAKES := 1.2
const CRAB_FLIES := 1.25
const UNSAFE := 360
const RACE := 14               # frames until the other thread hits too
const FLIPS := 62              # knocked out: runs around until then, and falls on his back
const GONE := 82
# All a rewritten foe can do
const NIP := {"tier": 1, "pose": "pinch", "startup": 5, "active": 3, "recovery": 12, "damage": 2, "stun": 15, "push": Vector2(2.4, 0),
	"box": Rect2(0.0, 0.1, 0.85, 0.7), "lunge": 1.6}
const TWICE := {"damage": 6, "stun": 24, "push": Vector2(3, 4), "no_meter": true}
const SAID := ["integer overflow", "use after free", "data race", "dangling pointer", "segmentation fault"]
const RED := Color(1, 0.36, 0.32)

# A crab has claws instead of arms and six legs, so he has his own poses: as in Rig, and ol, or: how far the claws are
# open, high: how far the body is above where it rests.
const REST := {"lean": Vector3.ZERO, "ul": Vector3(1, 0.1, 0.5), "fl": Vector3(0.15, 0.55, 1), "ur": Vector3(-1, 0.1, 0.5), "fr": Vector3(-0.15, 0.55, 1),
	"ol": 0.2, "or": 0.2, "high": 0.0}
const POSES := {
	"idle": {},
	"menu": {"ul": Vector3(1, 0.5, 0.3), "fl": Vector3(0.35, 1, 0.5), "ur": Vector3(-1, 0.2, 0.4), "fr": Vector3(-0.2, 0.5, 1), "ol": 0.35},
	"air": {"ul": Vector3(1, 0.6, 0.2), "fl": Vector3(0.6, 1, 0.3), "ur": Vector3(-1, 0.6, 0.2), "fr": Vector3(-0.6, 1, 0.3), "ol": 0.5, "or": 0.5, "high": 0.06},
	"dash": {"lean": Vector3(0.22, 0, 0), "ul": Vector3(1, 0.1, -0.3), "fl": Vector3(0.7, 0.2, -0.8), "ur": Vector3(-1, 0.1, -0.3), "fr": Vector3(-0.7, 0.2, -0.8), "ol": 0.0, "or": 0.0},
	"block": {"lean": Vector3(0.1, 0, 0), "ul": Vector3(0.5, 0.2, 1), "fl": Vector3(-0.7, 0.8, 0.35), "ur": Vector3(-0.5, 0.2, 1), "fr": Vector3(0.7, 0.8, 0.35), "sl": 1.35, "sr": 1.35, "ol": 0.0, "or": 0.0, "high": -0.03},
	"hit": {"lean": Vector3(-0.4, 0, 0), "ul": Vector3(1, 0.6, 0.1), "fl": Vector3(0.8, 0.8, 0.5), "ur": Vector3(-1, 0.6, 0.1), "fr": Vector3(-0.8, 0.8, 0.5), "ol": 0.7, "or": 0.7, "high": 0.05},
	"dizzy": {"lean": Vector3(0.12, 0, 0.12), "ul": Vector3(1, -0.1, 0.2), "fl": Vector3(0.9, -0.25, 0.7), "ur": Vector3(-1, -0.1, 0.2), "fr": Vector3(-0.9, -0.25, 0.7), "ol": 0.6, "or": 0.6, "high": -0.03},
	"ko": {"lean": Vector3(-0.3, 0, 0), "tilt": -1.2, "ul": Vector3(1, 0.4, 0), "fl": Vector3(1, 0.6, 0), "ur": Vector3(-1, 0.4, 0), "fr": Vector3(-1, 0.6, 0), "ol": 0.6, "or": 0.6},
	"win": {"lean": Vector3(-0.12, 0, 0), "ul": Vector3(0.8, 0.9, 0.1), "fl": Vector3(0.25, 1, 0.1), "ur": Vector3(-0.8, 0.9, 0.1), "fr": Vector3(-0.25, 1, 0.1), "sl": 1.25, "sr": 1.25, "ol": 0.4, "or": 0.4, "high": 0.06},
	# in panic, both claws in the air
	"panic": {"lean": Vector3(-0.1, 0, 0), "ul": Vector3(1, 1, 0), "fl": Vector3(0.5, 1, 0.1), "ur": Vector3(-1, 1, 0), "fr": Vector3(-0.5, 1, 0.1), "sl": 1.2, "sr": 1.2, "ol": 0.7, "or": 0.7, "high": 0.05},
	# one claw, the other one, and both at once
	"pinch_wind": {"lean": Vector3(-0.05, -0.45, 0), "ur": Vector3(-1, 0.2, -0.4), "fr": Vector3(-0.5, 0.4, 0.9), "or": 0.9, "sr": 1.1},
	"pinch": {"lean": Vector3(0.12, 0.5, 0), "ur": Vector3(-0.2, 0.15, 1), "fr": Vector3(0.0, 0.1, 1), "or": -0.05, "sr": 1.8, "ul": Vector3(1, 0.1, -0.3), "fl": Vector3(0.6, 0.6, 0.3)},
	"pinch2_wind": {"lean": Vector3(-0.05, 0.45, 0), "ul": Vector3(1, 0.2, -0.4), "fl": Vector3(0.5, 0.4, 0.9), "ol": 0.9, "sl": 1.1},
	"pinch2": {"lean": Vector3(0.12, -0.5, 0), "ul": Vector3(0.2, 0.25, 1), "fl": Vector3(0.0, 0.3, 1), "ol": -0.05, "sl": 1.9, "ur": Vector3(-1, 0.1, -0.3), "fr": Vector3(-0.6, 0.6, 0.3)},
	"match_wind": {"lean": Vector3(-0.3, 0, 0), "ul": Vector3(1, 0.5, 0.0), "fl": Vector3(0.9, 0.4, 0.4), "ur": Vector3(-1, 0.5, 0.0), "fr": Vector3(-0.9, 0.4, 0.4), "sl": 1.4, "sr": 1.4, "ol": 0.8, "or": 0.8, "high": 0.05},
	"match": {"lean": Vector3(0.3, 0, 0), "ul": Vector3(0.35, 0.2, 1), "fl": Vector3(-0.35, 0.2, 1), "ur": Vector3(-0.35, 0.2, 1), "fr": Vector3(0.35, 0.2, 1), "sl": 1.9, "sr": 1.9, "ol": 0.0, "or": 0.0, "high": 0.05},
	# a claw bigger than himself: wide open over his head, and shut around the foe
	"unwrap_wind": {"lean": Vector3(-0.35, -0.35, 0), "ur": Vector3(-0.5, 1, -0.2), "fr": Vector3(-0.1, 1, 0.2), "sr": 2.7, "or": 0.75, "ul": Vector3(1, -0.1, 0.4), "high": -0.04},
	"unwrap": {"lean": Vector3(0.3, 0.35, 0), "ur": Vector3(-0.2, 0.35, 1), "fr": Vector3(0.05, 0.12, 1), "sr": 3.0, "or": -0.05, "ul": Vector3(1, 0.1, -0.5), "fl": Vector3(0.8, 0.3, -0.5), "high": 0.04},
	# reaches out, and takes something back with him
	"borrow_wind": {"lean": Vector3(0.05, 0.55, 0), "ul": Vector3(1, 0.1, -0.2), "fl": Vector3(0.3, 0.2, 1), "ol": 0.6, "sl": 1.3},
	"borrow": {"lean": Vector3(0.22, -0.45, 0), "ul": Vector3(0.25, 0.2, 1), "fl": Vector3(0.0, 0.2, 1), "ol": 0.05, "sl": 2.45, "ur": Vector3(-1, 0.1, -0.4), "fr": Vector3(-0.7, 0.4, 0.2)},
	"kick_wind": {"ur": Vector3(-1, 0.2, -0.3), "fr": Vector3(-0.4, 0.0, 1), "or": 0.9},
	"kick": {"lean": Vector3(0.3, 0.3, 0), "ur": Vector3(-0.2, -0.15, 1), "fr": Vector3(0, -0.2, 1), "sr": 1.65, "or": 0.0, "ul": Vector3(1, 0.5, -0.2), "fl": Vector3(0.7, 0.8, 0)},
	"uppercut_wind": {"lean": Vector3(0.3, -0.3, 0), "ur": Vector3(-0.6, -0.1, 0.8), "fr": Vector3(-0.1, -0.1, 1), "or": 0.6, "high": -0.05},
	"uppercut": {"lean": Vector3(-0.35, 0.3, 0), "ur": Vector3(-0.2, 1, 0.6), "fr": Vector3(0, 1, 0.3), "sr": 1.95, "or": 0.0, "high": 0.12},
	"sweep_wind": {"lean": Vector3(0.05, -0.7, 0), "ur": Vector3(-1, -0.05, 0), "fr": Vector3(-1, -0.1, 0.3), "or": 0.6, "high": -0.05},
	"sweep": {"lean": Vector3(0.1, 0.7, 0), "ur": Vector3(-0.3, -0.05, 1), "fr": Vector3(0.1, -0.12, 1), "sr": 1.9, "or": 0.3, "high": -0.05},
	"dive_wind": {"lean": Vector3(-0.3, 0, 0), "ul": Vector3(0.6, 1, 0), "fl": Vector3(0.2, 1, 0.2), "ur": Vector3(-0.6, 1, 0), "fr": Vector3(-0.2, 1, 0.2), "sl": 1.4, "sr": 1.4, "ol": 0.7, "or": 0.7},
	"dive": {"lean": Vector3(0.5, 0, 0), "ul": Vector3(0.4, -0.3, 1), "fl": Vector3(0, -0.5, 1), "ur": Vector3(-0.4, -0.3, 1), "fr": Vector3(0, -0.5, 1), "sl": 1.65, "sr": 1.65, "ol": 0.0, "or": 0.0},
	"cast_wind": {"lean": Vector3(-0.1, 0, 0), "ul": Vector3(1, 0.3, 0.2), "fl": Vector3(0.1, 0.8, 0.6), "ur": Vector3(-1, 0.3, 0.2), "fr": Vector3(-0.1, 0.8, 0.6), "ol": 0.4, "or": 0.4},
	"cast": {"lean": Vector3(0.15, 0, 0), "ul": Vector3(0.5, 0.2, 1), "fl": Vector3(0.0, 0.3, 1), "ur": Vector3(-0.5, 0.2, 1), "fr": Vector3(0.0, 0.3, 1), "sl": 1.45, "sr": 1.45, "ol": 0.5, "or": 0.5},
	"summon": {"lean": Vector3(-0.25, 0, 0), "ul": Vector3(0.7, 1, 0.1), "fl": Vector3(0.2, 1, 0.1), "ur": Vector3(-0.7, 1, 0.1), "fr": Vector3(-0.2, 1, 0.1), "sl": 1.4, "sr": 1.4, "ol": 0.6, "or": 0.6, "high": 0.06},
}

# ---- rules ----

# `&mut foe.move`: his until he uses it or its lifetime is over, and as long as he has it, the foe does not.
static func borrow(d: Duel, f: Fighter, foe: Fighter) -> void:
	if foe.hp == 0 or f.loan != "":
		return
	var k := foe.used if foe.used != "" else "special"
	var m: Dictionary = foe.used_move if foe.used != "" else foe.info.special
	if m.has("air"):   # he may stand when he uses it
		m = foe.info[k]
	m = m.duplicate()
	for q in ["link", "jump_cancel"]:
		m.erase(q)
	f.loan = k
	f.loan_move = m
	f.loan_from = foe.id
	f.loan_left = LOAN
	foe.moved = k
	Fx.pop(d, Vector3(foe.pos.x, foe.pos.y + 2.1, 0.6), "&mut " + path(foe, k), f.info.color)
	d.arena.line.emit("ferris: let x = &mut %s;" % path(foe, k), f.info.color)
	d.sound.emit("bell")

# As it would be called in Rust: tux.pogo
static func path(f: Fighter, k: String) -> String:
	return "%s.%s" % [f.id, f.move_name(k).to_lower().replace(" attack", "").replace("'", "").replace(" ", "_")]

static func give_back(d: Duel, f: Fighter) -> void:
	if f.loan == "":
		return
	f.loan = ""
	f.loan_left = 0
	d.foe_of(f).moved = ""

# Does what the foe did. The move is given back right away.
static func use(f: Fighter) -> void:
	var special := f.loan == "special"
	f.move = f.loan_move
	f.chosen = 1 if f.buffered_y > 0.5 else -1 if f.buffered_y < -0.5 else 0
	var stick := Vector2(f.buffered_x, f.buffered_y)
	f.aim = stick.normalized() if stick.length() > 0.4 else Vector2(f.facing, 0)
	if f.grounded and f.aim.y < 0.0:
		f.aim = Vector2(f.facing, 0)
	f.charges = f.move.get("charges", 0)
	f.cooldown = f.info.special.cooldown
	if special:
		f.lent = f.loan_from
		f.lent_left = LENT
	f.swings += 1
	f.poise = int(f.move.has("interjects") or f.move.has("firm"))
	f.has_hit = false
	f.connected = false
	f.buffered = ""
	f.enter("attack")
	f.cue.emit("whoosh")
	f.act.emit(f, {"act": "drop"})

# The foe, rewritten in Rust.
static func rewrite(d: Duel, foe: Fighter, color: Color) -> void:
	d.end_ult(foe)
	foe.crab = CRAB
	foe.hidden = false
	foe.buffered = ""
	foe.desk = false
	foe.blocking = false
	foe.rolled = 0
	foe.vel = Vector2(0, 5.0)
	foe.grounded = false
	foe.stun = 26
	foe.enter("hit")
	Fx.smoke(d, Vector3(foe.pos.x, foe.pos.y + 0.8, 0.5))
	d.burst(Vector3(foe.pos.x, foe.pos.y + 0.8, 0.5), color, 34, 2.0)
	Fx.pop(d, Vector3(foe.pos.x, foe.pos.y + 1.7, 0.6), "Finished `release` profile", color)
	d.arena.line.emit("   Compiling %s v0.1.0 (rewritten in Rust)" % foe.id, color)
	d.shake = maxf(d.shake, 0.3)
	d.sound.emit("boom")

static func step(d: Duel, f: Fighter) -> void:
	if f.loan != "":
		f.loan_left -= 1
		if f.loan_left <= 0:
			Fx.pop(d, Vector3(f.pos.x, f.pos.y + 1.7, 0.6), "does not live long enough", RED)
			give_back(d, f)
			f.cooldown = f.info.special.cooldown
	if f.crab > 0:
		f.crab -= 1
		if f.crab == 0:
			back(d, f)
	f.lawless = maxi(f.lawless - 1, 0)
	if f.race > 0:
		f.race -= 1
		if f.race == 0 and f.hp > 0:
			var foe := d.foe_of(f)
			if foe.hp > 0:
				d.strike(foe, TWICE, 1 if foe.pos.x >= f.pos.x else -1)

static func back(d: Duel, f: Fighter) -> void:
	f.crab = 0
	Fx.smoke(d, Vector3(f.pos.x, f.pos.y + 0.8, 0.5))
	d.sound.emit("blink")

# Undefined behavior: a hit inside of unsafe does something else too. Which is decided before the hit.
static func undefined(d: Duel, f: Fighter, foe: Fighter, what: int) -> void:
	Fx.pop(d, Vector3(foe.pos.x, foe.pos.y + 2.2, 0.6), SAID[what], RED)
	d.arena.line.emit("undefined behavior: " + SAID[what], RED)
	match what:
		1:
			foe.guard = minf(foe.guard, 10.0)
			foe.evade = 0
			foe.meter = 0
		2: f.race = RACE
		3:
			if foe.hp > 0:
				d.burst(Vector3(foe.pos.x, foe.pos.y + 0.9, 0.5), RED, 24, 1.6)
				foe.pos = d.arena.drop_spot(d.rng.randf_range(-5.0, 5.0)) + Vector2(0, 3.0)
				foe.vel = Vector2.ZERO
				foe.grounded = false
				d.burst(Vector3(foe.pos.x, foe.pos.y + 0.9, 0.5), RED, 24, 1.6)
		4:
			f.hp = maxi(f.hp - 5, 1)
			f.glow(RED)

# ---- how it looks ----

# Two edges that shut where a claw does.
static func snap(parent: Node, at: Vector2, facing: int, size: float, color: Color) -> void:
	if not Fx.enabled:
		return
	for side in [-1, 1]:
		var n := MeshInstance3D.new()
		parent.add_child(n)
		n.position = Vector3(at.x, at.y, 0.5)
		var points := []
		for i in 11:
			var a := PI * i / 10.0
			points.append(Vector2(-cos(a) * facing, side * sin(a) * 0.5) * size)
		Fx.stroke(n, points, 0.13 * size, color)
		n.scale.y = 1.5
		var t := n.create_tween()
		t.tween_property(n, "scale:y", 0.35, 0.08).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(n.hide)
		if side > 0:
			t.tween_callback(func(): Fx.burst(parent, Vector3(at.x, at.y, 0.5), color, 7, 0.8))
		t.tween_callback(n.queue_free)

# He turns his face to the camera when nothing happens, and walks sideways.
static func turn(r: Rig, f: Fighter) -> void:
	var how := 0.0
	if f.state == "free" and not f.blocking:
		how = 0.85 if absf(f.vel.x) > 0.6 else 0.4
	elif f.state in ["win", "dizzy", "ko"]:
		how = 0.7
	r.twirl = lerpf(r.twirl, -f.facing * deg_to_rad(66) * how, 0.22)

static func draw(f: Fighter) -> void:
	var d: Duel = f.get_parent()
	if f.state == "attack" and f.frame >= f.move.startup and f.swiped != f.swings:
		f.swiped = f.swings
		var c: Color = f.info.color.lightened(0.45)
		match f.move.pose:
			"pinch", "kick": snap(d, f.pos + Vector2(f.facing * 1.0, 0.6), f.facing, 0.42, c)
			"pinch2": snap(d, f.pos + Vector2(f.facing * 1.1, 0.75), f.facing, 0.46, c)
			"match": snap(d, f.pos + Vector2(f.facing * 1.15, 0.7), f.facing, 0.75, c)
			"unwrap": snap(d, f.pos + Vector2(f.facing * 1.35, 0.8), f.facing, 1.05, Color(1, 0.92, 0.8))
			"uppercut": snap(d, f.pos + Vector2(f.facing * 0.45, 1.6), f.facing, 0.6, c)
			"sweep": Fx.swipe(d, f.pos, f.facing, [-120, -10, 1.5, 0.4, 0.4, 0.2], c)
			"dive": snap(d, f.pos + Vector2(f.facing * 0.8, 0.1), f.facing, 0.6, c)
	if f.panicking and f.state == "dizzy":
		f.position.x += sin(f.frame * 1.9) * 0.05
		f.rig.cover(Color(1, 0.1, 0.05, 0.3 + 0.2 * sin(f.frame * 0.7)))
	else:
		f.panicking = false
	if f.lawless > 0:
		f.rig.cover(Color(1, 0.12, 0.05, maxf(f.rig.flash, 0.22 + 0.16 * sin(f.clock * 11.0))))
	if f.cropped:
		draw_end(f, d)

# Knocked out he panics: runs around with both claws up, and falls on his back.
static func draw_end(f: Fighter, d: Duel) -> void:
	var t := d.since_ko()
	var runs := clampf((t - 10) / 8.0, 0, 1) * (1.0 if t < FLIPS else 0.0)
	var twitch := clampf(1.0 - (t - FLIPS - 14) / 70.0, 0, 1) if t >= FLIPS else 1.0
	f.rig.twirl = -f.facing * deg_to_rad(66)
	f.rig.pose("panic", 0.4, t / 60.0 * 1.6, runs if t < FLIPS else twitch * 0.9)
	f.position.x += sin((t - 10) * 0.2) * 0.85 * runs if t < FLIPS else 0.0
	f.position.x += sin(t * 2.7) * 0.03 if t < 14 else 0.0
	if t < FLIPS:
		f.position.y += absf(sin(t * 0.4)) * 0.1 * runs
		f.fell = false
		return
	var k := clampf((t - FLIPS) / 16.0, 0, 1)
	var up := 4.0 * k * (1.0 - k) * 0.9
	var hop := absf(sin((t - FLIPS - 16) * 0.3)) * 0.14 * exp(-(t - FLIPS - 16) * 0.14) if k >= 1.0 else 0.0
	f.rotation.z = -f.facing * PI * k
	var middle := Vector3(0, f.info.height / 2, 0)
	f.position += middle - middle.rotated(Vector3.BACK, f.rotation.z) + Vector3(0, up + hop, 0)
	if k >= 1.0 and not f.fell:
		f.fell = true
		Fx.smoke(d, Vector3(f.pos.x, f.pos.y + 0.2, 0.4))
		f.cue.emit("land")

# Whoever has been rewritten: a small crab in their colour.
static func draw_crab(f: Fighter, p: String, walk: float) -> void:
	if f.crab <= 0:
		if f.shell:
			f.shell.visible = false
		return
	if f.shell == null:
		if not Fx.enabled:
			return
		f.shell = Rig.new()
		f.add_child(f.shell)
		f.shell.setup("ferris")
		f.shell.scale = Vector3.ONE * CRAB_SIZE
	turn(f.shell, f)
	f.shell.rotation.y = lerp_angle(f.shell.rotation.y, f.facing * deg_to_rad(66), 0.3)
	f.shell.pose(p, 0.5, f.clock, walk)
	f.shell.visible = (f.invuln < 10 or (f.invuln / 4) % 2 == 0) and not f.hidden and (f.crab > 60 or (f.crab / 5) % 2 == 0 or f.crab < 4)
	f.shell.cover(Color(f.flash_color, f.rig.flash) if f.rig.flash > 0.4 else Color(f.info.color, 0.38))
	f.rig.visible = false

static func mono(on: Control, at: Vector2, text: String, color: Color, points := 15) -> void:
	on.draw_string(Ddb.mono(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)

# The same terminal as over the fighters, see Prompt, with more to say.
static func panic(on: Control, at: Vector2, age: int, blink: int, ends: bool, foe: String) -> void:
	const GREEN := Color(0.5, 1, 0.5)
	var rows := [["cargo run --release", Prompt.WHITE], ["   Compiling ferris v1.0.0", GREEN], ["     Running `target/release/ferris`", GREEN],
		["thread 'main' panicked at src/%s.rs:101:13:" % foe, RED], ["called `Option::unwrap()` on a `None` value", RED],
		["note: run with `RUST_BACKTRACE=1` for a backtrace", Prompt.WHITE]]
	if age >= 6:
		Prompt.log(on, at, rows, mini(1 + (age - 6) / 8, 3) if age < FLIPS - 20 else 3 + (age - FLIPS + 20) / 5, ends or (blink / 25) % 2 == 0)
