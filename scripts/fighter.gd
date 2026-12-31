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
const PAPER_GRAVITY := 0.72
const STEER := 0.14           # how fast the paper plane turns by hand
const STEER_FROM := 0.6       # and how far the stick has to be pushed for it
const PAPER_PUSH := 1.3
const PAPER_FPS := 12
const NO_TELL := 9
const BUDDY := 0.42           # its size
const POGO_UP := 17.0         # as high as a normal jump, but quicker
const POGO_JUMP := 4          # frames until Tux leaves the ground
const NICE_MOST := 60         # frames of holding for nice -20
const NO_GLYPH := 999
const BREATH_REHIT := 8
const PLASMA_AT := 60         # frames of fire until it turns blue
const PLASMA := {"damage": 7, "stun": 18, "breath": 3.2}
const PLASMA_REHIT := 12
const TOO_HOT := 125          # and until he overheats
const HOT_STUN := 55
const WALLET_KEYS := ["light", "heavy", "jump", "special", "dash"]
const WALLET_LONG := 3        # how often its button has to be pressed
const TAR := {"pose": "summon", "startup": 8, "active": 1, "recovery": 14, "act": "tar"}
const SHOOT := {"pose": "throw", "startup": 3, "active": 1, "recovery": 12, "act": "glyph"}
const REDO_TIME := 192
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
var root_ready := false # has not used the ultimate that comes with it
var armed := 0          # frames left in which Tux's next hit removes moves
var rolled := 0         # frames left rolled up by Xue: flat, can only walk and jump
var pounce := 0         # frames left in which Pidgin answers every attack before it lands
var pounce_rest := 0
var queued := 0         # frames left in which this player's buttons go into eMule's queue
var queue := []         # [when it comes out, button, x, y]
var queue_clock := 0
var queue_block := []   # block, as it was held over the last second
var crashed := 0        # frames left frozen by DrKonqi. A hit ends it early
var multi := 0          # frames left in which Kiki paints everything six times
var held := 0           # moved around by Suzanne while above 0
var use := ""           # Larry's USE flag, and whether it is a + or a -
var use_on := true
var use_left := 0
var leapt := false      # this pogo began on the ground
var stomping := false   # in the air after a stomp: landing on a head is the next one
var spam := false       # the button of the pogo has been held since it began
var bounced := 0        # frames in the air after that in which the small Tux still waits below, only for show
var buddy: Rig          # that one
var buddy_at := Vector2.ZERO
var turned_by := 0.0
var squash_by := 0.0    # how fast Tux is being squashed or stretched
var stood := true
var sent_at := -1       # the last of them that sent something back
var swings := 0         # attacks started, so that each copy hits once for each
var fork_left := 0      # frames until the OOM killer comes for the small Tuxes
var steps := []         # what Tux did lately, for them to copy
var stick_y := 0.0
var breath_aim := 0.0   # up or down, in radians
var wallet := 0         # frames left in which KWallet guards this player's strong moves
var asking := ""        # the move it wants a password for right now
var password := []
var typed := 0          # how much of it is right so far
var mistyped := 0       # frames since, only for show
var paid_x := 0.0
var paid_y := 0.0
var hue := 0            # Kiki's next paint, see Skills.PAINTS
var sticky := 0         # standing in yellow: no jumping
var boards := []        # her flat strokes, floors only for her
var drawn := false      # one of them was made in the air since she last stood on something real
var rigid := 0          # Suzanne's Rigid body: bounces for so long, how often since they last stood, what the last one costs
var bounces := 0
var thud := 0
var cubed := Vector2.INF   # the middle of the own default cube while it stands
var marked := false     # only for show: Suzanne is about to hit them
var missing := false    # and her own textures are gone
var alpha := 0          # Wilber's Color to alpha: frames left, and how long a hit still shows him
var glimpse := 0
var alone := false      # the only one who looks at this screen
var redo_left := 0      # frames left to take an Undo back, and to where
var redo_to := Vector2.ZERO
var cropped := false    # lost the match: stands still, and is cut out of the picture
var filter: MeshInstance3D   # only for show: the last filter on them, 0 blur, 1 smudge, 2 invert, 3 a selection
var filter_kind := 0
var filter_left := 0
var filter_side := 1.0
var eraser: Node3D
var buried := 0         # Puffy's tunnel: frames below the floor
var ball_rest := 0      # until the ball can hit again
var desk := false       # Convergence: as big as on a monitor, see Yumi
var ota := 0            # how far the update is, in frames, 0: none
var renewed := 0        # updated: faster and stronger
var looped := 0         # stuck in a bootloop
var ascii: Ascii        # what is left of Gnu
var fell := false       # Tux hit the floor, only for show
var falls := 0.0        # only for show
var brick_at := 0.0
var said := 0           # Pidgin: which of the three lights is next, and for how long
var said_left := 0
var chosen := 0         # the stick when the special began: 1 up, -1 down
var shaken := 0         # nudged, only for show
var have := 0           # eMule: which of the 9 parts are there, one bit each. See Files
var got_at := 0         # only for show: one came, or was lost
var lost_at := 0
var shared := 0         # frames left in which this fighter loses half of what eMule loses
var school := 0         # Hackathon: frames left in which more fish set off
var fish := 0           # what comes swimming at this fighter right now, see Duel.step_things
var broke := ""         # what broke the pledge last
var spikes: Node3D
var mound: Node3D
var roll := 0.0
var stolen := 0         # Xue got behind them: they only turn around when they walk that way
var lurk := 0           # frames Xue has been waiting behind them
var behind := false     # the last blink ended behind them
var side := 0           # on which side of the foe
var leaned := 0         # how long the stick has been pointing the same way, and what it was for the last button
var lean_way := 0
var buffered_lean := 0
var small := 0          # only for show: minimized or shaded
var small_as := Vector3.ONE
var after := []         # only for show: what is left behind of a dash
var brush: Node3D
var grown := 1.0
var swiped := 0         # the last swing with a trail of paint
var echo_left := 0      # Onion skin: frames left, what she did lately, the last swing of the ghost that hit
var tape := []
var echo_hit := 0
var ghost: Rig
var ghost_brush: Node3D
var ghost_swiped := 0
var inked := 0          # these too are only for show
var filled := 0
var fill_color := Color.WHITE
var wobble := 0         # these are only for show: hit by one of KWin's effects
var lamp := 0
var smoking := 0
var unmade := 0         # crashed for good, into zeros and ones
var belly: Sprite3D
var poise := 0          # hits that Gnu's headbutt still goes through
var tools := 0          # his programs lying around
var lent := ""          # whose special he uses, and for how many frames
var lent_left := 0
var built := 0          # how long the package he is compiling has been building
var hold := false       # the special button is down
var foe_at := Vector2.ZERO
var steering := Vector2.ZERO   # the right stick, for the paper plane
var flat := false       # a cardboard figure in Larry's paper world
var spin := 0.0         # turning around like a card, only for show
var looked := 1
var beat := -1          # of the 12 a second that are drawn in the paper world
var shown := ""         # the pose drawn last
var removed := []       # this fighter's moves that are gone, see Ultimates.REMOVABLE
var used := ""          # the last attack, and how it was done: Ferris can borrow it
var used_move := {}
var moved := ""         # and this one he has right now
var loan := ""          # Ferris: which one, from whom, and how long it lives
var loan_move := {}
var loan_from := ""
var loan_left := 0
var panicking := false  # only for show
var crab := 0           # frames left rewritten in Rust
var shell: Rig          # and what that looks like
var stuck := 0          # Geeko: frames left on the foe, how far they have peeled him off, until the next lick
var peel := 0
var lick_wait := 0
var snap_left := 0      # his snapshot: frames until he goes back there, and the place
var snap_pos := Vector2.ZERO
var lawless := 0        # frames left inside of unsafe
var race := 0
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
var mangled := 0        # frames left with Gnu's version of this player's config
var remap := {}         # what each button does during that
var paint := 0          # frames left with paint in this player's view
var paint_color := Color.WHITE
var tell := NO_TELL     # side of Xue's coming strike, for the CPU
var incoming := false   # something is flying at this fighter, for the CPU
var orbit := 0          # characters circling this fighter: the special button shoots one
var glyph_in := NO_GLYPH   # frames until a character missile arrives, for the CPU
var past := []
var arena: Arena
var floor: Arena.Floor  # the one stood on last
var ending := ""        # what became of whoever was knocked out in the paper world
var dumped := false     # turned into a core dump: nothing is left of them
var flung := false      # lost the match: flies off the map, through everything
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
	flung = false
	dumped = false
	ending = ""
	hidden = false
	depth = 0.0
	locks = 0
	parry_left = 0
	pledge = 0
	mangled = 0
	evade = EVADE_TIME
	root = 0
	root_ready = false
	armed = 0
	removed.clear()
	used = ""
	moved = ""
	loan = ""
	loan_left = 0
	panicking = false
	crab = 0
	lawless = 0
	race = 0
	stuck = 0
	peel = 0
	snap_left = 0
	rolled = 0
	crashed = 0
	multi = 0
	held = 0
	pounce = 0
	pounce_rest = 0
	use_left = 0
	poise = 0
	wallet = 0
	asking = ""
	sticky = 0
	hue = 0
	boards.clear()
	drawn = false
	echo_left = 0
	tape.clear()
	rigid = 0
	bounces = 0
	thud = 0
	missing = false
	alpha = 0
	glimpse = 0
	redo_left = 0
	cropped = false
	stolen = 0
	buried = 0
	ball_rest = 0
	school = 0
	have = 0
	fell = false
	desk = false
	ota = 0
	renewed = 0
	looped = 0
	said = 0
	said_left = 0
	chosen = 0
	shaken = 0
	shared = 0
	got_at = 0
	lost_at = 0
	fish = 0
	lurk = 0
	side = 0
	behind = false
	small = 0
	filter_left = 0
	inked = 0
	filled = 0
	wobble = 0
	lamp = 0
	smoking = 0
	unmade = 0
	tools = 0
	lent_left = 0
	built = 0
	stomping = false
	spam = false
	fork_left = 0
	steps.clear()
	queued = 0
	queue.clear()
	queue_block.clear()
	paint = 0
	tell = NO_TELL
	refill()
	enter("free")

# Training: every bar but the health full, and sudo.
func fill_up() -> void:
	guard = MAX_GUARD
	evade = EVADE_TIME
	meter = MAX_METER
	cooldown = 0
	have = Files.ALL if id == "emule" else 0
	refill()
	root = Duel.SUDO_TIME
	root_ready = true

func refill() -> void:
	charges = info.get("skill", {}).get("charges", 0)

func enter(s: String) -> void:
	state = s
	frame = 0

func hurtbox() -> Rect2:
	if rolled > 0:
		return Rect2(pos.x - HALF_WIDTH, pos.y, HALF_WIDTH * 2, 0.65)
	if crab > 0:
		return Rect2(pos.x - HALF_WIDTH * 0.85, pos.y, HALF_WIDTH * 1.7, 0.95)
	var tall := 0.8 if state == "attack" and move.get("ducks", false) else 1.6
	var half := HALF_WIDTH * bulk()
	return Rect2(pos.x - half, pos.y, half * 2, tall * bulk())

func bulk() -> float:
	return Yumi.DESK if desk and crab == 0 else 1.0

# What all of their damage is multiplied with.
func power() -> float:
	return (Yumi.DESK_HITS if desk else 1.0) * (Yumi.NEW_HITS if renewed > 0 else 1.0)

func is_active() -> bool:
	return state == "attack" and frame > move.startup and frame <= move.startup + move.active

func hitbox() -> Rect2:
	if has_hit or not is_active() or not move.has("box"):
		return Rect2()
	var b: Rect2 = move.box
	if desk:
		b = Rect2(b.position * bulk(), b.size * bulk())
	var x := pos.x + b.position.x if facing > 0 else pos.x - b.position.x - b.size.x
	var out := Rect2(x, pos.y + b.position.y, b.size.x, b.size.y)
	if move.has("pinball"):
		out = out.grow_individual(big() * 0.4, 0, big() * 0.4, big() * 0.8)
	if move.has("reels"):   # it shoots out
		out = Geeko.licked(self, out)
	if move.has("breath"):
		var ray := breath()
		out = Rect2(ray[0], Vector2.ZERO).expand(ray[0] + ray[1] * move.breath).grow(0.42)
	return out

# Where the fire starts, and which way it goes.
func breath() -> Array:
	return [pos + Vector2(facing * 0.7, 0.95), Vector2(facing * Exact.cosine(breath_aim), Exact.sine(breath_aim))]

# Does the current attack touch that?
func reaches(r: Rect2) -> bool:
	var h := hitbox()
	if not h.has_area() or not h.intersects(r):
		return false
	if not move.has("breath"):
		return true
	var ray := breath()
	for n in 8:   # fire is a line, not a box
		if Rect2(ray[0] + ray[1] * move.breath * n / 7.0, Vector2.ZERO).grow(0.42).intersects(r):
			return true
	return false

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
			buffered_lean = leaned

func face(foe: Fighter) -> void:
	if absf(foe.pos.x - pos.x) > 0.1:
		facing = 1 if foe.pos.x > pos.x else -1

func step(cmd: Dictionary, foe: Fighter) -> void:
	if held > 0:
		held -= 1
		vel = Vector2.ZERO
		grounded = false
		air_jump = true
		buffered = ""
		stun = Ultimates.HELD_STUN
		enter("hit")
		clock += DT
		return
	frame += 1
	clock += DT
	hold = cmd.get("hold", false)
	stick_y = cmd.get("y", 0.0)
	spam = spam and cmd.get("hold_heavy", false) and state in ["free", "attack"]
	stomping = stomping and not grounded and state in ["free", "attack"]
	steering = cmd.get("aim", Vector2.ZERO)
	foe_at = foe.pos
	use_left = maxi(use_left - 1, 0)
	lent_left = maxi(lent_left - 1, 0)
	invuln = maxi(invuln - 1, 0)
	cooldown = maxi(cooldown - 1, 0)
	dash_wait = maxi(dash_wait - 1, 0)
	slowed = maxi(slowed - 1, 0)
	sticky = maxi(sticky - 1, 0)
	rigid = maxi(rigid - 1, 0)
	shared = maxi(shared - 1, 0)
	said_left = maxi(said_left - 1, 0)
	renewed = maxi(renewed - 1, 0)
	if desk and id != "yumi" and lent_left == 0:   # Gnu had it from the GPL
		desk = false
	if ota > 0 and state != "ko":
		ota += 1
		if ota >= Yumi.OTA_NEED:
			act.emit(self, {"act": "updated"})
	if looped > 0:
		if (Yumi.LOOP - looped) % Yumi.LOOP_EVERY == 0 and state in ["free", "attack", "dash", "blockstun"] and arena.top_at(pos.x, pos.y) != Arena.NONE:
			stun = Yumi.LOOP_DOWN
			buffered = ""
			hidden = false
			cue.emit("error")
			enter("dizzy")
		looped -= 1
	alpha = maxi(alpha - 1, 0)
	ball_rest = maxi(ball_rest - 1, 0)
	if buried > 0 and state != "attack":
		buried = 0
		hidden = false
	if state != "hit":
		stolen = maxi(stolen - 1, 0)
	if lurk > 0 and state != "attack":
		lurk = 0
		hidden = false
	var way := int(signf(cmd.get("x", 0.0))) if absf(cmd.get("x", 0.0)) > 0.4 else 0
	leaned = leaned + 1 if way == lean_way else 0
	lean_way = way
	glimpse = maxi(glimpse - 1, 0)
	redo_left = maxi(redo_left - 1, 0)
	if grounded and (floor not in boards or floor.kind == "block"):
		drawn = false
	buffer_age += 1
	since_jump += 1
	root = maxi(root - 1, 0)
	armed = maxi(armed - 1, 0)
	rolled = maxi(rolled - 1, 0)
	multi = maxi(multi - 1, 0)
	if crashed > 0:
		crashed -= 1
		if crashed == 0:
			restart()
	pounce = maxi(pounce - 1, 0)
	pounce_rest = maxi(pounce_rest - 1, 0)
	evade = mini(evade + 1, EVADE_TIME)
	remember(cmd)
	paint = maxi(paint - 1, 0)
	mangled = maxi(mangled - 1, 0)
	if locks > 0:
		run_locks()
		cmd = {}
	if pledge > 0:
		watch_pledge(cmd)
	watch_block(cmd)
	if buffer_age > BUFFER:
		buffered = ""
	if wallet > 0:
		run_wallet(cmd)
	if (id in ["wilber", "gnu", "ferris"] or info.has("from")) and state != "ko":   # the other two may borrow Undo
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
			bounces = 0
			if grounded:
				refill()
			if (grounded or info.has("turns")) and (stolen == 0 or absf(x) > 0.5 and signf(x) == signf(foe.pos.x - pos.x)):
				face(foe)
				stolen = 0
			blocking = grounded and cmd.get("block", false) and "block" not in removed and rolled == 0
			var want: float = 0.0 if blocking else x * info.speed * (0.45 if slowed > 0 else 1.0) * flag("lto", 1.6, 0.6) * (Yumi.DESK_WALK if desk else 1.0) * (Yumi.NEW_WALK if renewed > 0 else 1.0) * (Ferris.CRAB_WALK if crab > 0 else 1.0)
			vel.x = move_toward(vel.x, want, (70.0 if grounded else 28.0) * DT)
			if not blocking or buffered == "dash":
				start_action(x, cmd.get("y", 0.0))
			if state == "free" and not blocking and buffered == "":
				keep_bouncing(foe)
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

# Gnu edits the config: every button does what another one should. Block still blocks.
func mangle(dice: RandomNumberGenerator) -> void:
	mangled = Ultimates.MANGLE_TIME
	var to := Controls.PRESSED.duplicate()
	for i in range(to.size() - 1, 0, -1):   # one big circle, so none stays what it was
		var j := dice.randi_range(0, i - 1)
		var was: String = to[i]
		to[i] = to[j]
		to[j] = was
	remap.clear()
	for i in to.size():
		remap[Controls.PRESSED[i]] = to[i]
	buffered = ""

# After a crash everything has to load again.
func restart() -> void:
	crashed = 0
	cooldown = special().cooldown
	evade = 0
	dash_wait = 60
	if state == "dizzy":
		enter("free")

# What a command turns into with that config.
func through_config(cmd: Dictionary) -> Dictionary:
	if mangled == 0 or cmd.is_empty():
		return cmd
	var out := turned(cmd)
	for k in remap:
		out[remap[k]] = cmd.get(k, false)
	return out

# The opposite: what to send to get this command. For a CPU that sees through it.
func against_config(cmd: Dictionary) -> Dictionary:
	var out := turned(cmd)
	for k in remap:
		out[k] = cmd.get(remap[k], false)
	return out

func turned(cmd: Dictionary) -> Dictionary:
	var out := cmd.duplicate()
	for k in ["x", "y", "aim"]:
		if out.has(k):
			out[k] = -out[k]
	return out

# eMule's queue: a pressed button comes out QUEUE_WAIT frames later, with the direction held back then.
# Walking is not delayed. What is still waiting when the time is over comes out as well.
const QUEUE_WAIT := 60
const QUEUE_SIZE := 6

func through_queue(cmd: Dictionary) -> Dictionary:
	if queued == 0 and queue.is_empty():
		return cmd
	var out := cmd.duplicate()
	queue_clock += 1
	if queued > 0:
		queued -= 1
		for k in Controls.PRESSED:
			if out.get(k, false):
				out[k] = false
				if queue.size() < QUEUE_SIZE:
					queue.append([queue_clock + QUEUE_WAIT, k, cmd.get("x", 0.0), cmd.get("y", 0.0)])
		queue_block.append(cmd.get("block", false))
		out.block = queue_block.pop_front() if queue_block.size() > QUEUE_WAIT else false
		if queued == 0:
			queue_block.clear()
	while not queue.is_empty() and queue[0][0] <= queue_clock:
		var e: Array = queue.pop_front()
		out[e[1]] = true
		out.y = e[3]
		if absf(e[2]) > 0.3:
			out.x = e[2]
	return out

func can_evade() -> bool:
	return state in ["hit", "dizzy"] and evade >= EVADE_TIME and locks == 0 and crashed == 0 and looped == 0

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
		broke = ["jump", "heavy", "special", "normal", "dash"].filter(func(k): return cmd.get(k, false))[0]
		if breaches >= Ultimates.BREACHES:
			pledge = 0
		act.emit(self, {"act": "breach"})

# KWallet: the first strong move needs its password. Then everything is unlocked and that move comes out by itself.
# Block cancels, and so does a hit.
# With no ground below there is no asking, so that nobody falls to their death because of it.
func run_wallet(cmd: Dictionary) -> void:
	wallet -= 1
	mistyped = maxi(mistyped - 1, 0)
	if wallet == 0 or state not in ["free", "attack"] or cmd.get("block", false) or arena.top_at(pos.x, pos.y) == Arena.NONE:
		asking = ""
		return
	if buffered == "":
		return
	if asking == "":
		if buffered not in ["heavy", "special", "normal"]:
			return
		asking = buffered
		paid_x = buffered_x
		paid_y = buffered_y
		typed = 0
		cue.emit("blink")
	elif ("special" if buffered == "normal" else buffered) == password[typed]:
		typed += 1
		if typed == WALLET_LONG:
			buffered = asking
			buffered_x = paid_x
			buffered_y = paid_y
			buffer_age = 0
			asking = ""
			wallet = 0
			cue.emit("bell")
			return
	else:
		typed = 0
		mistyped = 20
		cue.emit("back")
	buffered = ""

func new_password() -> void:
	typed = 0
	password.resize(WALLET_LONG)
	password.fill(WALLET_KEYS[rng.randi() % WALLET_KEYS.size()])   # one random button, that often

# A fresh press of block opens the parry window. The CPU sends no_parry when it should only block.
func watch_block(cmd: Dictionary) -> void:
	parry_left = maxi(parry_left - 1, 0)
	since_block += 1
	var down: bool = cmd.get("block", false)
	if down and not block_held:
		if grounded and state == "free":
			gone("block")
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
	return invuln == 0 and (parry_left > 0 and blocking or perfect and "block" not in removed and rolled == 0 and grounded and state in ["free", "blockstun"])

func parry(direct: bool) -> void:
	parry_left = PARRY_WINDOW if direct else PARRY_CHAIN
	parry_chain = true
	since_block = PARRY_REST + 1   # no waiting before the next try
	vel.x = 0
	meter = minf(meter + (10.0 if direct else 3.0), MAX_METER)
	enter("free")

# With a snapshot there is no knock-out: it takes him back first.
func least() -> int:
	return 1 if snap_left > 0 else 0

# This fighter's attack was parried: hurt a little and stunned.
func parried(dir: int) -> void:
	if invuln > 0:
		return
	hp = maxi(hp - PARRY_DAMAGE, least())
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
			elif grounded and sticky > 0:
				buffered = ""
			elif grounded or air_jump:
				air_jump = grounded
				grounded = false
				vel.y = info.jump * (0.7 if slowed > 0 else 1.0)
				since_jump = 0
				buffered = ""
				cue.emit("jump")
		"dash":
			if rolled > 0 or gone("dash"):
				buffered = ""
			elif dash_wait == 0 and grounded:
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
	if rolled > 0:
		buffered = ""
		return
	if crab > 0:   # everything else would be unsafe
		buffered = ""
		if k != "light":
			act.emit(self, {"act": "forbidden"})
			return
		move = Ferris.NIP
		swings += 1
		has_hit = false
		connected = false
		enter("attack")
		cue.emit("whoosh")
		return
	if k == "special" and can_root_ult():
		root_ready = false
		buffered = ""
		enter("ult")
		cue.emit("bell")
		act.emit(self, {"act": "ult", "root": true})
		return
	if k == "special" and orbit > 0:
		buffered = ""
		move = SHOOT
		has_hit = false
		connected = false
		enter("attack")
		return
	var full := k == "special" and meter >= MAX_METER and grounded and "ultimate" not in removed
	if k in ["special", "normal"] and loan != "" and not full:
		Ferris.use(self)
		return
	if k in ["special", "normal"] and tools > 0 and id != "ferris" and (lent_left == 0 or lent == "gnu") and not full:
		buffered = ""
		if gone("special"):
			return
		move = TAR
		has_hit = false
		connected = false
		enter("attack")
		return
	if k in ["special", "normal"] and (cubed != Vector2.INF or redo_left > 0) and not full:
		buffered = ""
		if gone("special"):
			return
		move = REDO if redo_left > 0 else DELETE
		has_hit = false
		connected = false
		enter("attack")
		return
	if k in ["special", "normal"]:
		if k == "special" and meter >= MAX_METER and grounded and "ultimate" not in removed:
			meter = 0
			buffered = ""
			enter("ult")
			cue.emit("bell")
			act.emit(self, {"act": "ult"})
			return
		if cooldown > 0:
			return
		if gone("special"):
			buffered = ""
			return
		chosen = 1 if buffered_y > 0.5 else -1 if buffered_y < -0.5 else 0
		cooldown = roundi(special().cooldown * flag("threads", 0.3, 1.5))
		k = "special"
	buffered = ""
	if gone(k):
		return
	move = pick(k)
	if desk and move.has("box"):   # big things take longer
		move = move.duplicate()
		move.startup += Yumi.DESK_LATE
		move.recovery += Yumi.DESK_LATE
		move.stun += Yumi.DESK_LATE
	used = k
	used_move = move
	swings += 1
	poise = int(move.has("interjects") or move.has("firm"))
	has_hit = false
	connected = false
	enter("attack")
	cue.emit("whoosh")

# Sudo comes with an ultimate that needs no meter, once.
func can_root_ult() -> bool:
	return has_root_ult() and grounded

func has_root_ult() -> bool:
	return root > 0 and root_ready and info.has("root") and not (id == "wilber" and arena.thirds_left() <= 1)

# Tux removed that move: say so when it is tried.
func gone(k: String) -> bool:
	if k == moved:
		act.emit(self, {"act": "moved"})
		return true
	if k not in removed:
		return false
	act.emit(self, {"act": "gone"})
	return true

func move_name(k: String) -> String:
	match k:
		"light": return "Light attack"
		"heavy": return info.get("skill_name", "Heavy attack")
		"special": return info.special_name
		"ultimate": return info.ults[ult_pick % info.ults.size()][0]
	return k.capitalize()

# The own special, or the one of a foe who has been hit by the GPL.
func special() -> Dictionary:
	return Roster.DATA[lent].special if lent_left > 0 and id != "ferris" else info.special

# Is this still the part of Gnu's headbutt that goes through a hit?
func unmoved() -> bool:
	return poise > 0 and state == "attack" and (move.has("interjects") or move.has("firm")) and frame <= move.startup + move.active

# The version of an attack for the direction held, or for being in the air.
func pick(k: String) -> Dictionary:
	if k not in ["light", "heavy"]:
		return special()
	if k == "heavy" and info.has("skill") and info.skill.has("aimed") and not close_up() and skill_ready():
		return info.skill
	# On a keyboard up is also jump: a heavy right after takes the jump back.
	if k == "heavy" and buffered_y > 0.5 and not grounded and since_jump < 6 and floor and floor.on and pos.y - floor.top < 1.3:
		pos.y = floor.top
		vel = Vector2.ZERO
		grounded = true
		air_jump = true
	if k == "heavy" and info.has("skill") and not info.skill.has("aimed") and not ((info.skill.has("tunnel") or info.skill.has("firm") or info.skill.has("drags") or info.skill.has("reels")) and not grounded) and (not grounded or absf(buffered_y) <= 0.5) and not (info.skill.has("near") and close_up()) and skill_ready():
		return info.flop if info.has("flop") and charges == 0 else info.skill
	if not grounded:
		return extra["air_" + k]
	if k == "light" and info.has("slap") and not (state == "attack" and connected and move.has("link")) and absf(foe_at.x - pos.x) < 1.55 and absf(foe_at.y - pos.y) < 1.4:
		return info.slap
	if k == "light" and info.has("chain") and state == "attack" and connected and move.has("link"):
		return info.chain[move.link - 1]
	if k == "heavy" and absf(buffered_y) > 0.5:
		return extra.launcher if buffered_y > 0 else extra.sweep
	return info[k]

# Kiki paints from afar, but this close a heavy is a heavy, a launcher or a sweep. Unless the stick points away,
# or she needs something to stand on.
func close_up() -> bool:
	var to := foe_at - pos
	var who := Made.whose(self, "skill")
	if who == "suzanne" and marker != Vector2.INF and (marker.x - pos.x) * facing > 0.0 and marker.distance_to(pos + Vector2(0, 0.9)) < 1.8:   # her shape is right there
		return true
	if who == "xue":   # held or not at all: the pointer. A flick is still the dash.
		return grounded and absf(to.x) <= info.skill.near and absf(to.y) <= 1.8 and absf(buffered_y) <= 0.5 and (absf(buffered_x) <= 0.4 or buffered_lean >= FLICK)
	if who == "emule":   # a donkey always kicks what is this close
		return absf(to.x) <= info.skill.near and absf(to.y) <= 1.8 and absf(buffered_y) <= 0.5
	if who == "yumi":   # with a direction it is always the swipe
		return absf(to.x) <= info.skill.near * bulk() and absf(to.y) <= 1.8 and absf(buffered_y) <= 0.5 and absf(buffered_x) <= 0.4
	if who == "pidgin":   # away or up is always the wings
		return grounded and absf(to.x) <= info.skill.near and absf(to.y) <= 1.5 and absf(buffered_y) <= 0.5 and (absf(buffered_x) <= 0.4 or signf(buffered_x) == signf(to.x))
	if multi > 0 or absf(to.x) > info.skill.get("near", 0.0) or absf(to.y) > 1.8:
		return false
	if absf(buffered_y) <= 0.5 and absf(buffered_x) > 0.5 and signf(buffered_x) != signf(to.x):
		return false
	return grounded or arena.top_at(pos.x, pos.y) != Arena.NONE and (buffered_y <= 0.5 or since_jump < 6)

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

# What a USE flag does to a number right now.
func flag(what: String, plus: float, minus: float) -> float:
	return 1.0 if use_left == 0 or use != what else (plus if use_on else minus)

# Larry stays in the wind-up while the button is held. The package itself is a thing of the duel.
func run_compile() -> void:
	if frame == 1:
		built = 0
		act.emit(self, {"act": "compile"})
	if frame == move.startup and hold and built < Skills.MOST_BUILT:
		frame -= 1
		built += 1 if use_left == 0 or use != "threads" else (5 if use_on else use_left % 2)

# Konqi's fire goes on while the button is held. After a second it is plasma, and in the end too hot for himself.
func run_breath() -> void:
	if frame == 1:
		built = 0
		breath_aim = 0.0
	breath_aim = move_toward(breath_aim, clampf(stick_y, -0.45 if grounded else -1.0, 1.0) * 0.75, 0.045)
	if not is_active():
		return
	built += 1
	var hot := built > PLASMA_AT
	if hold and frame == move.startup + move.active:
		frame -= 1
	if (built - (PLASMA_AT if hot else 0)) % (PLASMA_REHIT if hot else BREATH_REHIT) == 0:
		has_hit = false
	if built == PLASMA_AT:
		move = move.merged(PLASMA, true)
	if built >= TOO_HOT:
		stun = HOT_STUN
		smoking = HOT_STUN
		buffered = ""
		vel.x = 0.0
		cue.emit("fizzle")
		enter("dizzy")

# Tux waits in the wind-up while the button is held. The longer, the higher his priority.
func run_nice() -> void:
	if frame == 1:
		built = 0
	if frame != move.startup:
		return
	if hold and built < NICE_MOST:
		frame -= 1
		built += 1
	elif built > 0:
		var k := built / float(NICE_MOST)
		move = move.duplicate()
		move.travel += 6.0 * k
		move.damage += roundi(6.0 * k)
		move.says = "nice -%d" % niceness()

func niceness() -> int:
	return roundi(20.0 * built / NICE_MOST)

# Like on a goomba: landing on a head after a stomp is the next stomp. With the button held he does not
# wait for that, and starts over from the ground too.
func keep_bouncing(foe: Fighter) -> void:
	if not (stomping or spam) or charges <= 0 or rolled > 0 or "heavy" in removed or moved == "heavy" or not info.has("skill") or not info.skill.has("pogo"):
		return
	var from := 0
	if grounded:
		if not spam:
			return
	elif spam and vel.y < 0.5:   # from the top
		from = 1
	else:
		var under := foe.hurtbox()
		if not stomping or vel.y >= 0.0 or foe.invuln > 0 or foe.state == "ko" or absf(foe.pos.x - pos.x) > 0.8 or pos.y < foe.pos.y + 0.8 or pos.y > under.end.y + 0.3:
			return
		from = 2
	buffered_y = 0.0
	start_move("heavy")
	if from > 0 and state == "attack":
		leapt = false
		frame = move.startup - 2 + from

# Leaps in an arc, a bit to where the stick points. See Geeko.stick for what happens then.
func run_leap(x: float) -> void:
	if frame == move.startup:
		vel = Vector2(facing * 7.5 + x * 2.0, 7.5)
		grounded = false
	elif is_active() and (grounded or connected):   # missed, or blocked
		frame = move.startup + move.active
		vel.x *= 0.3

# The moving part of Tux's, Xue's and Pidgin's skills. Returns true if the move is over.
func run_skill(x: float) -> bool:
	if move.has("glide"):   # Larry as a paper plane: a hop, then he turns towards the foe, or where the stick points
		if frame == move.startup:
			vel = Vector2(facing * move.glide * 0.75, 5.5 if grounded else 2.0)
			grounded = false
			cue.emit("whoosh")
		elif is_active():
			if connected or grounded:
				frame = move.startup + move.active
				vel *= 0.4
			else:
				var by_hand := steering.length() > STEER_FROM
				var want := angle_difference(Exact.angle(vel), Exact.angle(steering if by_hand else foe_at + Vector2(0, 0.7) - pos))
				var most: float = STEER if by_hand else move.steer
				vel = Exact.turned(vel.normalized() * move.glide, clampf(want, -most, most))
				if absf(vel.x) > 0.5:
					facing = int(signf(vel.x))
	if move.has("pogo"):   # on a small Tux: up, over the foe, and straight down
		if connected:   # bounce off
			vel = Vector2(x * 4.5, move.pogo)
			grounded = false
			air_jump = true
			bounced = 60
			stomping = true
			enter("free")
			return true
		if frame == 1:
			leapt = grounded
			spam = true
			if not leapt:   # already up there
				frame = move.startup - 5
		if frame < move.startup:
			if not leapt:
				vel = Vector2(vel.x * 0.6, 1.0)
			elif frame >= POGO_JUMP:
				if frame == POGO_JUMP:
					grounded = false
					cue.emit("jump")
				var way := foe_at.x - pos.x
				vel = Vector2(x * 6.0 if absf(x) > 0.3 else (clampf(way * 9.0, -7.0, 7.0) if absf(way) < 2.6 else facing * 3.0), POGO_UP - (frame - POGO_JUMP) * 1.1)
		elif is_active():
			if grounded:   # missed
				frame = move.startup + move.active
			vel = Vector2(0, -17.0 if not grounded else 0.0)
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

# How far the ball is blown up, 0 to 1.
func big() -> float:
	return minf(built / float(BIGGEST), 1.0)

# Puffy full of air: whoever touches that with bare hands is sorry.
func spiky() -> bool:
	return state == "attack" and move.has("pinball") and (frame > move.startup and frame <= move.startup + move.active or built >= 8)

const BIGGEST := 60
const BALL_REST := 34
const BALL_DIZZY := 46
const TUNNEL_LEAST := 16
const TUNNEL_MOST := 75
const TUNNEL_SPEED := 9.0 / 60.0

# Held down it grows, let go it bounces, and in the end it is out of breath.
func run_ball(x: float) -> bool:
	if frame == 1:
		built = 0
		ball_rest = 0
	if frame == move.startup and built < BIGGEST and hold:
		built += 1
		frame -= 1
		return true
	if frame == move.startup:
		move = move.duplicate()
		move.damage += roundi(3.0 * big())
		move.active += roundi(70.0 * big())
		vel = Vector2(facing * (4.5 + 3.0 * big()), 8.0 + 2.0 * big())
		grounded = false
		cue.emit("whoosh")
	if is_active():
		if absf(x) > 0.3:
			vel.x = move_toward(vel.x, x * (6.0 + 3.0 * big()), 0.55)
		if has_hit and ball_rest == 0:   # off the foe like off anything else
			ball_rest = BALL_REST
			vel = Vector2(signf(pos.x - foe_at.x + 0.001) * 5.0, 9.0)
			grounded = false
		elif has_hit and ball_rest == 1:
			has_hit = false
	elif frame > move.startup + move.active and grounded:
		stun = BALL_DIZZY
		buffered = ""
		vel.x *= 0.3
		cue.emit("fizzle")
		enter("dizzy")
	elif frame > move.startup + move.active:
		frame = move.startup + move.active + 1   # until there is a floor
		if arena.top_at(pos.x, pos.y) == Arena.NONE:   # nothing below: rather swim back
			air_jump = true
			enter("free")
	return true

# ssh: below the floor nobody can touch Puffy, but everybody sees the bump.
func run_tunnel() -> bool:
	if frame != move.startup:
		return false
	var ok := floor and floor.on and grounded
	if ok and (buried < TUNNEL_LEAST or buried < TUNNEL_MOST and absf(foe_at.x - pos.x) > 0.2 and pos.x != clampf(foe_at.x, floor.left() + 0.3, floor.right() - 0.3)):
		buried += 1
		frame -= 1
		hidden = true
		invuln = 2
		vel = Vector2.ZERO
		if buried > 8:
			pos.x = move_toward(pos.x, clampf(foe_at.x, floor.left() + 0.3, floor.right() - 0.3), TUNNEL_SPEED)
		return true
	if buried > 0 and buried < 1000:   # stops, and that is the moment to get away
		buried = 1000
	if ok and buried < 1015:
		buried += 1
		frame -= 1
		hidden = true
		invuln = 2
		vel = Vector2.ZERO
		return true
	buried = 0
	hidden = false
	vel = Vector2(0, 7.5)
	grounded = false
	cue.emit("break")
	return false

func run_attack(x: float) -> void:
	if move.has("pinball") and run_ball(x):
		return
	if move.has("tunnel") and run_tunnel():
		return
	if move.get("act", "") == "blink" and frame == move.startup + 1:
		if hold and lurk < LURK:   # waits behind them, and stays there
			lurk += 1
			frame -= 1
			hidden = true
			invuln = 2
			var to := foe_at.x + side * 0.95
			if floor and floor.on:
				to = clampf(to, floor.left(), floor.right())
			pos.x = move_toward(pos.x, to, 0.09)
			vel = Vector2.ZERO
			return
		hidden = false
		if lurk > 0:
			lurk = 0
			cue.emit("whoosh")
		facing = 1 if foe_at.x > pos.x else -1
	if move.has("air") and grounded:
		enter("free")
		return
	if connected and move.has("jump_cancel") and buffered == "jump":
		enter("free")
		start_action(0.0)
		return
	var travel: float = move.get("travel", 0.0)
	if (move.has("firm") or move.has("drags")) and is_active() and (connected and move.has("firm") or floor == null or not floor.on or not floor.over(pos.x + facing * 0.5)):
		frame = move.startup + move.active + 1   # there, or at the edge
		vel.x *= 0.3
	if travel > 0.0 and is_active():
		vel.x = facing * travel if not connected or move.has("drags") else facing * 3.0
	elif move.has("interjects") and grounded and frame < move.startup:
		vel.x = facing * 2.6   # walks into it
	elif grounded:
		vel.x = move_toward(vel.x, 0, 28.0 * DT)
	if run_skill(x):
		return
	if move.has("sticks"):
		run_leap(x)
	if move.has("nice"):
		run_nice()
		if is_active() and buffered == "jump":   # out of the slide, and on with that speed
			var fast := vel.x
			enter("free")
			start_action(0.0)
			vel.x = fast * 0.75
			return
	if move.has("compile"):
		run_compile()
	if move.has("breath"):
		run_breath()
		if state != "attack":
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
		if tier > move.tier or (buffered == "light" and move.tier == 1 and frame > move.startup + move.active + (0 if move.has("link") else 3)):
			start_move(buffered)
			return
	if move.has("unwraps") and not connected and lawless == 0 and frame == move.startup + move.active + 6:   # it was None
		stun = Ferris.PANIC
		buffered = ""
		act.emit(self, {"act": "none"})
		enter("dizzy")
		return
	if frame >= move.startup + move.active + move.recovery:
		enter("free")

func fizzle() -> void:
	cue.emit("fizzle")
	move = {"pose": "dizzy", "startup": 1, "active": 1, "recovery": 24}
	enter("attack")

func supported() -> bool:
	for s in arena.floors + boards:
		if s.on and pos.y == s.top and s.over(pos.x, 0.2) and not (s.kind == "thin" and dropping > 0):
			floor = s
			return true
	return false

func land(s: Arena.Floor) -> void:
	if rigid > 0 and state == "hit" and not grounded and vel.y < -3.0 and bounces < BOUNCE.size():
		pos.y = s.top
		vel.y *= -BOUNCE[bounces]
		bounces += 1
		thud = 2
		stun = frame + 24
		floor = s
		return
	pos.y = s.top
	if state == "attack" and move.has("pinball") and is_active() and vel.y < -1.0:   # up again
		vel.y = 9.0 + 2.5 * big()
		floor = s
		squash_by = 0.08
		cue.emit("land")
		return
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
			if state == "hit" and absf(vel.x) > 4.0 and signf(vel.x) != signf(off) and s in boards:   # thrown against her cube
				thud = 4
				vel.x *= -0.5
			else:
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
	if unmade > 0 or cropped:
		vel = Vector2.ZERO
		return
	if ending != "":
		vel = Vector2.ZERO
		return
	var was := pos
	if not grounded:
		var light: float = minf(info.get("gravity", 1.0), PAPER_GRAVITY if flat else 1.0) if state in ["free", "attack"] else 1.0
		if not (move.has("glide") and is_active()):   # a plane does not fall
			vel.y = maxf(vel.y - GRAVITY * light * DT, -18.0 if light == 1.0 else -8.0)
	pos += vel * DT
	if flung:
		grounded = false
		if arena.floors.all(func(s): return pos.x > s.x1 + 1.5 or pos.x < s.x0 - 1.5):   # far enough, now down
			vel.x *= 0.8
		return
	for s in arena.floors + boards:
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
	if crashed > 0:
		restart()
	# Later hits of a combo do less, so nothing goes on forever.
	hp = maxi(hp - maxi(1, roundi(m.damage * Exact.power(0.85, combo if not m.has("fresh") else 0) * info.get("frail", 1.0) * flag("hardened", 0.4, 1.5) * (Yumi.DESK_TAKES if desk else 1.0) * (Ferris.CRAB_TAKES if crab > 0 else 1.0))), least())
	if hp == 0:
		crab = 0
	combo += 1
	buffered = ""   # an evade has to be pressed after the hit
	if unmoved() and hp > 0:
		poise = 0
		rig.flash = 0.8
		return "hit"
	var push: Vector2 = m.push * info.get("weight", 1.0) * (PAPER_PUSH if flat else 1.0) * (Yumi.DESK_PUSH if desk else 1.0) * (Ferris.CRAB_FLIES if crab > 0 else 1.0)
	if state == "ult":
		push = Vector2(maxf(push.x, 3.0), maxf(push.y, 2.5)) * 2.0   # the price of a failed ultimate
	if rigid > 0:
		push.y = maxf(push.y, 7.5)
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
	rig.cover(Color(color, rig.flash))

# Wilber's special. Returns where he was before.
func undo() -> Vector2:
	var from := pos
	if not past.is_empty():
		redo_to = from
		redo_left = REDO_TIME
		pos = past[0][0]
		hp = clampi(past[0][1], hp, hp + UNDO_HEAL)
		vel = Vector2.ZERO
		grounded = supported()
		past.clear()
		invuln = 20
	return from

func respawn(damage: int) -> void:
	hp = maxi(hp - damage, least())
	pos = arena.drop_spot(0.0) + Vector2(0, 5)
	vel = Vector2.ZERO
	grounded = false
	air_jump = true
	invuln = 90
	past.clear()
	enter("free" if hp > 0 else "ko")

# How far to go in one picture that stands for several frames.
func pace(speed: float, stepped: bool) -> float:
	return 1.0 - pow(1.0 - speed, 60.0 / PAPER_FPS) if stepped else speed

func draw() -> void:
	visible = ending == "" and (not dumped or id in ["yumi", "ferris", "geeko"] and cropped)
	if cropped and dumped and id == "wilber":
		draw_crop()
	position = Vector3(pos.x, pos.y, depth if stuck == 0 else 0.62)   # stuck on their chest
	small = maxi(small - 1, 0)
	scale = scale.lerp(Vector3(1.0, 0.3, 1.0) if rolled > 0 else small_as if small > 0 else (Vector3.ONE * 0.6 if held > 0 or stuck > 0 else Vector3.ONE * bulk()), 0.25 if small == 0 else 0.45)
	rotation.z = clock * 3.0 if held > 0 else 0.0
	rig.select(held > 0 or marked or rigid > 0 and (rigid > 60 or (rigid / 5) % 2 == 0))
	if rigid > 0 and state == "hit" and not grounded and not flung:   # tumbles like any other object
		rotation.z = -signf(vel.x + 0.01) * frame * 0.17
		position += Vector3(0, 0.8, 0) - Vector3(0, 0.8, 0).rotated(Vector3.BACK, rotation.z)
	if flung:   # tumbles around the middle of the body
		rotation.z = -signf(vel.x) * frame * 0.28
		position += Vector3(0, 0.8, 0) - Vector3(0, 0.8, 0).rotated(Vector3.BACK, rotation.z)
	if rig.flash <= 0.0:
		flash_color = Color.WHITE
	draw_effects()
	# On paper they move smoothly, but only get a new picture 12 times a second.
	var stepped := arena.paper
	var fresh := not stepped or int(clock * PAPER_FPS) != beat
	beat = int(clock * PAPER_FPS)
	# Turn a little towards the camera so faces stay readable.
	if fresh:
		rig.rotation.y = lerp_angle(rig.rotation.y, facing * deg_to_rad(66 if id != "geeko" else 89), pace(0.3, stepped))
	rig.cut_out(flat)
	if flat:   # pressed flat as seen from the front, and that sheet is what turns
		if looked != facing:
			spin = PI
		rig.rotation.y = facing * deg_to_rad(66)
		if fresh:
			spin = lerpf(spin, 0.0, pace(0.22, true))
		scale.z = Arena.FLAT
		rotation.y = spin + (1.12 if state == "blockstun" or blocking and state == "free" else 0.0)
		if not grounded and state in ["free", "attack"]:   # rocks in the air
			rotation.z += sin(float(beat) / PAPER_FPS * 3.4) * 0.16
		elif state == "ko":
			scale.y = lerpf(scale.y, 0.5, 0.2)
	else:
		rotation.y = 0.0
	looked = facing
	rig.visible = not hidden and ending == "" and (invuln < 10 or (invuln / 4) % 2 == 0)
	if rig.paper:
		rig.paper.aim = vel
	var p := "idle"
	var speed := 0.25
	match state:
		"free":
			p = "block" if blocking else ("idle" if grounded else "air")
		"attack":
			if frame < move.startup:
				p = move.pose + "_wind"
				speed = 0.35
				if not rig.knows(p):
					p = "cast_wind" if move.pose != "dizzy" else "dizzy"
			elif frame <= move.startup + move.active + 6 or not move.has("damage"):
				p = move.pose
				speed = 0.6
		"ult":
			if ult:
				p = ult.pose()
				if p.begins_with("type"):
					speed = 0.55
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
		if grounded and absf(vel.x) > 2.0 and int(clock * 60) % 9 == 0:   # leaves footprints
			Fx.drip(get_parent(), Vector3(pos.x, pos.y + 0.03, randf_range(-0.1, 0.4)), paint_color)
		rig.flash = maxf(rig.flash, 0.75 * clampf(paint / 30.0, 0, 1))
	elif armed > 0:
		var pulse := 0.4 + 0.3 * sin(clock * (10.0 if armed > 90 else 20.0))   # faster near the end
		rig.overlay.albedo_color = Color(1, 0.08, 0.05, 0) if id == "tux" else Color(info.color, 0)
		rig.flash = maxf(rig.flash, pulse)
	if id == "tux":
		draw_tux(p)
	elif info.has("floats"):
		if unmoved():   # nothing stops him now
			flash_color = info.color
			rig.overlay.albedo_color = Color(flash_color, 0)
			rig.flash = maxf(rig.flash, 0.4)
		draw_floating(stepped)
	if id == "konqi":
		draw_konqi(p)
	if id == "ferris":
		Ferris.turn(rig, self)
	draw_heat()
	var walk := 1.0 if p == "slide" and id == "tux" or p == "gallop" else clampf((vel.length() if depth != 0.0 else absf(vel.x)) / info.speed, 0, 1) if (state == "free" and grounded) or depth != 0.0 else 0.0
	if fresh or p != shown:   # a new pose never waits, so attacks can be seen coming
		rig.pose("idle" if cropped else p, pace(speed, stepped), 0.0 if cropped else clock, walk)
	else:
		rig.fade()
	shown = p
	filled = maxi(filled - 1, 0) if state in ["hit", "ko"] else 0
	if filled > 0:
		rig.cover(Color(fill_color, minf(filled / 12.0, 0.95)))
	if id == "kiki":
		draw_brush()
		draw_ghost()
	if id == "suzanne":
		draw_suzanne()
	if id == "wilber":
		draw_wilber()
	if id == "xue":
		draw_xue()
	if spikes or state == "attack" and move.has("pinball"):
		draw_ball()
	if id == "puffy":
		draw_puffy()
	if id == "emule":
		draw_emule()
	if id == "pidgin":
		draw_pidgin()
	if id == "yumi":
		draw_yumi()
	if id == "gnu":
		draw_ascii()
	if id == "tux" and cropped:
		draw_panic()
	if id == "ferris":
		Ferris.draw(self)
	if id == "geeko":
		Geeko.draw(self)
	Ferris.draw_crab(self, p, walk)
	shaken = maxi(shaken - 1, 0)
	if shaken > 0:   # like a window that got a nudge
		position += Vector3(sin(shaken * 2.6), cos(shaken * 3.4) * 0.5, 0) * 0.16 * minf(shaken / 14.0, 1.0)
	draw_filter()
	if tint.a > 0.0:
		var lit := rig.flash if paint == 0 else 0.0   # a new hit shows through the combo colour
		rig.cover(tint.lerp(Color(flash_color, 0.85), lit))


# What KWin does to a window, and to whoever is hit by it. And a crash.
func draw_effects() -> void:
	wobble = maxi(wobble - 1, 0)
	lamp = maxi(lamp - 1, 0) if state == "hit" else 0
	if wobble > 0:   # like jelly
		var k := wobble / 34.0
		scale.x *= 1.0 + sin(clock * 34.0) * 0.12 * k
		scale.y *= 1.0 - sin(clock * 34.0) * 0.12 * k
		rotation.z += sin(clock * 27.0) * 0.16 * k
	if lamp > 0:   # sucked down towards the panel
		scale = scale.lerp(Vector3(0.32, 0.5, 0.32), 0.3)
		rotation.z += sin(clock * 20.0) * 0.12
	inked = maxi(inked - 1, 0)
	rig.ink(inked > 0)
	smoking = maxi(smoking - 1, 0)
	if smoking % 7 == 3:
		Fx.puff(get_parent(), Vector3(pos.x + facing * 0.45, pos.y + 1.35, 0.4), 0.5)
	if unmade > 0:
		unmade += 1
		visible = unmade < 34 and (unmade < 12 or randf() < 0.75)
		position.x += randf_range(-0.09, 0.09)
		scale.x *= randf_range(0.8, 1.25)
		flash_color = Binary.GREEN
		rig.flash = 0.75

# Konqi's tail and belly.
func draw_konqi(p: String) -> void:
	var spinning: bool = state == "attack" and move.pose == "tail"
	rig.twirl = TAU * smoothstep(float(move.startup) - 4.0, float(move.startup + move.active), float(frame)) if spinning else 0.0
	rig.tail = lerpf(rig.tail, 1.75 if spinning else 1.0, 0.25)
	rig.curl = lerpf(rig.curl, 0.55 if p == "block" else (0.12 if p == "idle" else 0.0), 0.15)
	var turning := angle_difference(turned_by, rig.rotation.y)
	turned_by = rig.rotation.y
	rig.trail = clampf(lerpf(rig.trail, -turning * 5.0, 0.2), -0.9, 0.9)
	if state == "free" and grounded and absf(vel.x) < 0.1 and frame % 170 == 120:   # bored
		for n in 2:
			Fx.puff(get_parent(), Vector3(pos.x + facing * (0.5 + n * 0.14), pos.y + 1.4 + n * 0.12, 0.35), 0.26 + n * 0.1)

# Kiki's brush, dipped in her next paint. It drips when she runs, and grows for the heavy.
const BOUNCE := [0.85, 0.75, 0.6]   # Rigid body: what is left of the speed, every time
const DELETE := {"pose": "cast", "startup": 6, "active": 1, "recovery": 16, "act": "delete"}
const FLICK := 9            # frames
const LURK := 55
const HUNG_GONE := 132
const LEAK_GONE := 78
const REDO := {"pose": "cast", "startup": 5, "active": 1, "recovery": 12, "act": "redo"}
const BOWS := {"sketch": [95, -45, 1.15, 0.95, 0.95, 0.2], "ink": [165, -25, 1.4, 0.3, 0.95, 0.3], "fill": [-85, 120, 1.35, 1.2, 0.95, 0.55], "swing": [165, -40, 1.75, 1.55, 0.75, 0.75],
	"uppercut": [-60, 110, 1.0, 1.5, 0.9, 0.45], "sweep": [-150, -20, 1.5, 0.45, 0.45, 0.35], "dive": [120, -60, 1.1, 1.1, 0.5, 0.5], "kick": [70, -50, 1.0, 0.8, 0.5, 0.3]}

func draw_brush() -> void:
	var color: Color = Skills.PAINTS[hue]
	if brush == null:
		brush = Fx.brush()
		rig.pivot.add_child(brush)
	var hits: bool = state == "attack" and BOWS.has(move.pose)
	hold_brush(rig, brush, color, move.pose if hits and frame <= move.startup + move.active + 6 else "")
	if hits and frame >= move.startup and swiped != swings:
		swiped = swings
		trail(pos, facing, move.pose, color, 1.0)
	if grounded and state == "free" and absf(vel.x) > 3.0 and frame % 13 == 0:
		Fx.drip(get_parent(), Vector3(pos.x - facing * 0.1, pos.y + 0.03, randf_range(0.1, 0.5)), color)

func hold_brush(r: Rig, b: Node3D, color: Color, doing: String) -> void:
	Fx.dip(b, color)
	var to_pivot := r.pivot.global_transform.affine_inverse() * r.skel.global_transform
	var hand: Vector3 = to_pivot * r.skel.get_bone_global_pose(r.bone("Hand.R")).origin
	var elbow: Vector3 = to_pivot * r.skel.get_bone_global_pose(r.bone("Forearm.R")).origin
	var along := (hand - elbow).normalized()
	var big: float = lerpf(b.get_meta("big", 1.0), 3.0 if doing == "swing" else 1.6 if doing != "" else 1.0, 0.3)
	b.set_meta("big", big)
	b.position = hand + along * 0.08
	b.quaternion = Quaternion(Vector3.UP, (along + Vector3(0, 0.05, 0.02) if doing != "" else along * 0.9 + Vector3(0, 0.6, 0.1)).normalized())
	b.scale = Vector3.ONE * big

func trail(at: Vector2, face_to: int, doing: String, color: Color, alpha: float) -> void:
	var edge := Color.TRANSPARENT
	match doing if alpha == 1.0 else "":   # the ghost only has her own color
		"sketch": color = Color(0.13, 0.13, 0.15)
		"ink":
			color = Color(0.02, 0.02, 0.03)
			edge = Color(1, 1, 1, alpha)
	Fx.swipe(get_parent(), at, face_to, BOWS[doing], Color(color, alpha), edge)

# Onion skin: where she was half a second ago, see through.
func draw_ghost() -> void:
	var there := echo_left > 0 and tape.size() > Duel.ECHO_LATE
	if ghost:
		ghost.visible = there and (echo_left > 70 or (echo_left / 5) % 2 == 0)
	if not there or not Fx.enabled:
		return
	if ghost == null:
		ghost = Rig.new()
		get_parent().add_child(ghost)
		ghost.setup(id)
		ghost_brush = Fx.brush()
		ghost_brush.get_node("Tip").set_meta("color", info.color)   # never dipped
		ghost.pivot.add_child(ghost_brush)
		ghost.see_through(info.color)
	var now: Dictionary = tape[0]
	ghost.position = Vector3(now.pos.x, now.pos.y, -0.25)
	ghost.rotation.y = lerp_angle(ghost.rotation.y, now.facing * deg_to_rad(66), 0.3)
	ghost.pose(now.shown if now.shown != "" else "idle", 0.55, clock, minf(now.walk, 1.0))
	var hits: bool = now.state == "attack" and BOWS.has(now.move.pose)
	hold_brush(ghost, ghost_brush, info.color, now.move.pose if hits else "")
	if hits and now.frame >= now.move.startup and ghost_swiped != now.swing:
		ghost_swiped = now.swing
		trail(now.pos, now.facing, now.move.pose, info.color, 0.6)

# Who may see him while his color is alpha, and the eraser.
func draw_wilber() -> void:
	rig.fade_out(2 if alpha > 0 and glimpse > 0 else 0 if alpha == 0 else 3 if alone else 1)
	var hits: bool = state == "attack" and move.pose == "erase" and frame <= move.startup + move.active + 8
	hold_both(hits, 2.6)
	if hits and frame >= move.startup and swiped != swings and rig.faded != 1:
		swiped = swings
		Fx.swipe(get_parent(), pos, facing, [130, -45, 1.5, 1.3, 0.7, 0.6], Color(1, 1, 1, 0.75))

# Something huge in both hands, but only for as long as it is needed.
func hold_both(hits: bool, size: float) -> void:
	if hits and eraser == null:
		eraser = Fx.eraser() if id == "wilber" else Fx.cursor()
		rig.pivot.add_child(eraser)
	if eraser:
		var big := lerpf(eraser.scale.x, size if hits else 0.01, 0.3)
		eraser.visible = big > 0.1 and rig.faded != 1
		var to_pivot := rig.pivot.global_transform.affine_inverse() * rig.skel.global_transform
		var ends := []
		for arm in [rig.info.arm_l, rig.info.arm_r]:
			ends.append(to_pivot * rig.skel.get_bone_global_pose(rig.bone(arm[1][1])).origin)
			ends.append(to_pivot * rig.skel.get_bone_global_pose(rig.bone(arm[1][0])).origin)
		var along: Vector3 = ((ends[0] + ends[2]) - (ends[1] + ends[3])).normalized()
		eraser.position = (ends[0] + ends[2]) / 2 + along * 0.2 * big
		eraser.quaternion = Quaternion(Vector3.UP, along)
		eraser.scale = Vector3.ONE * big
		if id == "xue":   # its flat side to the camera
			eraser.quaternion = eraser.quaternion * Quaternion(Vector3.UP, -PI / 2)

const PAWS := {"claw": [80, -55, 1.0, 0.85, 0.75, 0.13], "claw2": [95, -40, 1.1, 0.9, 0.7, 0.13], "close": [60, -40, 1.2, 0.9, 0.7, 0.16]}

func draw_xue() -> void:
	hold_both(state == "attack" and move.pose == "cursor" and frame <= move.startup + move.active + 8, 1.5)
	if state == "attack" and frame >= move.startup + int(move.has("act")) and swiped != swings and lurk == 0:   # Lightweight: not before the wait is over
		swiped = swings
		if PAWS.has(move.pose):
			var bow: Array = PAWS[move.pose]
			for n in 3:   # three claws
				Fx.swipe(get_parent(), pos + Vector2(facing * n * 0.13, n * 0.14 - 0.14), facing, bow, Color(info.color, 0.9))
		elif move.pose == "cursor":
			Fx.swipe(get_parent(), pos, facing, [140, -40, 1.75, 1.5, 0.6, 0.45], Color(1, 1, 1, 0.6))
	# The tail lags behind
	rig.trail = lerpf(rig.trail, clampf(angle_difference(rig.rotation.y, facing * deg_to_rad(66)) * 0.5, -0.8, 0.8), 0.25)
	rig.curl = lerpf(rig.curl, -0.25 if absf(vel.x) > 3.0 else 0.05, 0.15)
	draw_after()
	if cropped:
		draw_hung()

# A ball of spikes, as big as it was blown up.
func draw_ball() -> void:
	var on := spiky()
	if spikes == null:
		if not on or not Fx.enabled or rig.paper:
			return
		spikes = Fx.spikes(info.color.lerp(Color(0.95, 0.75, 0.2), 0.5), rig.middle(), rig.round_as())
		rig.pivot.add_child(spikes)
	var rolls: bool = on and not grounded and frame > move.startup
	roll = roll - vel.x * 0.035 if rolls else lerp_angle(roll, 0.0, 0.3)
	rotation.z += roll
	position += Vector3(0, 0.95, 0) - Vector3(0, 0.95, 0).rotated(Vector3.BACK, roll)
	var k := lerpf(spikes.scale.x, 1.0 if on else 0.01, 0.35)
	spikes.scale = Vector3.ONE * k
	spikes.visible = k > 0.1
	if on:
		if frame <= move.startup:
			rig.pose("puff", 0.3, clock, 0.0)
			position.x += sin(clock * 60.0) * 0.03 * big()   # about to burst
		rig.pivot.scale *= 0.68 + 0.34 * big()

# Fins that paddle, a belly that grows with the anger, and the tunnel.
func draw_puffy() -> void:
	var swims := state == "free"
	rig.pivot.rotation.y += sin(clock * 9.0) * 0.14 * clampf(absf(vel.x) / info.speed, 0.0, 1.0) if swims else 0.0
	rig.pivot.scale *= 1.0 + 0.16 * (1.0 - hp / float(MAX_HP)) if hp > 0 else 1.0
	if state == "attack" and frame >= move.startup and swiped != swings and buried == 0:
		swiped = swings
		var bow: Array = {"belly": [80, -80, 1.25, 1.3, 0.8, 0.3]}.get(move.pose, [])   # the light attack has its letters
		if not bow.is_empty():
			Fx.swipe(get_parent(), pos, facing, bow, Color(1, 0.9, 0.35, 0.85))
	# The tunnel
	if buried > 0 and mound == null and Fx.enabled:
		mound = Fx.mound()
		get_parent().add_child(mound)
	if mound:
		mound.visible = buried > 0
		mound.position = Vector3(pos.x, pos.y, 0.0)
		var up := 1.0 if buried < 1000 else 1.0 + (buried - 1000) * 0.06
		mound.scale = Vector3(1.0, up * (0.85 + 0.15 * sin(clock * 40.0)), 1.0) * minf(buried / 8.0, 1.0)
		if buried % 5 == 1:
			Fx.burst(get_parent(), Vector3(pos.x, pos.y + 0.1, 0.4), Color(0.62, 0.6, 0.56), 5, 0.7)
	if cropped:
		draw_leak()

# From the top down he is only text, see Ascii. The overlay draws that.
func draw_ascii() -> void:
	if not cropped:
		if ascii:
			ascii.queue_free()
			ascii = null
		rig.cut_at(INF)
		return
	if ascii == null and Fx.enabled:
		ascii = Ascii.make(self)
	if ascii:
		ascii.read()
	var t: int = get_parent().since_ko()
	rig.rotation.y = facing * deg_to_rad(lerpf(66.0, Ascii.TURNED, smoothstep(0.0, Ascii.FROM - 2.0, float(t))))
	if t >= Ascii.FROM:
		rig.cut_at(pos.y + Ascii.line(t))
	rig.visible = t < Ascii.DONE

# Stiff, and over like a board. What comes then is on the screen, see Ddb.panic.
func draw_panic() -> void:
	var t: int = get_parent().since_ko()
	var k := clampf((t - 12) / 24.0, 0.0, 1.0)
	var bounce := absf(sin((t - 36) * 0.35)) * 0.12 * exp(-(t - 36) * 0.12) if t > 36 else 0.0
	rotation.z = facing * (PI / 2) * (k * k * k - bounce)
	position.y = pos.y + 0.32 * k * k * k
	position.x += sin(t * 2.6) * 0.025 if t < 12 else 0.0
	if t >= 36 and not fell:
		fell = true
		Fx.smoke(get_parent(), Vector3(pos.x - facing * 0.9, pos.y + 0.25, 0.4))
		cue.emit("land")
	if t > 44:   # the picture tears
		position.x += randf_range(-0.05, 0.05)
		rig.cover(Color(1, 0.1, 0.1, 0.35 if (t / 3) % 2 == 0 else 0.0))

# The display, the effects of the hits, and the brick at the end.
func draw_yumi() -> void:
	var yumi: Yumi = rig.paper
	var d: Duel = get_parent()
	yumi.mood = ""
	if state == "attack":
		if move.pose == "press" and frame <= move.startup:   # fills up while the finger is down
			yumi.amount = frame / float(move.startup)
		if frame >= move.startup and swiped != swings:
			swiped = swings
			var hand := Vector3(pos.x + facing * 1.05 * bulk(), pos.y + 0.95 * bulk(), 0.5)
			match move.pose:
				"tap", "kick": Yumi.ripple(d, hand, 0.42 * bulk(), info.color)
				"swipe": Yumi.bow(d, pos, facing, [100, -35, 1.3 * bulk(), 1.0 * bulk(), 0.75 * bulk(), 0.34], Color(info.color, 0.9))
				"press": Yumi.ripple(d, hand, 0.95 * bulk(), info.color)
				"slab": Yumi.bow(d, pos, facing, [125, -30, 1.6 * bulk(), 1.55 * bulk(), 0.6 * bulk(), 0.6], Color(1, 1, 1, 0.6))
				"uppercut": Yumi.bow(d, pos, facing, [-50, 95, 1.0 * bulk(), 1.5 * bulk(), 0.8 * bulk(), 0.32], Color(info.color, 0.9))
				"sweep": Yumi.bow(d, pos, facing, [-120, -10, 1.5 * bulk(), 0.4, 0.4, 0.28], Color(info.color, 0.9))
				"dive": Yumi.bow(d, pos, facing, [110, -60, 1.0 * bulk(), 1.0 * bulk(), 0.5, 0.36], Color(info.color, 0.9))
		if move.pose == "edge" and is_active() and frame % 3 == 0:
			Yumi.card(d, Vector3(pos.x - facing * 0.25, pos.y + 0.9 * bulk(), -0.15), 1.25 * bulk(), info.color if frame % 2 else Color.WHITE)
	elif state in ["free", "dash"] and ota > 0:
		yumi.mood = "load"
		yumi.amount = ota / float(Yumi.OTA_NEED)
	if renewed > 0 and frame % 12 == 0 and state == "free" and absf(vel.x) > 2.0:
		Yumi.card(d, Vector3(pos.x, pos.y + 0.9 * bulk(), -0.2), 1.1 * bulk(), info.color)
	if not cropped:
		falls = 0.0
		brick_at = Yumi.HOVER + 0.35
		yumi.bricked(false)
		return
	var t := d.since_ko()
	if t < 26:   # tries to boot, and then it does not
		yumi.mood = "boot" if t < 18 else "dead"
		position.x += sin(t * 2.4) * 0.03
		return
	if t == 26 or yumi.body.visible:
		Fx.smoke(d, Vector3(pos.x, pos.y + 0.9, 0.5))
	falls -= 16.0 * DT
	brick_at += falls * DT
	if brick_at <= 0.0:
		brick_at = 0.0
		if falls < -1.2:
			d.shake = maxf(d.shake, 0.12)
			cue.emit("land")
		falls = -falls * 0.4 if falls < -0.8 else 0.0
	yumi.bricked(true, brick_at, sin(brick_at * 5.0) * 0.35)

func draw_pidgin() -> void:
	if state == "attack" and frame >= move.startup and swiped != swings:
		swiped = swings
		var d: Duel = get_parent()
		if move.pose == "nudge":
			for n in 3:
				Fx.swipe(d, pos + Vector2(facing * (0.15 + n * 0.22), 0), facing, [60 - n * 8, -60 + n * 8, 0.95, 1.0, 0.9, 0.12], Color(0.85, 0.7, 1, 0.9 - n * 0.2))
		elif move.pose.begins_with("wing"):
			Fx.feathers(d, Vector3(pos.x + facing * 0.7, pos.y + 1.0, 0.4), facing, 5 if move.pose != "wings" else 9)
	if not cropped:
		rig.whole()
		return
	# Signed off: gray, and then not there any more
	var on: Duel = get_parent()
	var t := on.since_ko()
	var left := 1.0 - clampf((t - 48) / float(SIGNED_GONE - 48), 0, 1)
	if left < 1.0:
		rig.dissolve(left)
	rig.cover(Color(0.55, 0.56, 0.58, minf(t / 12.0, 0.8) * left))
	rig.visible = left > 0.0

func draw_emule() -> void:
	got_at = maxi(got_at - 1, 0)
	lost_at = maxi(lost_at - 1, 0)
	var d: Duel = get_parent()
	var back: bool = state == "attack" and move.pose == "buck" and frame <= move.startup + move.active + 8
	rig.twirl = lerpf(rig.twirl, PI if back else 0.0, 0.4)
	if state == "attack" and move.pose == "gallop" and is_active():
		if unmoved():
			flash_color = info.color
			rig.overlay.albedo_color = Color(flash_color, 0)
			rig.flash = maxf(rig.flash, 0.35)
		if frame % 4 == 0:
			Fx.puff(d, Vector3(pos.x - facing * 0.5, pos.y + 0.15, 0.2), 0.45)
	if state == "attack" and move.pose == "buck" and frame >= move.startup and swiped != swings:
		swiped = swings
		for h in [0.75, 1.1]:   # two hooves
			Fx.swipe(d, pos + Vector2(facing * 0.3, h - 0.9), facing, [18, -18, 1.3, 1.0, 0.9, 0.16], Color(1, 0.85, 0.6, 0.9))
	if cropped:
		var t := 0 if d.phase == "fight" else d.phase_frame if d.phase == "over" else PARTS_GONE
		rig.fall_apart(pos, clampf((t - 16) / float(PARTS_GONE - 16), 0, 1))
	else:
		rig.fall_apart(pos, -1.0)

# All the air goes out, and Puffy with it.
func draw_leak() -> void:
	var d: Duel = get_parent()
	var t := 0 if d.phase == "fight" else d.phase_frame if d.phase == "over" else LEAK_GONE
	var k := clampf((t - 14) / float(LEAK_GONE - 14), 0, 1)
	rig.pivot.scale *= 1.0 + 0.7 * smoothstep(0.0, 14.0, float(t)) - 1.45 * k
	if t > 14:
		var a := t * 0.21
		position += Vector3(sin(a * 1.3) * 2.6 * minf(k * 3.0, 1.0), absf(sin(a)) * 2.4 + k * 1.2, sin(a * 0.7) * 1.2)
		rotation.z = -a * 2.3
		if t % 2 == 0:
			Fx.puff(d, position + Vector3(0, 0.6, 0), 0.5)
	rig.visible = t < LEAK_GONE

# Fading pictures of where a dash went.
func draw_after() -> void:
	if not Fx.enabled:
		return
	var fast: bool = state == "dash" or state == "attack" and move.has("through") and frame >= move.startup and frame < move.startup + move.active + 4
	if after.is_empty():
		if not fast:
			return
		for n in 4:
			var r := Rig.new()
			get_parent().add_child(r)
			r.setup(id)
			r.see_through(info.color)
			r.set_meta("left", 0)
			after.append(r)
	for r in after:
		r.set_meta("left", maxi(r.get_meta("left") - 1, 0))
		r.visible = r.get_meta("left") > 0
		r.ghost_skin.albedo_color.a = r.get_meta("left") / 16.0 * 0.32
	if fast and frame % 3 == 0:
		var r: Rig = after.pop_front()
		after.append(r)
		r.set_meta("left", 16)
		r.position = Vector3(pos.x, pos.y, -0.2)
		r.rotation.y = rig.rotation.y
		r.pose("dash", 1.0, clock, 0.0)

# Does not answer any more: gray, and in the end minimized into the panel. The windows are drawn by the overlay.
func draw_hung() -> void:
	var d: Duel = get_parent()
	var t := 0 if d.phase == "fight" else d.phase_frame if d.phase == "over" else HUNG_GONE
	rig.cover(Color(0.55, 0.56, 0.58, minf(t / 14.0, 0.72)))
	var k := smoothstep(0.0, 1.0, clampf((t - HUNG_GONE + 24) / 24.0, 0, 1))
	scale = Vector3.ONE * maxf(1.0 - k, 0.02)
	position.y = pos.y - k * 2.6
	position.z = k * 2.6
	rig.visible = k < 1.0

func add_filter(kind: int, side: float, long := 34) -> void:
	filter_kind = kind
	filter_side = side
	filter_left = long

# A selection is drawn around him from corner to corner, and then that part of the picture is gone.
const PANIC_AT := 58        # Tux lies there, and the screen goes black
const SIGNED_GONE := 92     # Pidgin is offline
const PARTS_GONE := 92      # the last part of eMule is on its way
const CROP_FROM := 12
const CROP_DRAWN := 38
const CROP_GONE := 64

func draw_crop() -> void:
	var d: Duel = get_parent()
	var t := 0 if d.phase == "fight" else d.phase_frame if d.phase == "over" else CROP_GONE
	if filter == null and Fx.enabled:
		filter = Fx.filter()
		d.add_child(filter)
	rig.visible = t < CROP_GONE
	if filter == null:
		return
	var open := smoothstep(0.0, 1.0, clampf(float(t - CROP_FROM) / (CROP_DRAWN - CROP_FROM), 0.02, 1))
	const WIDE := Vector2(1.75, 2.3)
	filter.visible = t >= CROP_FROM
	filter.scale = Vector3(WIDE.x / 1.5 * open, WIDE.y / 2.1 * open, 1)
	filter.position = Vector3(pos.x - WIDE.x / 2 * (1.0 - open), pos.y + 0.98 + WIDE.y / 2 * (1.0 - open), 0.4)
	var m: ShaderMaterial = filter.material_override
	m.set_shader_parameter("kind", 4 if t >= CROP_GONE else 3)
	m.set_shader_parameter("strength", 1.0)

func draw_filter() -> void:
	if cropped and id == "wilber":
		draw_crop()
		return
	filter_left = maxi(filter_left - 1, 0)
	if filter == null:
		if filter_left == 0 or not Fx.enabled:
			return
		filter = Fx.filter()
		get_parent().add_child(filter)
	filter.visible = filter_left > 0 and visible and rig.visible
	filter.position = Vector3(pos.x, pos.y + 0.9, 0.7)
	filter.scale = Vector3.ONE
	var m: ShaderMaterial = filter.material_override
	m.set_shader_parameter("kind", filter_kind)
	m.set_shader_parameter("side", filter_side)
	m.set_shader_parameter("strength", clampf(filter_left / 14.0, 0, 1))

# Suzanne's fist grows for the heavy, blocks come out of it, and in the end her textures are gone.
func draw_suzanne() -> void:
	var fist: int = rig.bone(rig.info.arm_r[1][1])
	var hits: bool = state == "attack" and move.pose == "fist" and frame <= move.startup + move.active + 8
	grown = lerpf(grown, 3.0 if hits else 1.0, 0.25)
	rig.skel.set_bone_pose_scale(fist, Vector3.ONE * grown)
	if state == "attack" and move.pose == "extrude" and frame >= move.startup and swiped != swings:
		swiped = swings
		Fx.extrude(get_parent(), pos + Vector2(facing * 0.5, 1.14), facing, 1.15)
	if missing:
		rig.cover(Color(1, 0, 1, 1))

# The belly of whoever breathes fire glows, blue in the end, and flickers just before it is too much.
func draw_heat() -> void:
	var on: bool = state == "attack" and move.has("breath")
	rig.nod = lerpf(rig.nod, -breath_aim * 0.75 if on else 0.0, 0.3)
	if belly == null:
		if not on:
			return
		belly = Fx.aura(Color.WHITE)
		rig.pivot.add_child(belly)
		belly.position = Vector3(0, 0.62, 0.16)
		belly.no_depth_test = true
		belly.scale = Vector3.ONE * 0.24
	var heat := clampf(built / float(TOO_HOT), 0, 1) if on else 0.0
	var color := Color(1, 0.55, 0.15).lerp(Color(0.3, 0.7, 1), smoothstep(0.35, 0.52, heat))
	if heat > 0.78 and built / 3 % 2 == 0:
		color = Color.WHITE
	belly.modulate = Color(color, move_toward(belly.modulate.a, (0.35 + heat * 0.65) if on else 0.0, 0.08))
	belly.visible = belly.modulate.a > 0.01

# Leans into where he goes, trails behind his own jumps, and sinks when he lands.
func draw_floating(stepped: bool) -> void:
	if grounded and not stood:
		squash_by = 0.075
	stood = grounded
	var lean := clampf(vel.x * facing / info.speed, -1.6, 1.6) * 0.24 if state in ["free", "dash"] else 0.0
	rig.tip = lerpf(rig.tip, lean, pace(0.14, stepped))
	squash_by = (squash_by + ((0.0 if grounded else clampf(vel.y * 0.012, -0.1, 0.14)) - rig.sink) * 0.12) * 0.8
	rig.sink = minf(rig.sink + squash_by, info.hover)

# Squashed by landings, stretched by speed, and what he bounces on.
func draw_tux(p: String) -> void:
	if grounded and not stood:
		rig.squash = -0.26
	stood = grounded
	var want := 0.0 if grounded else clampf(vel.y * 0.014, -0.12, 0.2)
	if state == "attack" and move.has("nice") and frame < move.startup:   # winds up like a spring
		want = -0.3 * built / NICE_MOST
	squash_by = (squash_by + (want - rig.squash) * 0.22) * 0.72
	rig.squash += squash_by
	var shiver := built / float(NICE_MOST) * 0.05 if want < 0.0 and p == "slide_wind" else 0.0
	rig.position.x = randf_range(-shiver, shiver)
	bounced = maxi(bounced - 1, 0) if not grounded and state in ["free", "attack"] else 0
	draw_buddy(state == "attack" and move.has("pogo") and p != "flop" and move.pose != "flop")

# The small Tux of the pogo stays down on whatever floor is below and runs along under him.
func draw_buddy(pogo: bool) -> void:
	var under := arena.floor_under(pos.x, pos.y)
	var there := under != null and rig.visible and (pogo or bounced > 0)
	if buddy == null:
		if not there:
			return
		buddy = Rig.new()
		add_child(buddy)
		buddy.setup("tux")
		buddy.scale = Vector3.ONE * 0.01
	if there and buddy.scale.x < 0.02:   # a new one, right under his feet
		buddy_at = Vector2(pos.x, under.top)
	var was := buddy_at.x
	if under:
		buddy_at = Vector2(move_toward(buddy_at.x, pos.x, 0.16), move_toward(buddy_at.y, under.top, 0.3) if there else buddy_at.y)
	var size := move_toward(buddy.scale.x, BUDDY if there else 0.01, 0.07)
	var tall: float = size * info.height * 0.9
	var room := maxf(pos.y - buddy_at.y, 0.0)
	var pressed: bool = there and room < 0.1 and (frame < POGO_JUMP or frame > move.get("startup", 0))   # Tux is standing on it
	buddy.visible = size > 0.02
	buddy.scale = Vector3(size, lerpf(buddy.scale.y, size * (0.6 if pressed else 1.0), 0.5), size)
	var way := buddy_at.x - was
	var crowded := absf(foe_at.x - buddy_at.x) < 0.9 and absf(foe_at.y - buddy_at.y) < 1.0
	buddy.position = Vector3(buddy_at.x - pos.x, buddy_at.y - pos.y, lerpf(buddy.position.z, 0.55 if crowded else 0.0, 0.2))   # in front of a foe who is in the way
	buddy.rotation.y = lerp_angle(buddy.rotation.y, (signf(way) if absf(way) > 0.01 else float(facing)) * deg_to_rad(66), 0.3)
	buddy.pose("idle", 0.4, clock * 1.3, 1.0)   # its feet never stand still
	rig.position.y = maxf(minf(buddy.scale.y / maxf(size, 0.01), 1.0) * tall - room, 0.0) if there else move_toward(rig.position.y, 0.0, 0.12)
