class_name Fighter
extends Node3D
# Fixed-step fighter logic. step() advances exactly one 60 Hz frame from a command
# dictionary, so players, the CPU and the tests all drive it in the same way.

signal act(fighter, move)
signal cue(sound)

const DT := 1.0 / 60.0
const GRAVITY := 30.0
const MAX_HP := 100
const MAX_GUARD := 60.0
const PARRY_WINDOW := 8         # frames after pressing block in which a hit is parried
const PARRY_REST := 20          # pressing block again sooner than this opens no new window
const PARRY_CHAIN := 50         # after a parried projectile, holding block parries what follows within this
const PARRY_STUN := 45
const PARRY_DAMAGE := 6
const EVADE_TIME := 600         # frames the evade bar needs to fill
const BUFFER := 7
const HALF_WIDTH := 0.42
const STAGE_HALF := 6.5
const STAGE_THICK := 1.6
const DASH_FRAMES := 14
const MAX_METER := 100.0
const NO_TELL := 9
const NO_GLYPH := 999
const SHOOT := {"pose": "throw", "startup": 3, "active": 1, "recovery": 12, "act": "glyph"}
const HISTORY := 150            # frames that Undo can go back
const UNDO_HEAL := 25

var id := ""
var info: Dictionary
var rig := Rig.new()
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var facing := 1
var hp := MAX_HP
var guard := MAX_GUARD
var state := "free"   # free, attack, ult, dash, hit, blockstun, dizzy, ko, win
var frame := 0
var stun := 0
var move := {}
var has_hit := false
var connected := false
var grounded := true
var air_jump := true
var blocking := false
var block_held := false
var since_block := 99
var parry_left := 0
var parry_chain := false        # the window is only open for as long as block stays held
var perfect := false            # training dummy: parries everything it could have parried
var invuln := 0
var cooldown := 0
var dash_wait := 0
var dash_dir := 1
var slowed := 0
var combo := 0          # hits taken in the current combo
var buffered := ""
var buffer_age := 0
var buffered_y := 0.0   # up or down held with that button
var buffered_x := 0.0
var since_jump := 99
var flash_color := Color.WHITE   # only for show
var tint := Color(1, 1, 1, 0)   # covers the whole model: the training dummy's combo colour
var evade := EVADE_TIME # full: dash gets out of a stun
var charges := 0        # uses of the skill left before landing
var aim := Vector2.RIGHT
var marker := Vector2.INF   # own ball or clone waiting on the map, for the CPU
var extra := {}         # launcher, sweep and air attacks
var root := 0           # frames of sudo left
var meter := 0.0        # full: the special button does the ultimate. Kept between rounds
var ult: Ultimates.Base
var ult_pick := 0       # which ultimate, for fighters with a choice
var hidden := false
var depth := 0.0        # behind the stage when negative: Xue inside TTY3
var locks := 0          # popup windows that must be closed before acting
var lock_wait := 0
var lock_age := 0
var lock_press := false
var pledge := 0         # frames left in which most moves are violations
var pledge_rest := 0
var breaches := 0
var paint := 0          # frames left with paint in this player's view
var paint_color := Color.WHITE
var tell := NO_TELL     # side of Xue's coming strike, for the CPU
var incoming := false   # something is flying at this fighter, for the CPU
var orbit := 0          # characters circling this fighter: the special button shoots one
var glyph_in := NO_GLYPH   # frames until a character missile arrives, for the CPU
var past := []
var arena: Arena
var floor: Arena.Floor  # the one stood on last
var dropping := 0       # frames left of falling through thin platforms
var clock := 0.0
var rng := RandomNumberGenerator.new()

func setup(fighter_id: String) -> void:
	id = fighter_id
	info = Roster.DATA[id]
	extra = Roster.common(info)
	add_child(rig)
	rig.setup(id)

func reset(x: float, face: int) -> void:
	pos = arena.drop_spot(x)
	floor = arena.floor_under(x)
	vel = Vector2.ZERO
	facing = face
	hp = MAX_HP
	guard = MAX_GUARD
	air_jump = true
	grounded = true
	blocking = false
	invuln = 0
	cooldown = 0
	dash_wait = 0
	slowed = 0
	combo = 0
	buffered = ""
	past.clear()
	dropping = 0
	hidden = false
	depth = 0.0
	locks = 0
	parry_left = 0
	pledge = 0
	evade = EVADE_TIME
	root = 0
	paint = 0
	tell = NO_TELL
	refill()
	enter("free")

func refill() -> void:
	charges = info.get("skill", {}).get("charges", 0)

func enter(s: String) -> void:
	state = s
	frame = 0

func hurtbox() -> Rect2:
	var tall := 0.8 if state == "attack" and move.get("ducks", false) else 1.6
	return Rect2(pos.x - HALF_WIDTH, pos.y, HALF_WIDTH * 2, tall)

func is_active() -> bool:
	return state == "attack" and frame > move.startup and frame <= move.startup + move.active

func hitbox() -> Rect2:
	if has_hit or not is_active() or not move.has("box"):
		return Rect2()
	var b: Rect2 = move.box
	var x := pos.x + b.position.x if facing > 0 else pos.x - b.position.x - b.size.x
	return Rect2(x, pos.y + b.position.y, b.size.x, b.size.y)

func remember(cmd: Dictionary) -> void:
	if locks > 0:
		lock_press = lock_press or cmd.get("light", false)
		return
	for k in ["jump", "light", "heavy", "special", "normal", "dash"]:
		if cmd.get(k, false):
			buffered = k
			buffer_age = 0
			buffered_y = cmd.get("y", 0.0)
			buffered_x = cmd.get("x", 0.0)

func face(foe: Fighter) -> void:
	if absf(foe.pos.x - pos.x) > 0.1:
		facing = 1 if foe.pos.x > pos.x else -1

func step(cmd: Dictionary, foe: Fighter) -> void:
	frame += 1
	clock += DT
	invuln = maxi(invuln - 1, 0)
	cooldown = maxi(cooldown - 1, 0)
	dash_wait = maxi(dash_wait - 1, 0)
	slowed = maxi(slowed - 1, 0)
	buffer_age += 1
	since_jump += 1
	root = maxi(root - 1, 0)
	evade = mini(evade + 1, EVADE_TIME)
	remember(cmd)
	paint = maxi(paint - 1, 0)
	if locks > 0:
		run_locks()
		cmd = {}
	if pledge > 0:
		watch_pledge(cmd)
	watch_block(cmd)
	if buffer_age > BUFFER:
		buffered = ""
	if id == "wilber" and state != "ko":
		past.append([pos, hp])
		if past.size() > HISTORY:
			past.pop_front()
	var x: float = cmd.get("x", 0.0)
	if can_evade() and buffered == "dash":
		run_evade(x, foe)
	blocking = false
	if state != "hit":
		combo = 0
	if state not in ["blockstun", "dizzy"]:
		guard = minf(guard + 0.12, MAX_GUARD)
	match state:
		"free":
			if grounded:
				refill()
			if grounded or info.has("turns"):
				face(foe)
			blocking = grounded and cmd.get("block", false)
			var want: float = 0.0 if blocking else x * info.speed * (0.45 if slowed > 0 else 1.0)
			vel.x = move_toward(vel.x, want, (70.0 if grounded else 28.0) * DT)
			if not blocking or buffered == "dash":
				start_action(x, cmd.get("y", 0.0))
		"attack":
			run_attack(x)
		"ult":
			ult.step(cmd)
		"dash":
			vel.x = dash_dir * 12.0
			if frame >= DASH_FRAMES:
				vel.x = dash_dir * 3.0
				enter("free")
		"hit", "blockstun", "dizzy":
			blocking = state == "blockstun"
			if grounded:
				vel.x = move_toward(vel.x, 0, 18.0 * DT)
			# After a launch, wait for the landing.
			if frame >= stun and (grounded or frame > stun + 20):
				if state == "dizzy" and guard == 0:
					guard = MAX_GUARD
				enter("free")
		_:
			if grounded:
				vel.x = move_toward(vel.x, 0, 18.0 * DT)
	physics()

func can_evade() -> bool:
	return state in ["hit", "dizzy"] and evade >= EVADE_TIME and locks == 0

# Break out of a stun: away from the foe, or where the stick points, and untouchable for a moment.
func run_evade(x: float, foe: Fighter) -> void:
	evade = 0
	buffered = ""
	invuln = 26
	if guard == 0:
		guard = MAX_GUARD
	dash_dir = int(signf(x)) if absf(x) > 0.3 else (1 if pos.x >= foe.pos.x else -1)
	dash_wait = 45
	if grounded:
		enter("dash")
	else:
		air_jump = true
		vel = Vector2(dash_dir * 6.5, 8.0)
		enter("free")
	act.emit(self, {"act": "evade"})

# Under Puffy's pledge only walking, blocking and light attacks are allowed. In the air
# anything goes, so nobody falls to their death because of it.
func watch_pledge(cmd: Dictionary) -> void:
	pledge -= 1
	pledge_rest = maxi(pledge_rest - 1, 0)
	if state != "free" or not grounded or not ["jump", "heavy", "special", "normal", "dash"].any(func(k): return cmd.get(k, false)):
		return
	buffered = ""
	if pledge_rest == 0:
		pledge_rest = 50
		breaches += 1
		if breaches >= Ultimates.BREACHES:
			pledge = 0
		act.emit(self, {"act": "breach"})

# A fresh press of block opens the parry window. The CPU sends no_parry when it should only block.
func watch_block(cmd: Dictionary) -> void:
	parry_left = maxi(parry_left - 1, 0)
	since_block += 1
	var down: bool = cmd.get("block", false)
	if down and not block_held:
		if since_block > PARRY_REST and not cmd.get("no_parry", false):
			parry_left = maxi(parry_left, PARRY_WINDOW)
		since_block = 0
	elif not down and parry_chain:
		parry_left = 0
	if parry_left == 0:
		parry_chain = false
	block_held = down

# With the right timing anything can be parried, from any side, even what cannot be blocked.
func can_parry() -> bool:
	return invuln == 0 and (parry_left > 0 and blocking or perfect and grounded and state in ["free", "blockstun"])

func parry(direct: bool) -> void:
	parry_left = PARRY_WINDOW if direct else PARRY_CHAIN
	parry_chain = true
	since_block = PARRY_REST + 1   # no waiting before the next try
	vel.x = 0
	meter = minf(meter + (10.0 if direct else 3.0), MAX_METER)
	enter("free")

# This fighter's attack was parried: hurt a little and stunned.
func parried(dir: int) -> void:
	if invuln > 0:
		return
	hp = maxi(hp - PARRY_DAMAGE, 0)
	vel = Vector2(dir * 2.5, 0)
	stun = PARRY_STUN
	buffered = ""
	rig.flash = 0.8
	enter("ko" if hp == 0 else "dizzy")

# Each press closes one window, but not faster than one every 12 frames.
func run_locks() -> void:
	buffered = ""
	lock_wait = maxi(lock_wait - 1, 0)
	lock_age += 1
	if (lock_press and lock_wait == 0) or lock_age > 300:
		locks -= 1
		lock_wait = 12
		cue.emit("back")
	lock_press = false

func start_action(x: float, y := 0.0) -> void:
	match buffered:
		"":
			return
		"jump":
			if y < -0.5 and grounded and floor and floor.kind == "thin":
				dropping = 12
				grounded = false
				buffered = ""
			elif grounded or air_jump:
				air_jump = grounded
				grounded = false
				vel.y = info.jump * (0.7 if slowed > 0 else 1.0)
				since_jump = 0
				buffered = ""
				cue.emit("jump")
		"dash":
			if dash_wait == 0 and grounded:
				dash_dir = int(signf(x)) if absf(x) > 0.3 else facing
				dash_wait = 45
				invuln = maxi(invuln, 9)
				buffered = ""
				enter("dash")
				cue.emit("whoosh")
		_:
			start_move(buffered)

# "special" shoots what circles the fighter, or is the ultimate when the meter is full; "normal" is always the normal special.
func start_move(k: String) -> void:
	if k == "special" and orbit > 0:
		buffered = ""
		move = SHOOT
		has_hit = false
		connected = false
		enter("attack")
		return
	if k in ["special", "normal"]:
		if k == "special" and meter >= MAX_METER and grounded:
			meter = 0
			buffered = ""
			enter("ult")
			cue.emit("bell")
			act.emit(self, {"act": "ult"})
			return
		if cooldown > 0:
			return
		cooldown = info.special.cooldown
		k = "special"
	buffered = ""
	move = pick(k)
	has_hit = false
	connected = false
	enter("attack")
	cue.emit("whoosh")

# The version of an attack for the direction held, or for being in the air.
func pick(k: String) -> Dictionary:
	if k not in ["light", "heavy"]:
		return info[k]
	if k == "heavy" and info.has("skill") and info.skill.has("aimed") and skill_ready():
		return info.skill
	# On a keyboard up is also jump: a heavy right after takes the jump back.
	if k == "heavy" and buffered_y > 0.5 and not grounded and since_jump < 6 and floor and floor.on and pos.y - floor.top < 1.3:
		pos.y = floor.top
		vel = Vector2.ZERO
		grounded = true
		air_jump = true
	if k == "heavy" and info.has("skill") and not info.skill.has("aimed") and (not grounded or absf(buffered_y) <= 0.5) and skill_ready():
		return info.skill
	if not grounded:
		return extra["air_" + k]
	if k == "heavy" and absf(buffered_y) > 0.5:
		return extra.launcher if buffered_y > 0 else extra.sweep
	return info[k]

# Takes one charge, if this skill has any.
func skill_ready() -> bool:
	var stick := Vector2(buffered_x, buffered_y)
	aim = stick.normalized() if stick.length() > 0.4 else Vector2(facing, 1.0 if info.skill.pose == "flap" else 0.0).normalized()
	if grounded and aim.y < 0.0:   # not into the floor
		aim = Vector2(signf(aim.x) if absf(aim.x) > 0.3 else float(facing), 0)
	if not info.skill.has("charges"):
		return true
	charges -= 1
	return charges >= 0

# The moving part of Tux's, Xue's and Pidgin's skills. Returns true if the move is over.
func run_skill() -> bool:
	if move.has("hop"):
		if connected:   # bounce off
			vel = Vector2(facing * 2.5, 10.0)
			grounded = false
			air_jump = true
			enter("free")
			return true
		if frame == move.startup:
			vel = Vector2(facing * 6.0, -12.0) if not grounded else Vector2(facing * move.hop.x, move.hop.y)
			grounded = false
		elif grounded and is_active():   # missed
			frame = move.startup + move.active
			vel.x = 0
	if move.has("fly"):
		if frame == move.startup:
			vel = aim * move.fly
			if aim.y > 0.1:
				grounded = false
			if move.has("through") and absf(aim.x) > 0.3:
				facing = int(signf(aim.x))
			cue.emit("whoosh")
		elif move.has("through"):
			if connected and charges == 0:
				charges = 1
			if is_active():
				vel = aim * move.fly
				if grounded:
					vel.y = 0
			elif frame == move.startup + move.active + 1:
				vel *= 0.25
	return false

func run_attack(_x: float) -> void:
	if move.has("air") and grounded:
		enter("free")
		return
	if connected and move.has("jump_cancel") and buffered == "jump":
		enter("free")
		start_action(0.0)
		return
	var travel: float = move.get("travel", 0.0)
	if travel > 0.0 and is_active():
		vel.x = facing * travel if not connected else facing * 3.0
	elif grounded:
		vel.x = move_toward(vel.x, 0, 28.0 * DT)
	if run_skill():
		return
	if frame == move.startup:
		if move.has("lunge") and grounded:
			vel.x = facing * move.lunge
		if move.has("act") or move.has("fire"):
			act.emit(self, move)
			if state != "attack":
				return
	if move.has("rehit") and is_active() and (frame - move.startup) % int(move.rehit) == 0:
		has_hit = false
	# A move that lands can be cancelled into a stronger one: light > heavy > special.
	if connected and buffered in ["light", "heavy", "special", "normal"] and move.has("tier"):
		var tier: int = {"light": 1, "heavy": 2, "special": 3, "normal": 3}[buffered]
		if tier > move.tier or (buffered == "light" and move.tier == 1 and frame > move.startup + move.active + 3):
			start_move(buffered)
			return
	if frame >= move.startup + move.active + move.recovery:
		enter("free")

func fizzle() -> void:
	cue.emit("fizzle")
	move = {"pose": "dizzy", "startup": 1, "active": 1, "recovery": 24}
	enter("attack")

func supported() -> bool:
	for s in arena.floors:
		if s.on and pos.y == s.top and s.over(pos.x, 0.2) and not (s.kind == "thin" and dropping > 0):
			floor = s
			return true
	return false

func land(s: Arena.Floor) -> void:
	pos.y = s.top
	vel.y = 0
	if not grounded:
		cue.emit("land")
	grounded = true
	air_jump = true
	floor = s

func collide(s: Arena.Floor, was: Vector2) -> void:
	var from_above := was.y >= s.top and vel.y <= 0.0 and s.over(pos.x, 0.2)
	if s.kind == "thin":
		if from_above and dropping == 0:
			land(s)
		return
	var off := pos.x - s.mid()
	var inside := s.wide() / 2 + HALF_WIDTH - absf(off)
	if s.kind == "block":
		if inside <= 0.0 or pos.y < s.top - s.thick - 0.5:
			return
		if from_above or inside > 0.7:
			land(s)   # landed on it, or teleported into it
		else:
			pos.x += inside if off >= 0 else -inside
			vel.x = 0
	elif from_above:
		land(s)
	elif pos.y > s.top - s.thick - 1.6 and inside > 0.0 and absf(was.x - s.mid()) >= s.wide() / 2 + 0.2:
		pos.x += inside if off >= 0 else -inside   # solid sides
		vel.x = 0

func physics() -> void:
	dropping = maxi(dropping - 1, 0)
	if depth != 0.0:
		return   # her ultimate moves her
	var was := pos
	if not grounded:
		var light: float = info.get("gravity", 1.0) if state in ["free", "attack"] else 1.0
		vel.y = maxf(vel.y - GRAVITY * light * DT, -18.0 if light == 1.0 else -8.0)
	pos += vel * DT
	for s in arena.floors:
		if s.on and pos.y < s.top:
			collide(s, was)
	if grounded and not supported():
		grounded = false

# Returns "miss", "block", "break" or "hit".
func take(m: Dictionary, dir: int) -> String:
	if invuln > 0 or state in ["ko", "win"]:
		return "miss"
	if blocking and facing == -dir:
		guard -= m.get("guard", m.damage)
		vel.x = dir * m.push.x * 0.7
		if guard <= 0:
			guard = 0
			stun = 70
			buffered = ""
			enter("dizzy")
			return "break"
		hp = maxi(hp - maxi(1, m.damage / 6), 1)   # chip damage never kills
		stun = m.stun / 2
		enter("blockstun")
		return "block"
	# Later hits of a combo do less, so nothing goes on forever.
	hp = maxi(hp - maxi(1, roundi(m.damage * Exact.power(0.85, combo) * info.get("frail", 1.0))), 0)
	combo += 1
	buffered = ""   # an evade has to be pressed after the hit
	if root > 0 and hp > 0:   # sudo: hurt, but not moved
		rig.flash = 0.8
		return "hit"
	var push: Vector2 = m.push * info.get("weight", 1.0)
	if state == "ult":
		push = Vector2(maxf(push.x, 3.0), maxf(push.y, 2.5)) * 2.0   # the price of a failed ultimate
	vel = Vector2(dir * push.x, push.y)
	if push.y > 0:
		grounded = false
	stun = m.stun
	rig.flash = 0.8
	enter("ko" if hp == 0 else "hit")
	return "hit"

# Light the model up right away: draw() is not called while a hit freezes the fight.
func glow(color: Color) -> void:
	flash_color = color
	rig.flash = 0.75
	rig.overlay.albedo_color = Color(color, rig.flash)

# Wilber's special. Returns where he was before.
func undo() -> Vector2:
	var from := pos
	if not past.is_empty():
		pos = past[0][0]
		hp = clampi(past[0][1], hp, hp + UNDO_HEAL)
		vel = Vector2.ZERO
		grounded = supported()
		past.clear()
		invuln = 20
	return from

func respawn(damage: int) -> void:
	hp = maxi(hp - damage, 0)
	pos = arena.drop_spot(0.0) + Vector2(0, 5)
	vel = Vector2.ZERO
	grounded = false
	air_jump = true
	invuln = 90
	past.clear()
	enter("free" if hp > 0 else "ko")

func draw() -> void:
	position = Vector3(pos.x, pos.y, depth)
	if rig.flash <= 0.0:
		flash_color = Color.WHITE
	# Turn a little towards the camera so faces stay readable.
	rig.rotation.y = lerp_angle(rig.rotation.y, facing * deg_to_rad(66), 0.3)
	rig.visible = not hidden and (invuln < 10 or (invuln / 4) % 2 == 0)
	var p := "idle"
	var speed := 0.25
	match state:
		"free":
			p = "block" if blocking else ("idle" if grounded else "air")
		"attack":
			if frame < move.startup:
				p = move.pose + "_wind"
				speed = 0.35
				if not Rig.POSES.has(p):
					p = "cast_wind" if move.pose != "dizzy" else "dizzy"
			elif frame <= move.startup + move.active + 6 or not move.has("damage"):
				p = move.pose
				speed = 0.6
		"ult":
			if ult:
				p = ult.pose()
		"dash":
			p = "dash"
			speed = 0.5
		"hit":
			p = "hit"
			speed = 0.5
		"blockstun":
			p = "block"
		"dizzy", "ko", "win":
			p = state
			speed = 0.15
	rig.overlay.albedo_color = Color(paint_color if paint > 0 else flash_color, 0)
	if paint > 0:
		rig.flash = maxf(rig.flash, 0.6 * clampf(paint / 30.0, 0, 1))
	var walk := clampf((vel.length() if depth != 0.0 else absf(vel.x)) / info.speed, 0, 1) if (state == "free" and grounded) or depth != 0.0 else 0.0
	rig.pose(p, speed, clock, walk)
	if tint.a > 0.0:
		var lit := rig.flash if paint == 0 else 0.0   # a new hit shows through the combo colour
		rig.overlay.albedo_color = tint.lerp(Color(flash_color, 0.85), lit)
