class_name Ultimates
# Every fighter's ultimate. Shared rules: it needs a full meter, starts with a wind-up, and
# getting hit while performing it wastes the meter and doubles the knockback.

const SHAPE_HIT := {"damage": 10, "stun": 22, "push": Vector2(3, 4), "no_meter": true}
const BOOT_HIT := {"damage": 8, "stun": 22, "push": Vector2(3, 5), "no_meter": true}
const LINE_HIT := {"damage": 24, "stun": 32, "push": Vector2(6, 7), "no_meter": true}
const PAINT_HIT := {"damage": 8, "stun": 20, "push": Vector2(1, 0), "no_meter": true}
const SHADOW_HIT := {"damage": 7, "stun": 12, "push": Vector2(1, 0), "no_meter": true}
const PEER_HIT := {"damage": 6, "stun": 18, "push": Vector2(2.5, 3), "no_meter": true}
const MESSAGE_HIT := {"damage": 5, "stun": 16, "push": Vector2(1.5, 1), "no_meter": true}
const BREACH_HIT := {"damage": 9, "stun": 36, "push": Vector2(0, 3), "no_meter": true}
const GLYPH_HIT := {"damage": 7, "stun": 16, "push": Vector2(2, 1), "no_meter": true}
const GLYPH_SPEED := 18.0
const GLYPH_FASTEST := 26.0
const GLYPH_FASTER := 1.08      # by every parry
const GLYPH_TURN := 0.08        # how far it can turn in a frame
const GLYPH_RISE := 14          # frames going straight up when shot
const GLYPH_LOCK := 24          # then it hangs there, aiming
const GLYPH_HIGH := 2.7         # above whoever shot it
const GLYPH_BURNS := 3          # from this parry on it is on fire, only for show
const GLYPH_GROWS := 3          # damage added by every parry, without a limit
const PLEDGE_TIME := 300
const BREACHES := 3             # violations before the pledge is over
const PAINT_TIME := 180
const LINE_DELAY := 16          # frames between finishing the line and the cut
const BOOT_TIME := 170
const BOOT_HEAL := 12
const MANGLE_TIME := 300
const RF_TIME := 300            # how long Tux pulses red
const RF_COUNT := 1
const SHRED_HIT := {"damage": 2, "stun": 30, "push": Vector2.ZERO, "no_meter": true}
const CRASH_ARMED := 300        # how long Konqi has to land that hit
const CRASH_TIME := 120
const MULTI_TIME := 300
const MULTI := 6
const WALL_TIME := 360
const HELD_STUN := 24           # after Suzanne lets go
const ROLL_TIME := 240
const QUEUE_TIME := 300
const POUNCE_TIME := 300
const USE_TIME := 300
const USE := {"lto": "faster", "hardened": "tougher", "avx2": "stronger", "threads": "quicker compiler"}
const USE_MINUS := {"lto": "slower", "hardened": "fragile", "avx2": "weaker", "threads": "slower compiler"}
const USE_MINUS_ONE_IN := 6
const POUNCE_REST := 40         # frames between two pounces
const POUNCE_MOVE := {"pose": "dive", "startup": 1, "active": 4, "recovery": 8, "damage": 6, "stun": 26, "push": Vector2(5, 4),
	"box": Rect2(-0.9, -0.3, 1.8, 1.7), "no_meter": true}
const REMOVABLE := ["light", "heavy", "special", "ultimate", "dash", "block"]

static func make(id: String, pick: int) -> Base:
	match id:
		"tux": return Garbage.new() if pick == 1 else Boot.new()
		"gnu": return Emacs.new() if pick == 1 else Copyleft.new()
		"konqi": return Popups.new()
		"kiki": return Cut.new()
		"suzanne": return Shapes.new()
		"wilber": return Spill.new()
		"puffy": return Pledge.new()
		"emule": return Peers.new()
		"pidgin": return Unread.new()
		"larry": return UseFlags.new()
	return Tty3.new() if pick == 1 else Shadow.new()

# With sudo everyone who has one does this instead, whichever ultimate they chose.
static func make_root(id: String) -> Base:
	match id:
		"tux": return Rf.new()
		"wilber": return Clear.new()
		"gnu": return Shred.new()
		"konqi": return Crash.new()
		"kiki": return Multi.new()
		"suzanne": return Grs.new()
		"puffy": return Firewall.new()
		"xue": return Roll.new()
		"emule": return Queue.new()
		"pidgin": return Pounce.new()
		"larry": return World.new()
	return null

class Base:
	var d: Duel
	var f: Fighter
	var foe: Fighter
	var t := 0              # frames since the wind-up ended
	var wind := 24
	var node: Node3D        # removed when the ultimate ends

	func begin(duel: Duel, who: Fighter) -> void:
		d = duel
		f = who
		foe = d.foe_of(who)
		start()

	func step(cmd: Dictionary) -> void:
		f.vel.x = move_toward(f.vel.x, 0, 0.7)
		if wind > 0:
			wind -= 1
			f.buffered = ""
			return
		t += 1
		run(cmd)

	# The button pressed since last frame, or "".
	func press() -> String:
		var b := f.buffered
		f.buffered = ""
		return b

	func finish(recovery := 24) -> void:
		f.move = {"pose": "summon", "startup": 1, "active": 1, "recovery": recovery}
		f.has_hit = false
		f.connected = false
		f.enter("attack")

	func cleanup() -> void:
		f.hidden = false
		if node:
			node.queue_free()
			node = null

	func start() -> void: pass
	func run(_cmd: Dictionary) -> void: pass
	func pose() -> String: return "cast_wind"
	func prompt() -> Array: return []              # [button, done] shown over the fighter
	func bot(_rng: RandomNumberGenerator, _level: int) -> Dictionary: return {}

# Press the light button three times. Presses count from the very start, even in the wind-up.
class Mash extends Base:
	const PRESSES := 3
	var hits := 0

	func step(cmd: Dictionary) -> void:
		if hits < PRESSES and press() == "light":
			hits += 1
			d.sound.emit("chant%d" % hits)
		super.step(cmd)

	func prompt() -> Array:
		return range(PRESSES).map(func(i): return ["light", i < hits])

	func bot(rng: RandomNumberGenerator, level: int) -> Dictionary:
		return {"light": hits < PRESSES and rng.randf() < [0.06, 0.1, 0.16][level]}

# Larry with sudo: compiles another map, and everything on it is paper. The foe becomes a cardboard figure.
class World extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# emerge -e @world")

	func run(_cmd: Dictionary) -> void:
		d.compile_world()
		d.sound.emit("bell")
		finish(1)

	func pose() -> String: return "summon"

# Larry: a random USE flag for himself. Mostly with a plus.
class UseFlags extends Base:
	func run(_cmd: Dictionary) -> void:
		f.use = USE.keys()[f.rng.randi() % USE.size()]
		f.use_on = f.rng.randi() % USE_MINUS_ONE_IN != 0
		f.use_left = USE_TIME
		d.say(f, (USE if f.use_on else USE_MINUS)[f.use].to_upper())
		d.sound.emit("bell" if f.use_on else "error")
		d.burst(Vector3(f.pos.x, f.pos.y + 0.9, 0.5), Color(0.5, 1, 0.5) if f.use_on else Color(1, 0.35, 0.3), 24, 1.5)
		finish(10)

	func pose() -> String: return "summon"

# Gnu: meditate, mash, and the GPL logo falls.
class Copyleft extends Mash:
	const CALM := 30           # he meditates at least this long, however fast the mashing

	func start() -> void:
		node = Fx.aura(f.info.color)
		f.add_child(node)

	# The glow fades in, breathes, and grows with every press.
	func step(cmd: Dictionary) -> void:
		super.step(cmd)
		node.modulate.a = move_toward(node.modulate.a, 0.7 + hits * 0.1, 0.04)
		node.scale = Vector3.ONE * (1.0 + hits * 0.15 + sin(d.clock * 0.09) * 0.05)

	func run(_cmd: Dictionary) -> void:
		if hits >= PRESSES and t >= CALM:
			d.add_thing("logo", Fx.logo(), {"owner": f, "move": Duel.GPL, "pos": Vector2(foe.pos.x, 9), "ground": 0.0, "life": Duel.LOGO_DELAY + Duel.LOGO_FALL + 40, "age": 0, "done": false})
			d.sound.emit("summon")
			finish()
		elif t > 170:
			f.fizzle()

	func pose() -> String: return "meditate"

# Gnu, second choice: he hammers on his laptop until a macro comes up, which is one random button. Pressed in time it edits the foe's config: they
# walk backwards and their buttons are mixed up. The wrong button, or none, quits.
class Emacs extends Base:
	const KEYS := ["light", "heavy", "jump", "special", "dash"]
	const LIMIT := 60          # frames to press it
	const BEAT := 5            # frames between two blows on the keyboard
	var macro := ""
	var beat := 0

	func start() -> void:
		node = Fx.laptop(f.info.color)
		f.rig.pivot.add_child(node)   # turns and floats with him
		node.position = Vector3(0, 0.62, 0.85)
		d.say(f, "M-x edit-config")

	func step(cmd: Dictionary) -> void:
		beat += 1
		super.step(cmd)

	func run(_cmd: Dictionary) -> void:
		if macro == "":
			macro = KEYS[f.rng.randi() % KEYS.size()]
			f.buffered = ""
			d.sound.emit("blink")
			return
		var b := press()
		if b == "" and t <= LIMIT:
			return
		if b != macro:
			d.say(f, "C-g  Quit")
			f.fizzle()
			return
		if foe.can_parry():
			d.parry(foe, f.facing, true)
			return
		foe.mangle(f.rng)
		d.say(f, "Wrote ~/.emacs")
		d.sound.emit("error")
		d.burst(Vector3(foe.pos.x, foe.pos.y + 1.0, 0.5), f.info.color, 20, 1.4)
		for k in ["light", "heavy", "jump"]:
			d.arena.line.emit("(global-set-key (kbd \"%s\") '%s)" % [k, foe.remap[k]], Color(f.info.color, 0.8))
		finish(10)

	func prompt() -> Array:
		return [[macro, false]] if macro != "" else []

	func pose() -> String: return "type_l" if (beat / BEAT) % 2 == 0 else "type_r"

	func bot(rng: RandomNumberGenerator, level: int) -> Dictionary:
		if macro == "" or t < [30, 22, 16][level]:
			return {}
		if rng.randf() < [0.012, 0.006, 0.002][level]:   # a typo
			return {KEYS[rng.randi() % KEYS.size()]: true}
		return {macro: rng.randf() < [0.05, 0.09, 0.15][level]}

# Tux: every press starts a service, which sends out a small sliding Tux.
class Boot extends Mash:
	const GAP := 12            # frames between two of them, however fast the mashing
	var sent := 0
	var rest := 0

	func run(_cmd: Dictionary) -> void:
		rest = maxi(rest - 1, 0)
		if sent < hits and rest == 0:
			sent += 1
			rest = GAP
			d.say(f, "[ OK ]")
			Ultimates.runner(d, f, "slide", 0.5, 8.5, BOOT_HIT, 0.75)
			if sent == PRESSES:
				finish()
				return
		if t > 170:
			if sent > 0:
				finish()
			else:
				f.fizzle()

# Tux with sudo: he pulses red. If he lands a hit before he takes one, one of the foe's moves is gone
# until the round ends, see remove_moves().
class Rf extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# rm -rf")

	func run(_cmd: Dictionary) -> void:
		f.armed = RF_TIME
		d.sound.emit("summon")
		finish(1)

# Wilber with sudo: selects a random third of the map and clears it. The next time another third goes,
# but the last one always stays.
class Clear extends Base:
	const CLOSING := 100       # frames to get out of it

	func start() -> void:
		wind = 18
		d.say(f, "# Clear selection")

	func run(_cmd: Dictionary) -> void:
		d.arena.select_third(CLOSING)
		d.sound.emit("bell")
		finish(1)

# Gnu with sudo: runs at the foe and grabs them, blocking or not. Three passes, each empties a bar.
class Shred extends Base:
	const RUN := 18            # frames he runs for
	const PASS := 20
	const BARS := ["evade", "guard", "meter"]
	var caught := -1           # frames since then

	func start() -> void:
		d.say(f, "# shred")

	func run(_cmd: Dictionary) -> void:
		press()
		if caught < 0:
			f.vel.x = f.facing * 9.0 if d.arena.top_at(f.pos.x + f.facing * 0.6, f.pos.y) != Arena.NONE else 0.0
			if absf(foe.pos.x - f.pos.x) < 1.25 and absf(foe.pos.y - f.pos.y) < 1.0 and foe.invuln == 0 and foe.depth == 0.0 and not foe.hidden and foe.state != "ko":
				if foe.can_parry():
					d.parry(foe, f.facing, true)
					return
				caught = 0
				f.face(foe)
			elif t > RUN:
				d.say(f, "shred: missing file operand")
				finish(30)
				return
			else:
				return
		f.vel.x = 0.0
		if foe.state == "ko":
			finish(10)
			return
		foe.pos = Vector2(f.pos.x + f.facing * 0.95, maxf(foe.pos.y, f.pos.y))
		foe.vel = Vector2.ZERO
		if caught % PASS == 0:
			var n := caught / PASS
			if n == 3:
				foe.vel = Vector2(f.facing * 5.0, 5.0)
				foe.grounded = false
				finish(10)
				return
			d.strike(foe, SHRED_HIT, f.facing, true)
			foe.set(BARS[n], 0)
			d.say(f, "pass %d/3 (%s)" % [n + 1, BARS[n]])
			d.arena.line.emit("shred: %s: pass %d/3 (random)..." % [foe.id, n + 1], Arena.RED)
			d.burst(Vector3(foe.pos.x, foe.pos.y + 1.0, 0.5), Color(0.8, 0.8, 0.8), 24, 1.2)
		caught += 1

	func pose() -> String: return "cast_wind" if wind > 0 else ("cast" if caught < 0 or (caught / 5) % 2 == 0 else "smash")

# Konqi with sudo: his next hit crashes the foe, see Fighter.crashed.
class Crash extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# DrKonqi")

	func run(_cmd: Dictionary) -> void:
		f.armed = CRASH_ARMED
		d.sound.emit("summon")
		finish(1)

static func crash(d: Duel, f: Fighter, foe: Fighter) -> void:
	f.armed = 0
	foe.crashed = CRASH_TIME
	foe.stun = CRASH_TIME
	foe.invuln = 20            # what is left of that same attack does not end it
	foe.vel = Vector2.ZERO
	foe.buffered = ""
	foe.enter("dizzy")
	d.say(f, "CRASHED")
	d.arena.line.emit("%s: segfault at 0 ip 00007f3a error 4" % foe.id, Arena.RED)
	d.sound.emit("error")

# Kiki with sudo: whatever she paints is painted six times, in a circle around her.
class Multi extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# Multibrush")

	func run(_cmd: Dictionary) -> void:
		f.multi = MULTI_TIME
		f.cooldown = 0
		d.sound.emit("summon")
		finish(1)

# Suzanne with sudo: the foe is a selected object. She moves it around, then lets go.
class Grs extends Base:
	const LONGEST := 80
	const SPEED := 5.5

	func start() -> void:
		wind = 18
		d.say(f, "# G, R, S")

	func run(cmd: Dictionary) -> void:
		if t == 1:
			if foe.can_parry():
				d.parry(foe, f.facing, true)
				return
			if foe.invuln > 0 or foe.depth != 0.0 or foe.hidden or foe.state == "ko":
				f.fizzle()
				return
			d.sound.emit("bell")
		var b := press()
		if t > LONGEST or (t > 15 and b in ["light", "heavy", "special"]):
			foe.held = 0
			d.sound.emit("back")
			finish(14)
			return
		foe.held = 2
		var to := foe.pos + Vector2(cmd.get("x", 0.0), cmd.get("y", 0.0)) * SPEED * Fighter.DT
		if t <= 15:
			to.y += 0.08
		to = Vector2(clampf(to.x, -8.5, 8.5), clampf(to.y, 0.0, 6.0))
		for s in d.arena.floors:   # not into the ground
			if s.on and s.kind != "thin" and s.over(to.x, Fighter.HALF_WIDTH) and to.y < s.top and to.y > s.top - s.thick - 1.6:
				to.y = s.top
		foe.pos = to

	func pose() -> String: return "summon"

	func bot(_rng: RandomNumberGenerator, _level: int) -> Dictionary:   # over the closest edge
		return {"x": 1.0 if foe.pos.x >= 0.0 else -1.0, "light": d.arena.top_at(foe.pos.x) == Arena.NONE and t > 20}

# Puffy with sudo: a wall that only he and his attacks can pass, see Duel.step_wall().
class Firewall extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# pfctl -e")

	func run(_cmd: Dictionary) -> void:
		d.build_wall(f)
		finish(4)

	func pose() -> String: return "summon"

# Xue with sudo: rolls the foe up like a window, see Fighter.rolled.
class Roll extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# Roll up")

	func run(_cmd: Dictionary) -> void:
		if foe.can_parry():
			d.parry(foe, f.facing, true)
			return
		foe.rolled = ROLL_TIME
		foe.buffered = ""
		if foe.state == "attack":
			foe.enter("free")
		d.sound.emit("blink")
		finish(4)

	func pose() -> String: return "summon"

# eMule with sudo: the foe's buttons go into the queue, see Fighter.through_queue().
class Queue extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# Queue rank")

	func run(_cmd: Dictionary) -> void:
		if foe.can_parry():
			d.parry(foe, f.facing, true)
			return
		foe.queued = QUEUE_TIME
		d.sound.emit("error")
		finish(4)

	func pose() -> String: return "summon"

# Pidgin with sudo: whenever the foe starts an attack, Pidgin is there first.
class Pounce extends Base:
	func start() -> void:
		wind = 18
		d.say(f, "# Buddy pounce")

	func run(_cmd: Dictionary) -> void:
		f.pounce = POUNCE_TIME
		f.pounce_rest = 0
		d.sound.emit("bell")
		finish(1)

static func step_pounce(d: Duel, f: Fighter) -> void:
	var foe := d.foe_of(f)
	if f.pounce == 0 or f.pounce_rest > 0 or f.state not in ["free", "attack", "dash", "blockstun"] or foe.invuln > 0 or foe.depth != 0.0 or foe.hidden:
		return
	if foe.frame != 0 or not (foe.state == "ult" or foe.state == "attack" and foe.move.has("damage")):
		return
	f.pounce_rest = POUNCE_REST
	Fx.smoke(d, Vector3(f.pos.x, f.pos.y + 0.8, 0.5))
	f.pos = d.beside(foe, -foe.facing)
	f.vel = Vector2.ZERO
	f.grounded = f.supported()
	f.face(foe)
	f.move = POUNCE_MOVE
	f.has_hit = false
	f.connected = false
	f.buffered = ""
	f.enter("attack")
	d.say(f, "POUNCE")
	d.sound.emit("whoosh")

# Tux, second choice: random characters circle him, and every press of special shoots one. Getting
# hit loses those that are left. A parry sends one back, see "glyph" below.
class Garbage extends Base:
	const COUNT := 5
	# First and last code point of each range. Only signs that nearly every system has a font for.
	const RANGES := [[0xA1, 0xAC], [0xBF, 0xFF], [0x391, 0x3A1], [0x3B1, 0x3C9], [0x410, 0x44F], [0x2190, 0x2195], [0x2591, 0x2593], [0x21, 0x40]]

	func run(_cmd: Dictionary) -> void:
		for i in COUNT:
			d.add_thing("glyph", Fx.glyph(sign_of_noise(), f.info.color), {"owner": f, "move": GLYPH_HIT, "vel": Vector2.ZERO, "held": true, "lock": 0, "life": 400, "age": 0, "returns": 0, "beat": i, "pos": f.pos})
		d.say(f, "$ cat /dev/random")
		d.sound.emit("summon")
		finish(6)

	static func sign_of_noise() -> String:   # only for show, so not from the rng of the fight
		var r: Array = RANGES[randi() % RANGES.size()]
		return String.chr(randi_range(r[0], r[1]))

	func pose() -> String: return "summon"

# Xue, second choice: mash the light button three times to jump into TTY3, then walk and jump around in it while it boots. At the login prompt
# she leaps back out from wherever she is, hitting whoever stands there.
class Tty3 extends Mash:
	const DEPTH := -3.2
	const JUMP := 14           # frames to get in, and to get back out
	const SPEED := 6.5
	var away := 0
	var at := Vector2.ZERO     # y = 0 is the bottom of the terminal
	var rise := 0.0
	var spot := Vector2.ZERO   # where she will land

	func run(cmd: Dictionary) -> void:
		if hits < PRESSES:
			if t > 170:
				f.fizzle()
			return
		if away == 0:
			go_in()
		var jump := press() == "jump"
		away += 1
		f.invuln = 3
		d.boot = minf(away / float(BOOT_TIME), 1.0)
		if away <= BOOT_TIME:
			f.depth = DEPTH * minf(away / float(JUMP), 1.0)
			var x: float = cmd.get("x", 0.0)
			at.x = clampf(at.x + x * SPEED * Fighter.DT, -Fighter.STAGE_HALF, Fighter.STAGE_HALF)
			if jump and at.y == 0.0:
				rise = f.info.jump
				d.sound.emit("jump")
			rise -= Fighter.GRAVITY * Fighter.DT
			at.y = maxf(at.y + rise * Fighter.DT, 0.0)
			if at.y == 0.0:
				rise = 0.0
			f.vel = Vector2(x * SPEED if at.y == 0.0 else 0.0, 0)   # drives the walk cycle
			f.pos = at
			if absf(x) > 0.2:
				f.facing = 1 if x > 0 else -1
			if away % (BOOT_TIME / BOOT_HEAL) == 0:
				f.hp = mini(f.hp + 1, Fighter.MAX_HP)
			if away == BOOT_TIME:
				d.sound.emit("bell")
		else:
			var back := (away - BOOT_TIME) / float(JUMP)
			f.vel = Vector2.ZERO
			f.depth = DEPTH * (1.0 - back)
			f.pos.x = lerpf(at.x, spot.x, back)
			f.pos.y = lerpf(at.y, spot.y, back) + Exact.sine(back * PI) * 0.8
			if away == BOOT_TIME + JUMP:
				come_out()
				return
		if away <= BOOT_TIME:
			spot = d.arena.drop_spot(at.x)
		node.get_child(0).position = Vector3(spot.x, spot.y + 0.03, 0)

	func come_out() -> void:
		f.depth = 0.0
		f.pos = spot
		f.grounded = f.supported()
		f.invuln = 0
		f.face(foe)
		f.move = {"pose": "smash", "startup": 1, "active": 4, "recovery": 26, "damage": 16, "stun": 28, "push": Vector2(6, 6),
			"box": Rect2(-0.9, 0, 1.8, 1.5), "no_meter": true}
		f.has_hit = false
		f.connected = false
		f.enter("attack")
		d.sound.emit("cube")

	func go_in() -> void:
		at = Vector2(f.pos.x, f.pos.y)
		rise = 6.0             # hops in
		f.grounded = false
		node = Fx.landing_mark()
		node.add_child(Fx.tty_floor(DEPTH))
		d.add_child(node)
		d.sound.emit("jump")

	func prompt() -> Array:
		return super.prompt() if away == 0 else []

	func pose() -> String: return "cast_wind" if away == 0 else ("air" if at.y > 0.0 or away > BOOT_TIME else "idle")

	func cleanup() -> void:
		super.cleanup()
		f.depth = 0.0
		d.boot = -1.0

	func bot(rng: RandomNumberGenerator, level: int) -> Dictionary:
		if hits < PRESSES:
			return super.bot(rng, level)
		return {"x": clampf(foe.pos.x - at.x, -1, 1)}

# Xue, first choice: four strikes from the left, the right or above. A shadow shows the side
# first; holding block and that direction (or no direction for above) stops the strike.
class Shadow extends Base:
	const BEAT := 46
	const SHOW := 22
	var strikes := 0
	var side := 0          # -1, 0 (above) or 1

	func start() -> void:
		node = Rig.new()
		d.add_child(node)
		node.setup(f.id)
		node.overlay.albedo_color = Color(0, 0, 0, 0)
		node.visible = false

	func spot() -> Vector2:
		return foe.pos + Vector2(0, 1.7) if side == 0 else d.beside(foe, side)

	func run(cmd: Dictionary) -> void:
		press()
		f.invuln = 3
		f.vel = Vector2.ZERO
		var beat := (t - 1) % BEAT
		if t == 1 or (beat == 12 and strikes > 0):
			puff(f.pos)
		f.hidden = strikes == 0 or beat > 11
		if beat == SHOW:
			var x: float = cmd.get("x", 0.0)
			side = int(signf(x)) if absf(x) > 0.3 else (0 if cmd.get("y", 0.0) > 0.3 else f.rng.randi_range(-1, 1))
			foe.tell = side
		node.visible = beat >= SHOW
		if beat >= SHOW:
			var at := spot()
			node.position = Vector3(at.x, at.y, 0)
			node.rotation.y = -side * deg_to_rad(66)
			node.flash = 1.0
			node.pose("punch_wind", 1.0, 0.0, 0.0)
		if beat == BEAT - 1:
			strikes += 1
			f.pos = spot()
			puff(f.pos)
			f.face(foe)
			f.hidden = false
			var x: float = d.cmds[d.fighters.find(foe)].get("x", 0.0)
			var held := 0 if absf(x) < 0.3 else int(signf(x))
			if foe.can_parry():   # catches her in the act, which ends it
				f.invuln = 0
				d.strike(foe, SHADOW_HIT, -side if side != 0 else foe.facing, true, true)
				return
			elif foe.blocking and held == side:
				d.sound.emit("block")
				d.burst(Vector3(foe.pos.x + side * 0.4, foe.pos.y + 1.0, 0.4), Color(0.6, 0.8, 1), 6, 0.7)
			elif foe.pos.y > -0.5:
				d.strike(foe, SHADOW_HIT, -side if side != 0 else foe.facing, true)
			foe.tell = Fighter.NO_TELL
			if strikes == 4:
				f.pos = d.arena.nearest(f.pos, 0.0)
				f.grounded = f.supported()
				f.invuln = 0
				finish(28)

	func puff(at: Vector2) -> void:
		Fx.smoke(d, Vector3(at.x, at.y + 0.8, 0.5))

	func pose() -> String: return "punch"

	func cleanup() -> void:
		super.cleanup()
		foe.tell = Fighter.NO_TELL

	func bot(rng: RandomNumberGenerator, _level: int) -> Dictionary:
		return [{"x": 1.0}, {"x": -1.0}, {"y": 1.0}][rng.randi() % 3]

# Konqi: three windows open over the enemy, who can do nothing until they are closed.
class Popups extends Base:
	func run(_cmd: Dictionary) -> void:
		if foe.can_parry():
			d.parry(foe, f.facing, true)
			return
		if foe.invuln == 0 and foe.state != "ko":
			foe.locks = 3
			foe.lock_age = 0
			foe.lock_wait = 20
			d.sound.emit("error")
		else:
			d.sound.emit("fizzle")
		finish(8)

	func pose() -> String: return "summon"

# Kiki: a line leaves the spot where she started and always moves on, wherever it is steered.
# When it is done, everyone on it is cut.
class Cut extends Base:
	const SPEED := 9.0
	const LONGEST := 100
	var at := Vector2.ZERO
	var angle := 0.0
	var points := []

	func start() -> void:
		node = MeshInstance3D.new()
		d.add_child(node)
		at = f.pos + Vector2(f.facing * 0.5, 1.0)
		angle = 0.0 if f.facing > 0 else PI

	func run(cmd: Dictionary) -> void:
		var aim: Vector2 = cmd.get("aim", Vector2.ZERO)
		if aim.length() > 0.3:
			angle = rotate_toward(angle, Exact.angle(aim), 0.14)
		at += Vector2(Exact.cosine(angle), Exact.sine(angle)) * SPEED * Fighter.DT
		at = at.clamp(Vector2(-9, 0.1), Vector2(9, 6))
		points.append(at)
		Fx.stroke(node, points, 0.45, f.info.color)
		if t >= LONGEST or (t > 10 and press() in ["light", "heavy", "special"]):
			d.things.append({"kind": "line", "node": node, "owner": f, "points": points, "pos": points[points.size() / 2], "age": 0, "life": LINE_DELAY + 20})
			node = null
			finish(20)
		elif t <= 10:
			f.buffered = ""

	func pose() -> String: return "throw"

	func bot(_rng: RandomNumberGenerator, _level: int) -> Dictionary:
		var to := foe.pos + Vector2(0, 0.8) - at
		return {"aim": to.normalized(), "light": to.length() < 0.5}

# Suzanne: three random shapes that bounce around.
class Shapes extends Base:
	func run(_cmd: Dictionary) -> void:
		for i in 3:
			var r := f.rng
			d.add_thing("shape", Fx.shape(r.randi() % 5, f.info.color), {"owner": f, "pos": f.pos + Vector2(f.facing * 0.3 * i, 1.9), "life": 270, "done": false,
				"vel": Vector2(f.facing * r.randf_range(1.5, 7.0), r.randf_range(4, 9)), "spin": Vector3(r.randf_range(-6, 6), r.randf_range(-6, 6), r.randf_range(-6, 6))})
		d.sound.emit("throw")
		finish()

	func pose() -> String: return "summon"

# Wilber: a blob of paint drops on the enemy and covers their view.
class Spill extends Base:
	func run(_cmd: Dictionary) -> void:
		var color := Color.from_hsv(f.rng.randf(), 0.7, 0.9)
		d.add_thing("drip", Fx.ball(0.5, color), {"owner": f, "pos": Vector2(foe.pos.x, foe.pos.y + 4.5), "color": color, "age": 0, "life": 90})
		d.sound.emit("throw")
		finish()

	func pose() -> String: return "smash_wind"

# Puffy: the foe may only walk, block and use light attacks for a while.
class Pledge extends Base:
	func run(_cmd: Dictionary) -> void:
		if foe.can_parry():
			d.parry(foe, f.facing, true)
			return
		foe.pledge = PLEDGE_TIME
		foe.breaches = 0
		foe.pledge_rest = 20
		d.sound.emit("bell")
		finish(10)

	func pose() -> String: return "summon"

# eMule: peers run in from both ends of the floor the foe is on.
class Peers extends Base:
	const COUNT := 6
	var sent := 0

	func run(_cmd: Dictionary) -> void:
		if t % 11 == 1:
			var under := d.arena.floor_under(foe.pos.x, foe.pos.y)
			if under == null:
				under = d.arena.floor_under(d.arena.nearest(foe.pos).x, d.arena.nearest(foe.pos).y)
			var dir := 1 if sent % 2 == 0 else -1
			var x := under.left() if dir > 0 else under.right()
			if absf(x - foe.pos.x) < 2.0:   # always some time to see them coming
				x = foe.pos.x - dir * 2.0
			Ultimates.runner(d, f, "headbutt", 0.6, 7.5, PEER_HIT, 0.95, Vector2(x, under.top), dir)
			d.sound.emit("blink")
			sent += 1
			if sent == COUNT:
				finish(16)

	func pose() -> String: return "summon"

# Pidgin: messages appear around the foe and fly in one after the other.
class Unread extends Base:
	const TEXTS := ["hey", "you there?", "hello??", "ping", "brb", "lol", "??", "read this", "k", "afk?"]

	func run(_cmd: Dictionary) -> void:
		for i in 8:
			var angle := PI * (0.08 + 0.84 * i / 7.0)
			var text: String = TEXTS[f.rng.randi() % TEXTS.size()]
			d.add_thing("message", Fx.bubble(text, f.info.color), {"owner": f, "pos": foe.pos + Vector2(Exact.cosine(angle) * 3.2, 1.0 + Exact.sine(angle) * 2.6), "vel": Vector2.ZERO,
				"move": MESSAGE_HIT, "delay": 40 + ((i * 3) % 8) * 13, "life": 260})
		d.sound.emit("bell")
		finish(20)

	func pose() -> String: return "summon"

# ---- things they leave behind ----

static func runner(d: Duel, f: Fighter, pose: String, size: float, speed: float, move: Dictionary, tall: float, from := Vector2.INF, dir := 0) -> void:
	var rig := Rig.new()
	if dir == 0:
		dir = f.facing
		from = f.pos + Vector2(dir * 0.6, 0)
	d.add_thing("runner", rig, {"owner": f, "pos": from, "dir": dir, "speed": speed, "move": move, "tall": tall, "pose": pose, "life": 120})
	rig.setup(f.id)
	rig.scale = Vector3.ONE * size
	rig.rotation.y = dir * deg_to_rad(75)

static func step_thing(d: Duel, t: Dictionary, foe: Fighter) -> void:
	var fighting := d.phase == "fight"
	match t.kind:
		"runner":
			t.pos.x += t.dir * t.speed * Fighter.DT
			t.node.position = Vector3(t.pos.x, t.pos.y, 0)
			t.node.pose(t.pose, 0.3, d.clock, 1.0 if t.pose != "slide" else 0.0)
			var ground := d.arena.floor_under(t.pos.x, t.pos.y)
			if ground and t.pos.y - ground.top < 0.5 and t.get("drop", 0.0) <= 0.0:
				t.pos.y = ground.top
				t.drop = 0.0
			else:   # off the edge
				t.drop = t.get("drop", 0.0) - Fighter.GRAVITY * Fighter.DT
				t.pos.y += t.drop * Fighter.DT
			if t.pos.y < -7.0 or d.arena.floors.any(func(s): return s.on and s.kind != "thin" and s.over(t.pos.x) and t.pos.y < s.top - 0.35 and t.pos.y > s.top - s.thick):
				t.life = 0   # gone, or ran into a wall
			elif fighting and Rect2(t.pos.x - 0.4, t.pos.y, 0.8, t.tall).intersects(foe.hurtbox()):
				if d.strike(foe, t.move, t.dir) != "miss":
					t.life = 0
		"message":
			# Waits, then flies straight to where the foe is at that moment.
			t.delay -= 1
			if t.delay == 0:
				t.vel = (foe.pos + Vector2(0, 0.9) - t.pos).normalized() * 11.0
				d.sound.emit("throw")
			if t.delay <= 0:
				t.pos += t.vel * Fighter.DT
				if fighting and Rect2(t.pos - Vector2(0.25, 0.2), Vector2(0.5, 0.4)).intersects(foe.hurtbox()) and d.strike(foe, t.move, 1 if t.vel.x >= 0 else -1) != "miss":
					t.life = 0
				elif t.pos.length() > 16.0 or (t.vel.y < 0 and d.arena.landed(t.pos, 0.1)):
					t.life = 0
			t.node.position = Vector3(t.pos.x, t.pos.y + (sin(t.delay * 0.2) * 0.05 if t.delay > 0 else 0.0), 0.1)
			t.node.scale = Vector3.ONE * (1.25 if t.delay > 0 and t.delay < 10 else 1.0)
		"glyph":
			# Circles its owner until it is shot. Then it goes straight up, locks on and dives at the foe.
			# A parry makes it the other fighter's: faster, harder, and on its way back at once.
			t.age += 1
			if (t.age + t.beat) % 3 == 0:   # 20 new signs a second, not all at once
				t.node.text = Garbage.sign_of_noise()
			var goal := foe.pos + Vector2(0, 0.9)
			var deep := 0.2
			if t.held:
				t.life += 1   # waits as long as it takes
				if t.owner.state in ["hit", "dizzy", "ko"]:
					t.life = 0
					d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.owner.info.color, 6, 0.6)
				var angle: float = TAU * t.beat / Garbage.COUNT + t.age * 0.07
				t.pos = t.owner.pos + Vector2(Exact.cosine(angle) * 1.25, 1.0 - Exact.sine(angle) * 0.3)
				deep = Exact.sine(angle) * 0.8   # behind him and in front of him
			elif t.lock > 0:
				t.pos.y += (t.top - t.pos.y) * 0.22
				if t.lock > 1 or (not foe.hidden and foe.depth == 0.0):   # nobody to aim at: keep looking
					t.lock -= 1
				if t.lock <= GLYPH_LOCK:
					Fx.lock_on(t.node, Vector3(goal.x, goal.y, 0.6), 1.0 - t.lock / float(GLYPH_LOCK), t.owner.info.color)
				if t.lock == 0:
					t.vel = (goal - t.pos).normalized() * GLYPH_SPEED
					Fx.lock_off(t.node)
					d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.owner.info.color, 8, 0.8)
					d.sound.emit("whoosh")
			else:
				var want := angle_difference(Exact.angle(t.vel), Exact.angle(goal - t.pos))
				if absf(want) < PI / 2:   # once past the foe it does not turn around
					t.vel = Exact.turned(t.vel, clampf(want, -GLYPH_TURN, GLYPH_TURN))
				t.pos += t.vel * Fighter.DT
				if fighting and Rect2(t.pos - Vector2(0.25, 0.25), Vector2(0.5, 0.5)).intersects(foe.hurtbox()):
					match d.strike(foe, t.move, 1 if t.vel.x >= 0 else -1):
						"miss": pass
						"parry": return_glyph(d, t, foe)
						_: t.life = 0
				elif t.pos.length() > 16.0 or d.arena.landed(t.pos, 0.1, t.vel.y < 0):
					t.life = 0
					d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.owner.info.color, 6, 0.6)
			t.node.position = Vector3(t.pos.x, t.pos.y, deep)
			t.node.scale = Vector3.ONE * (0.75 if t.held else 1.0 + minf(t.returns * 0.08, 0.5))
			t.node.rotation.z = 0.0 if t.held else sin(t.age * 0.35) * 0.3
			if t.returns >= GLYPH_BURNS and t.life > 0:
				Fx.burn(t.node, t.vel, t.age, minf((t.returns - GLYPH_BURNS) / 6.0, 1.0))
		"line":
			t.age += 1
			if t.age == LINE_DELAY:
				Fx.stroke(t.node, t.points, 0.9, Color.WHITE)   # the cut: wide and white, then it fades
				d.sound.emit("break")
				var body := foe.hurtbox().grow(0.08)
				if fighting and t.points.any(func(p): return body.has_point(p)):
					d.strike(foe, LINE_HIT, 1 if foe.pos.x >= t.owner.pos.x else -1, true)
			elif t.age > LINE_DELAY:
				t.node.material_override.albedo_color.a = clampf(t.life / 20.0, 0, 1)
		"shape":
			const R := 0.28
			if t.life > 20:
				t.vel.y -= 18.0 * Fighter.DT
				t.pos += t.vel * Fighter.DT
				var ground := d.arena.landed(t.pos, R, t.vel.y <= 0.0)
				if ground:
					t.pos.y = ground.top + R
					t.vel = Vector2(t.vel.x * 0.88, absf(t.vel.y) * 0.78 if absf(t.vel.y) > 1.2 else 0.0)
				for o in d.things:
					if o.kind == "shape" and not is_same(o, t) and o.life > 20 and o.pos.distance_to(t.pos) < R * 2 and o.pos != t.pos:
						var n: Vector2 = (t.pos - o.pos).normalized()
						var along: float = (t.vel - o.vel).dot(n)
						if along < 0:   # equal weights swap their speed along the contact
							t.vel -= n * along
							o.vel += n * along
				t.node.rotation += t.spin * Fighter.DT * clampf(t.vel.length() / 4.0, 0, 1)
				if fighting and Rect2(t.pos - Vector2(R, R), Vector2(R, R) * 2).intersects(foe.hurtbox()):
					if d.strike(foe, SHAPE_HIT, 1 if t.vel.x >= 0 else -1) != "miss":
						t.life = 20
			t.node.position = Vector3(t.pos.x, t.pos.y, 0)
			t.node.material_override.albedo_color.a = clampf(t.life / 20.0, 0, 1)
		"drip":
			t.age += 1
			if t.age < 28:
				t.pos = Vector2(lerpf(t.pos.x, foe.pos.x, 0.12), foe.pos.y + 4.5)
			else:
				t.pos.y -= 13.0 * Fighter.DT
			t.node.position = Vector3(t.pos.x, t.pos.y, 0)
			var touch: bool = fighting and Rect2(t.pos - Vector2(0.5, 0.5), Vector2.ONE).intersects(foe.hurtbox())
			if touch or (t.age >= 28 and d.arena.landed(t.pos, 0.2)):
				t.life = 0
				d.burst(Vector3(t.pos.x, t.pos.y, 0.3), t.color, 24, 1.6)
				d.sound.emit("splash")
				if touch and d.strike(foe, PAINT_HIT, 1 if foe.pos.x >= t.owner.pos.x else -1) == "hit":
					foe.paint = PAINT_TIME
					foe.paint_color = t.color

static func remove_moves(d: Duel, f: Fighter, foe: Fighter) -> void:
	f.armed = 0
	for i in RF_COUNT:
		var left := REMOVABLE.filter(func(k): return k not in foe.removed)
		if "light" in foe.removed:   # one of the two stays, or there would be no fight
			left.erase("heavy")
		if "heavy" in foe.removed:
			left.erase("light")
		if left.is_empty():
			break
		var k: String = left[f.rng.randi() % left.size()]
		foe.removed.append(k)
		d.arena.line.emit("removed '%s'" % foe.move_name(k), Arena.RED)
	d.say(f, "REMOVED")
	d.sound.emit("break")
	d.shake = maxf(d.shake, 0.4)
	d.burst(Vector3(foe.pos.x, foe.pos.y + 1.0, 0.5), Color(1, 0.15, 0.1), 30, 2.0)

# Shoot the circling character that is closest to the foe.
static func shoot_glyph(d: Duel, f: Fighter) -> void:
	var goal := d.foe_of(f).pos + Vector2(0, 0.9)
	var best := {}
	for t in d.things:
		if t.kind == "glyph" and t.owner == f and t.held and t.life > 0 and (best.is_empty() or t.pos.distance_squared_to(goal) < best.pos.distance_squared_to(goal)):
			best = t
	if best.is_empty():
		return
	best.held = false
	best.lock = GLYPH_RISE + GLYPH_LOCK
	best.top = f.pos.y + GLYPH_HIGH
	for s in d.arena.floors:   # stays under a roof, or it would dive into that
		var under: float = s.top - (s.thick if s.kind == "block" else 0.7) - 0.3
		if s.on and s.over(best.pos.x) and under > best.pos.y:
			best.top = minf(best.top, under)
	d.sound.emit("throw")

# Frames until it reaches a fighter, or NO_GLYPH when it is on its way elsewhere.
static func glyph_time(t: Dictionary, f: Fighter) -> int:
	var way: Vector2 = f.pos + Vector2(0, 0.9) - t.pos
	if t.lock > 0:
		return t.lock + int(maxf(way.length() - 0.8, 0.0) / GLYPH_SPEED * 60.0)
	if way.dot(t.vel) <= 0.0:
		return Fighter.NO_GLYPH
	var side := maxf(absf(way.x) - Fighter.HALF_WIDTH - 0.25, 0.0) / maxf(absf(t.vel.x), 1.0)
	var down := maxf(absf(way.y) - 1.05, 0.0) / maxf(absf(t.vel.y), 1.0)
	return int(maxf(side, down) * 60.0)

# The one who parried it is its owner now. Each of these needs its own press: holding block does
# not parry the next one, or a rally would play itself.
static func return_glyph(d: Duel, t: Dictionary, who: Fighter) -> void:
	who.parry_left = 0
	who.parry_chain = false
	t.owner = who
	t.returns += 1
	t.life = 400
	t.move = t.move.duplicate()
	t.move.damage += GLYPH_GROWS
	var to := d.foe_of(who).pos + Vector2(0, 0.9)
	t.vel = (to - t.pos).normalized() * minf(t.vel.length() * GLYPH_FASTER, GLYPH_FASTEST)
	Fx.tint_glyph(t.node, who.info.color)
	if t.returns > 1:
		d.say(who, "RALLY %d" % t.returns)
