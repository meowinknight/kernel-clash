class_name Duel
extends Node3D
# One match: rounds, hits, specials and effects. tick() is pure game logic at 60 Hz and
# does not read input devices, so tests can drive it directly.

signal sound(id)
signal map_changed(map)   # "": back to the first one

const FALL_DAMAGE := 20
const COMBO_GAP := 45        # training: a hit later than this starts a new combo
const TRUE_COMBO := Color(1, 0.12, 0.08, 0.7)
const ESCAPABLE := Color(0.1, 1, 0.25, 0.7)
const ROUND_FRAMES := 99 * 60
const LOGO_DELAY := 50       # frames the falling GPL logo follows its target
const LOGO_FALL := 16
const VOLLEY := 8
const KO_PUSH := Vector2(15, 9)       # the last hit of a round
const FINAL_PUSH := Vector2(20, 13)   # and of the match, for who would fall off the map
const LAST_PUSH := Vector2(8, 8)      # everybody else lands somewhere and dumps core there
const SLIDE := 2.0                     # how far they slide after landing
const LIE := 16                       # frames lying there before that
const LIE_LONGEST := 110              # or after so many, whatever they are doing
const DUMP_WAIT := 14                 # frames of nothing between the fall and the core dump
const PROGRAMS := ["gcc", "bash", "sed", "grep", "awk", "tar", "make", "emacs", "ls", "cat", "nano", "wget", "gdb", "diff"]
const GPL := {"damage": 30, "stun": 45, "push": Vector2(5, 9), "no_meter": true}
const HIT_GLOW := Color(1, 0.4, 0.25)   # not white: Kiki already is
const WORLD_TIME := 90
const PAPER_DUMP := 100              # after the ending of the last round
const BUTTON_COLORS := {"light": Color(0.35, 0.6, 1), "heavy": Color(1, 0.85, 0.2), "jump": Color(0.4, 0.9, 0.4), "special": Color(1, 0.4, 0.35), "dash": Color(0.8, 0.6, 1), "normal": Color(1, 0.6, 0.35)}

var fighters := []
var things := []     # projectiles, puddles, cubes, logos, visual flames
var wins := [0, 0]
var phase := "intro"   # intro, fight, over, match
var phase_frame := 0
var time_left := ROUND_FRAMES
var needed := 2               # rounds to win the match
var round_time := ROUND_FRAMES   # 0: no limit
var hurt := 1.0               # all damage times this
var freeze := 0
var slow := 0
var shake := 0.0
var clock := 0.0
var training := false
var boost := [true, true]   # training: who gets short cooldowns and a meter that fills by itself
var loose := 99         # frames the training dummy has been able to act since its last stun
var last_result := ""
var combo_text := ["", ""]
var combo_age := [0, 0]
var glyphs := [func(k): return k[0].to_upper(), func(k): return k[0].to_upper()]
var prompts := []
var pickups := false    # drop a sudo box now and then
var sudo: Node3D
var sudo_wait := 0
var map_turn := false   # the map is dealing damage, not a fighter
var wall := {}          # Puffy's firewall: owner, x, side (where the foe is), left, node
var bars := []          # under each fighter: [back, fill] of the evade bar
var notes := []         # a line of text over each fighter
var home: Arena         # the map of the match, while Larry's paper world is there instead
var recompile := 0      # frames until that is ready
var next_map := ""
var endings := []       # of the paper world, those not seen yet
var arena: Arena        # the map; set before setup(), otherwise the plain one
var cmds := [{}, {}]
var lying := 0            # frames the loser of the match has been lying still
var dump := -1          # frames since the loser of the match fell off, or -1
var boot := -1.0       # how far Xue's TTY3 has started, or -1
var rng := RandomNumberGenerator.new()
var match_seed := 0     # online: both sides use the same one. 0: random

func setup(ids: Array, picks := [0, 0]) -> void:
	rng.randomize()
	if arena == null:
		arena = Arena.new()
	if match_seed != 0:
		rng.seed = match_seed
		arena.rng.seed = match_seed + 1
	add_child(arena)
	arena.prepare()
	for i in 2:
		var f := Fighter.new()
		f.arena = arena
		add_child(f)
		f.setup(ids[i])
		f.ult_pick = picks[i]
		f.rng.randomize()
		if match_seed != 0:
			f.rng.seed = match_seed + 2 + i
		f.act.connect(perform)
		f.cue.connect(func(s): sound.emit(s))
		fighters.append(f)
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 110
		label.outline_size = 30
		label.pixel_size = 0.0045
		prompts.append([])
		for n in 3:
			var l: Label3D = label.duplicate()
			add_child(l)
			prompts[i].append(l)
		var note: Label3D = label.duplicate()
		note.font_size = 60
		add_child(note)
		notes.append(note)
		bars.append([Fx.bar(Color(0.1, 0.1, 0.1), 20), Fx.bar(Color.WHITE, 21)])
		for q in bars[i]:
			add_child(q)
		label.free()
	start_round()

# A number that is different as soon as anything that matters is. Compared between two computers.
func checksum() -> int:
	var all := [phase, phase_frame, time_left, freeze, wins, rng.state, arena.rng.state, arena.gone, arena.going, arena.crop_in, wall.get("left", 0), wall.get("x", 0.0), recompile, next_map]
	for f in fighters:
		all.append([f.pos, f.vel, f.hp, f.guard, f.meter, f.state, f.frame, f.stun, f.facing, f.cooldown, f.evade, f.charges, f.locks, f.pledge, f.mangled, f.root, f.root_ready, f.armed, f.removed, f.rolled, f.pounce, f.crashed, f.multi, f.held, f.use, f.use_on, f.use_left, f.built, f.ending, f.queued, f.queue, f.rng.state])
	for t in things:
		all.append([t.kind, t.pos, t.life, t.get("returns", 0), fighters.find(t.owner)])
	for s in arena.floors:
		all.append([s.on, s.x0, s.top])
	return hash(all) & 0xFFFFFFFF

func foe_of(f: Fighter) -> Fighter:
	return fighters[1] if f == fighters[0] else fighters[0]

func start_round() -> void:
	for f in fighters:
		end_ult(f)
	leave_world()
	arena.uncrop()
	arena.reset()
	arena.uncrop()   # GRUB has other floors now
	fighters[0].reset(arena.starts[0], 1)
	fighters[1].reset(arena.starts[1], -1)
	for t in things:
		t.node.queue_free()
	things.clear()
	drop_sudo_box()
	drop_wall()
	dump = -1
	lying = 0
	loose = COMBO_GAP + 1
	fighters[1].tint.a = 0.0
	time_left = round_time if round_time > 0 else ROUND_FRAMES
	combo_text = ["", ""]
	set_phase("intro")

func rematch() -> void:
	for f in fighters:
		f.meter = 0
	wins = [0, 0]
	start_round()

func set_phase(p: String) -> void:
	phase = p
	phase_frame = 0

func tick(a: Dictionary, b: Dictionary) -> void:
	a = fighters[0].through_config(a)
	b = fighters[1].through_config(b)
	if phase == "fight":
		a = fighters[0].through_queue(a)
		b = fighters[1].through_queue(b)
	if freeze > 0:
		freeze -= 1
		if phase == "fight":   # keep presses made during hit-stop
			fighters[0].remember(a)
			fighters[1].remember(b)
		return
	phase_frame += 1
	clock += Fighter.DT
	if phase != "fight":
		a = {}
		b = {}
	if phase == "intro" and phase_frame == 1:
		sound.emit("bell")
	cmds = [a, b]
	if training and fighters[1].state not in ["hit", "dizzy", "blockstun"]:
		loose += 1
		if loose > COMBO_GAP:
			fighters[1].tint.a = 0.0
	fighters[0].step(a, fighters[1])
	fighters[1].step(b, fighters[0])
	for f in fighters:
		if f.state != "ult":
			end_ult(f)
	if phase == "fight":
		for f in fighters:
			Ultimates.step_pounce(self, f)
	step_wall()
	push_apart()
	step_things()
	if phase == "fight":
		map_turn = true
		arena.tick(self)
		map_turn = false
		if arena.step_crop():
			shake = maxf(shake, 0.35)
			sound.emit("break")
		step_world()
		if pickups:
			step_sudo()
		resolve_hits()
	for i in 2:
		var f: Fighter = fighters[i]
		combo_age[i] += 1
		if f.pos.y < -7.5:
			if phase == "fight":
				var x := f.pos.x
				f.respawn(FALL_DAMAGE)
				if f.hp == 0 and home:
					f.pos = arena.drop_spot(clampf(x, -5.0, 5.0))
					end_on_paper(f, 1 if x < 0.0 else -1)
				elif f.hp == 0 and last_round(f):   # stays down there
					f.flung = true
					f.pos = Vector2(x, -7.6)
				shake = 0.3
				sound.emit("fall")
			else:
				f.pos.y = -7.5
				f.vel = Vector2.ZERO
				if f == lost() and dump < 0:
					dump = 0
	match phase:
		"intro":
			if phase_frame >= 90:
				set_phase("fight")
				sound.emit("go")
		"fight":
			if not training:
				time_left -= int(round_time > 0)
			else:
				for i in 2:
					var f: Fighter = fighters[i]
					if boost[i]:
						f.cooldown = mini(f.cooldown, 20)
						if f.state == "free":
							f.meter = minf(f.meter + 1.0, Fighter.MAX_METER)
					if f.state == "free" and f.frame > 60:
						f.hp = Fighter.MAX_HP
			if fighters[0].hp == 0 or fighters[1].hp == 0 or time_left <= 0:
				end_round()
		"over":
			if dump < 0 and phase_frame == PAPER_DUMP and maxi(wins[0], wins[1]) >= needed and fighters[0 if wins[1] >= needed else 1].ending != "":
				dump = 0
			var gone := lost()
			if gone and gone.ending == "" and not gone.flung and dump < 0:
				lying = lying + 1 if gone.grounded and absf(gone.vel.x) < 0.6 else 0
				if lying >= LIE or phase_frame >= LIE_LONGEST and gone.grounded:
					dump = 0
			if dump >= 0:
				dump += 1
				if dump == DUMP_WAIT:
					var i := 0 if wins[1] >= needed else 1
					last_result = "CORE DUMPED"
					arena.line.emit("Segmentation fault (core dumped)", Arena.RED)
					var f: Fighter = fighters[i]
					CoreDump.make(self, f.pos.x, f.info.color, Arena.NONE if f.pos.y < -3.0 else arena.top_at(f.pos.x, f.pos.y + 0.1))
					f.dumped = true   # that is what the characters are made of
					for q in get_children():
						if q is PaperEnd:
							q.queue_free()
					shake = 0.5
					sound.emit("explosion")
			if phase_frame >= (225 if lost() else 170):
				if wins[0] >= needed or wins[1] >= needed:
					set_phase("match")
				else:
					start_round()

func end_round() -> void:
	var d: int = fighters[0].hp - fighters[1].hp
	var knocked := mini(fighters[0].hp, fighters[1].hp) == 0
	last_result = "K.O.!" if knocked else "TIME UP"
	for f in fighters:
		if f.ending != "":
			last_result = PaperEnd.SAID[f.ending]
	if d == 0:
		last_result = "DRAW"
	else:
		var w := 0 if d > 0 else 1
		wins[w] += 1
		if fighters[w].hp == Fighter.MAX_HP and fighters[1 - w].ending == "":
			last_result = "PERFECT!"
		if fighters[w].grounded:
			fighters[w].enter("win")
	if knocked:
		slow = 100 if fighters.any(func(f): return f.flung) else 70
		shake = 0.35
		sound.emit("ko")
	set_phase("over")

func last_round(f: Fighter) -> bool:
	return wins[1 - fighters.find(f)] >= needed - 1

# Who was knocked out for good, once the match is decided, or null.
func lost() -> Fighter:
	for i in 2:
		if wins[1 - i] >= needed and fighters[i].hp == 0:
			return fighters[i]
	return null

# Whether an ordinary strong hit would leave them on some floor. Only a guess where floors move: whoever
# falls off after all dumps core from below.
func stays(f: Fighter, dir: int) -> bool:
	var at := f.pos
	var vel := Vector2(dir * LAST_PUSH.x, LAST_PUSH.y)
	for n in 150:
		var was := at.y
		vel.y = maxf(vel.y - Fighter.GRAVITY * Fighter.DT, -18.0)
		at += vel * Fighter.DT
		for s in arena.floors:
			if s.on and vel.y < 0.0 and was >= s.top and at.y <= s.top and s.over(at.x):
				return s.over(at.x + dir * SLIDE)
	return false

# The hit that ends the round sends them flying. The one that ends the match sends them off the map if they
# would leave it anyway.
func blast(f: Fighter, dir: int) -> void:
	if home:
		end_on_paper(f, dir)
		return
	var last := last_round(f)
	var here := last and stays(f, dir)
	f.flung = last and not here
	var push := FINAL_PUSH if f.flung else (LAST_PUSH if here else KO_PUSH)
	f.vel = Vector2(dir * push.x, push.y)
	f.grounded = false
	burst(Vector3(f.pos.x, f.pos.y + 0.9, 0.5), Color.WHITE, 26, 2.2)

# In the paper world every knock-out ends differently: nothing comes twice before everything was there.
func end_on_paper(f: Fighter, dir: int) -> void:
	if endings.is_empty():
		endings = PaperEnd.KINDS.duplicate()
	f.ending = endings.pop_at(rng.randi() % endings.size())
	f.vel = Vector2.ZERO
	f.visible = false   # at once: nothing is drawn anew while the game is frozen
	sound.emit("break")
	PaperEnd.make(self, f, f.ending, dir)

func end_ult(f: Fighter) -> void:
	if f.ult:
		f.ult.cleanup()
		f.ult = null

func say(f: Fighter, text: String) -> void:
	combo_text[fighters.find(f)] = text
	combo_age[fighters.find(f)] = 0

# A place on the ground next to a fighter, on their left (-1) or right (1).
func beside(f: Fighter, side: int) -> Vector2:
	var x := f.pos.x + side * 0.95
	var ground := arena.top_at(x, f.pos.y + 0.8)
	if ground == Arena.NONE:
		x = f.pos.x
	return Vector2(x, maxf(f.pos.y, ground))

func push_apart() -> void:
	var a: Fighter = fighters[0]
	var b: Fighter = fighters[1]
	if a.hidden or b.hidden or a.depth != 0.0 or b.depth != 0.0 or a.state in ["ko", "dash"] or b.state in ["ko", "dash"] or [a, b].any(func(f): return f.state == "attack" and f.move.has("through")) or absf(a.pos.y - b.pos.y) > 1.2:
		return
	var gap := b.pos.x - a.pos.x
	var overlap := Fighter.HALF_WIDTH * 2 - absf(gap)
	if overlap > 0:
		var s := (1.0 if gap >= 0 else -1.0) * minf(overlap / 2, 0.08)
		a.pos.x -= s
		b.pos.x += s

func resolve_hits() -> void:
	# Test both boxes before applying either, so equal attacks trade.
	var landed := []
	for i in 2:
		var h: Rect2 = fighters[i].hitbox()
		if h.has_area() and h.intersects(fighters[1 - i].hurtbox()):
			landed.append([fighters[i], fighters[1 - i], fighters[i].move, fighters[i].facing])
	for l in landed:
		l[0].has_hit = true
		if strike(l[1], l[2], l[3], false, true) != "miss":
			l[0].connected = true

# Apply a hit with all its feedback.
# direct = the attacker's own body hit, so a parry reaches them. Parried projectiles just vanish.
func strike(victim: Fighter, m: Dictionary, dir: int, unblockable := false, direct := false) -> String:
	if not wall.is_empty() and victim == wall.owner and not map_turn and behind_wall(victim):
		return "miss"
	if victim.can_parry():
		return parry(victim, dir, direct)
	if unblockable:
		victim.blocking = false
	if foe_of(victim).root > 0 and not map_turn:
		m = m.duplicate()
		m.damage *= 2
	var boost := foe_of(victim).flag("avx2", 1.6, 0.6)
	if boost != 1.0 and not map_turn:
		m = m.duplicate()
		m.damage = maxi(1, roundi(m.damage * boost))
	if direct and foe_of(victim).info.has("backstab") and victim.facing == dir and victim.invuln == 0:
		m = m.duplicate()
		m.damage = ceili(m.damage * foe_of(victim).info.backstab)
		burst(Vector3(victim.pos.x, victim.pos.y + 1.0, 0.5), Color(1, 0.2, 0.2), 12, 1.0)
	if hurt != 1.0 and m.damage > 0:
		m = m.duplicate()
		m.damage = maxi(1, roundi(m.damage * hurt))
	var performing := victim.state == "ult"
	var before := victim.hp
	var result := victim.take(m, dir)
	if not m.has("no_meter") and result != "miss":
		var lost_hp := before - victim.hp
		victim.meter = minf(victim.meter + lost_hp * 0.9, Fighter.MAX_METER)
		foe_of(victim).meter = minf(foe_of(victim).meter + maxf(lost_hp * 1.1, 2.0), Fighter.MAX_METER)
	if result == "miss":
		return result
	arena.struck(victim, m.damage)
	if result in ["hit", "break"]:
		if victim.id == "tux":
			victim.armed = 0
		if foe_of(victim).armed > 0 and not map_turn and victim.hp > 0:
			if foe_of(victim).id == "tux":
				Ultimates.remove_moves(self, foe_of(victim), victim)
			else:
				Ultimates.crash(self, foe_of(victim), victim)
	if training and victim == fighters[1] and result in ["hit", "break"]:
		judge_combo(victim)
	var at := Vector3(victim.pos.x - dir * 0.2, victim.pos.y + 0.95, 0.5)
	if result == "hit":
		freeze = mini(3 + m.damage / 2, 12)
		shake = maxf(shake, minf(m.damage * 0.013, 0.6))
		sound.emit("heavy" if m.damage >= 9 else "hit")
		victim.glow(HIT_GLOW)
		burst(at, Color(1, 0.85, 0.3), 8 + m.damage / 2, 1.0 + m.damage * 0.04)
		if victim.hp == 0:
			freeze = 18
			blast(victim, dir)
		var who := 1 - fighters.find(victim)
		if victim.combo > 1:
			combo_text[who] = "%d HITS" % victim.combo
			combo_age[who] = 0
		if performing:
			combo_text[who] = "INTERRUPTED"
			combo_age[who] = 0
			shake = maxf(shake, 0.25)
	elif result == "break":
		freeze = 12
		shake = 0.25
		sound.emit("break")
		burst(at, Color(0.7, 0.85, 1), 18, 1.6)
	else:
		freeze = 3
		sound.emit("block")
		burst(at, Color(0.6, 0.8, 1), 6, 0.7)
	return result

# Red: the dummy could do nothing since the first hit. Green: it had at least a frame to act
# somewhere in between, and stays green until the combo is over. Evading is not counted.
func judge_combo(dummy: Fighter) -> void:
	if loose > COMBO_GAP:
		dummy.tint = TRUE_COMBO
	elif loose > 0:
		dummy.tint = ESCAPABLE
	loose = 0

# ---- Larry's paper world ----

# A random other map, made of paper. It is there until the round ends.
func compile_world() -> void:
	var here := Maps.name_of(arena)
	var all := Maps.NAMES.filter(func(m): return m != "GRUB" and m != here)
	next_map = all[rng.randi() % all.size()]
	recompile = WORLD_TIME
	arena.line.emit(">>> Emerging (1 of 1) sys-maps/%s USE=\"paper\"" % next_map.to_lower().replace(" ", "-"), Arena.GREEN)

func step_world() -> void:
	if recompile == 0:
		return
	recompile = maxi(recompile - 1, 1)
	# Not while an ultimate remembers places.
	if recompile > 1 or not fighters.all(func(f): return f.state != "ult" and f.depth == 0.0):
		return
	recompile = 0
	drop_wall()
	if home:
		arena.queue_free()
	else:
		home = arena
		home.visible = false
	arena = Maps.make(next_map)
	arena.rng.seed = rng.randi()
	add_child(arena)
	arena.prepare()
	arena.to_paper()
	enter_map(next_map)
	arena.move_in(self)
	for f in fighters:
		burst(Vector3(f.pos.x, f.pos.y + 0.8, 0.4), Color(0.95, 0.95, 0.95), 24, 1.8)

func leave_world() -> void:
	recompile = 0
	if home == null:
		return
	arena.queue_free()
	arena = home
	home = null
	arena.visible = true
	enter_map("")

# Training: the old map again, in the middle of a round.
func back_home() -> void:
	if home:
		leave_world()
		arena.move_in(self)

func enter_map(map: String) -> void:
	for f in fighters:
		f.arena = arena
		f.flat = home != null and f.rig.paper == null
		if not f.flat:
			f.scale.z = 1.0
	map_changed.emit(map)

# ---- Puffy's firewall ----

func build_wall(f: Fighter) -> void:
	drop_wall()
	var foe := foe_of(f)
	var side := 1 if foe.pos.x >= f.pos.x else -1
	var node := Fx.firewall()
	add_child(node)
	wall = {"owner": f, "x": (f.pos.x + foe.pos.x) / 2, "side": side, "left": Ultimates.WALL_TIME, "node": node}
	node.position = Vector3(wall.x, 0, 0)
	arena.line.emit("block all", Color(1, 0.6, 0.2))
	shake = maxf(shake, 0.2)
	sound.emit("cube")

func drop_wall() -> void:
	if not wall.is_empty():
		wall.node.queue_free()
		wall = {}

# Is Puffy on the side the foe cannot reach?
func behind_wall(f: Fighter) -> bool:
	return (f.pos.x - wall.x) * wall.side < 0

func step_wall() -> void:
	if wall.is_empty():
		return
	wall.left -= 1
	if wall.left <= 0:
		drop_wall()
		return
	wall.node.visible = wall.left > 60 or (wall.left / 5) % 2 == 0
	var foe := foe_of(wall.owner)
	if foe.invuln >= 88:   # just came back from a fall, on whichever side that is
		wall.side = 1 if foe.pos.x >= wall.x else -1
	var edge: float = wall.x + wall.side * (Fighter.HALF_WIDTH + 0.25)
	if foe.depth == 0.0 and foe.state != "ko" and (foe.pos.x - edge) * wall.side < 0:
		foe.pos.x = edge
		foe.vel.x = 0.0
	for t in things:
		if t.owner == foe and t.kind in ["lob", "program", "runner", "message", "ping", "homing", "glyph", "prim", "shape", "package"] and not t.get("held", false) and t.get("delay", 0) <= 0 and (t.pos.x - wall.x) * wall.side < 0:
			t.life = 0
			burst(Vector3(wall.x, t.pos.y, 0.3), Color(1, 0.6, 0.2), 8, 0.8)

# ---- the sudo box ----

const SUDO_TIME := 300

func drop_sudo_box() -> void:
	sudo_wait = rng.randi_range(600, 960)
	if sudo:
		sudo.queue_free()
		sudo = null

func step_sudo() -> void:
	if sudo == null:
		sudo_wait -= 1
		if sudo_wait <= 0:
			sudo = Fx.program("sudo", Color(1, 0.35, 0.3))
			sudo.scale = Vector3.ONE * 1.7
			add_child(sudo)
			var spot := arena.nearest(Vector2(rng.randf_range(-5, 5), 0))
			sudo.position = Vector3(spot.x, spot.y + 7.0, 0)
		return
	var at := Vector2(sudo.position.x, sudo.position.y)
	if arena.landed(at, 0.25) == null:
		sudo.position.y -= 7.0 * Fighter.DT
	if at.y < -7.0:
		drop_sudo_box()
		return
	for f in fighters:
		if f.depth == 0.0 and not f.hidden and Rect2(at - Vector2(0.4, 0.25), Vector2(0.8, 0.5)).intersects(f.hurtbox()):
			f.root = SUDO_TIME
			f.root_ready = true
			say(f, "ROOT")
			sound.emit("bell")
			drop_sudo_box()
			return

func parry(f: Fighter, dir: int, direct: bool) -> String:
	if direct:
		foe_of(f).armed = 0
		foe_of(f).parried(-dir)
		if foe_of(f).state == "ko":
			blast(foe_of(f), -dir)
	f.parry(direct)
	freeze = 12 if direct else 4
	shake = maxf(shake, 0.15 if direct else 0.0)
	say(f, "PARRY")
	sound.emit("parry")
	burst(Vector3(f.pos.x - dir * 0.45, f.pos.y + 1.0, 0.5), Color.WHITE, 20 if direct else 8, 1.5)
	return "parry"

# ---- specials ----

func perform(f: Fighter, m: Dictionary) -> void:
	var foe := foe_of(f)
	if m.has("fire"):
		sound.emit("fire")
		return
	match m.act:
		"ult":
			f.ult = Ultimates.make_root(f.id) if m.has("root") else Ultimates.make(f.id, f.ult_pick)
			f.ult.begin(self, f)
		"programs":
			var names := PROGRAMS.duplicate()
			names.shuffle()
			var reach := clampf(absf(foe.pos.x - f.pos.x), 2.0, 7.0)
			for i in VOLLEY:
				var node := Fx.program(names[i], f.info.color)
				node.visible = false
				add_thing("program", node, {"owner": f, "move": m, "pos": f.pos, "delay": 1 + i * 3, "life": 140,
					"vel": Vector2(f.facing * (reach + rng.randf_range(-1.3, 1.0)) / 0.62, rng.randf_range(5.2, 7.2))})
		"paint":
			var color: Color = Color.from_hsv(rng.randf(), 0.75, 1.0)
			# Aim the arc so it lands near the foe, within throwing range.
			var reach := clampf(absf(foe.pos.x - f.pos.x), 2.0, 6.0)
			for i in Ultimates.MULTI if f.multi > 0 else 1:
				var out := Exact.turned(Vector2(f.facing * reach / 0.62, 6.0), TAU * i / Ultimates.MULTI)
				add_thing("lob", Fx.ball(0.24, color), {"owner": f, "move": m, "color": color, "pos": f.pos + (Vector2(f.facing * 0.6, 1.4) if i == 0 else Vector2(0, 1.0) + out.normalized() * 0.7),
					"vel": out, "life": 180})
			sound.emit("throw")
		"cube":
			add_thing("cube", Fx.cube(), {"owner": f, "move": m, "pos": arena.nearest(foe.pos, 0.6), "life": 75, "age": 0, "done": false})
			sound.emit("bell")
		"blink":
			Fx.smoke(self, Vector3(f.pos.x, f.pos.y + 0.8, 0.5))
			var ground := arena.floor_under(foe.pos.x, foe.pos.y)
			if ground and absf(foe.pos.x - f.pos.x) < 8.0:
				var side := signf(foe.pos.x - f.pos.x) if absf(foe.pos.x - f.pos.x) > 0.05 else float(f.facing)
				f.pos = Vector2(clampf(foe.pos.x + side * 0.95, ground.left(), ground.right()), maxf(foe.pos.y, ground.top))
				if (f.pos.x - foe.pos.x) * side < 0.3:   # no room behind: stay in front
					f.pos.x = foe.pos.x - side * 0.95
			else:
				f.pos = arena.nearest(f.pos + Vector2(f.facing * 3.5, 0), 0.0)
			f.vel = Vector2.ZERO
			f.grounded = f.supported()
			f.face(foe)
			Fx.smoke(self, Vector3(f.pos.x, f.pos.y + 0.8, 0.5))
			sound.emit("blink")
		"ping", "homing", "stroke", "ball", "clone", "compile":
			Skills.begin(self, f, m)
		"glyph":
			Ultimates.shoot_glyph(self, f)
		"gone":
			say(f, "No such file")
			sound.emit("error")
		"evade":
			say(f, "EVADE")
			sound.emit("whoosh")
			burst(Vector3(f.pos.x, f.pos.y + 0.9, 0.5), Color(0.4, 1, 0.6), 18, 1.3)
		"breach":
			strike(f, Ultimates.BREACH_HIT, f.facing, true)
			say(foe, "SIGABRT")
		"undo":
			var had := f.hp
			var from := f.undo()
			for i in 7:
				var at := from.lerp(f.pos, i / 6.0)
				burst(Vector3(at.x, at.y + 0.9, 0), Color(0.8, 0.75, 0.6), 4, 0.5)
			var who := fighters.find(f)
			combo_text[who] = "UNDO  +%d" % (f.hp - had)
			combo_age[who] = 0
			sound.emit("undo")

func add_thing(kind: String, node: Node3D, data: Dictionary) -> void:
	add_child(node)
	data.kind = kind
	data.node = node
	things.append(data)
	node.position = Vector3(data.pos.x, data.pos.y, 0)

func step_things() -> void:
	for t in things.duplicate():
		t.life -= 1
		var foe := foe_of(t.owner)
		if t.has("on") and not t.on.on:   # what it was lying on is gone
			t.life = 0
		match t.kind:
			"lob":
				t.vel.y -= 22.0 * Fighter.DT
				t.pos += t.vel * Fighter.DT
				t.node.position = Vector3(t.pos.x, t.pos.y, 0)
				var ground := arena.landed(t.pos, 0.1, t.vel.y <= 0.0) != null
				var ducking: bool = foe.state == "attack" and foe.move.get("ducks", false)
				var touch := phase == "fight" and not ducking and foe.invuln == 0 and Rect2(t.pos - Vector2(0.24, 0.24), Vector2(0.48, 0.48)).intersects(foe.hurtbox())
				if ground or touch:
					splash(t, foe)
					t.life = 0
			"program":
				# Launched one after another; those left are lost if Gnu gets hit.
				if t.delay > 0:
					t.delay -= 1
					if t.owner.state != "attack":
						t.life = 0
					elif t.delay == 0:
						t.pos = t.owner.pos + Vector2(t.owner.facing * 0.6, 1.3)
						t.node.visible = true
						sound.emit("whoosh")
				else:
					t.vel.y -= 20.0 * Fighter.DT
					t.pos += t.vel * Fighter.DT
					t.node.position = Vector3(t.pos.x, t.pos.y, 0)
					t.node.rotation.z = sin(t.life * 0.2) * 0.35
					var low := phase == "fight" and Rect2(t.pos - Vector2(0.2, 0.15), Vector2(0.4, 0.3)).intersects(foe.hurtbox())
					if low and strike(foe, t.move, 1 if t.vel.x > 0 else -1) != "miss":
						t.life = 0
					elif arena.landed(t.pos, 0.1, t.vel.y <= 0.0):
						burst(Vector3(t.pos.x, t.pos.y, 0.2), Color(0.7, 0.7, 0.7), 4, 0.5)
						t.life = 0
			"puddle":
				var over: bool = foe.grounded and absf(foe.pos.x - t.pos.x) < 1.3 and absf(foe.pos.y - t.pos.y) < 0.3
				if over and phase == "fight" and foe.state != "ko":
					foe.slowed = 6
					t.sting += 1
					if t.sting % 40 == 0 and foe.hp > 1:   # stings but never kills
						foe.hp -= 1
						foe.rig.flash = 0.4
				t.node.scale = Vector3.ONE * clampf(minf((300 - t.life) / 8.0, t.life / 40.0), 0.01, 1.0)
			"cube":
				t.age += 1
				var rise := clampf((t.age - 30) / 5.0, 0, 1) * clampf(t.life / 12.0, 0, 1)
				Fx.pose_cube(t.node, rise, t.age)
				if t.age >= 31 and t.age <= 38 and not t.done and phase == "fight":
					if t.age == 31:
						shake = maxf(shake, 0.12)
						sound.emit("cube")
					if Rect2(t.pos - Vector2(0.7, 0), Vector2(1.4, 1.4)).intersects(foe.hurtbox()):
						t.done = true
						strike(foe, t.move, signi(int(signf(foe.pos.x - t.owner.pos.x))) if foe.pos.x != t.owner.pos.x else 1)
			"logo":
				t.age += 1
				if t.age <= LOGO_DELAY:
					var goal := arena.nearest(foe.pos, 0.0)
					t.pos.x = lerpf(t.pos.x, goal.x, 0.12)
					t.ground = goal.y
				var fall := clampf((t.age - LOGO_DELAY) / float(LOGO_FALL), 0, 1)
				var ground: float = t.ground
				t.pos.y = lerpf(ground + 5.2 + maxf(0, 20 - t.age) * 0.3, ground, fall * fall)
				t.node.position = Vector3(t.pos.x, t.pos.y, 0)
				Fx.pose_logo(t.node, t.pos.y - ground, clampf(t.life / 15.0, 0, 1))
				if t.age >= LOGO_DELAY + LOGO_FALL - 4 and not t.done and phase == "fight":
					if Rect2(t.pos - Vector2(1.7, 0), Vector2(3.4, 1.4)).intersects(foe.hurtbox()):
						t.done = strike(foe, t.move, 1 if foe.pos.x >= t.pos.x else -1) != "miss"
				if t.age == LOGO_DELAY + LOGO_FALL:
					t.done = true
					shake = 0.55
					sound.emit("boom")
					for i in 9:
						burst(Vector3(t.pos.x - 2.0 + i * 0.5, ground + 0.1, 0.6), Color(0.85, 0.8, 0.75), 5, 1.1)
					var under := arena.floor_under(t.pos.x, ground)
					if under:   # small enough not to hang over an edge
						var wide := minf(4.6, minf(under.wide(), under.deep) * 0.95)
						var x: float = clampf(t.pos.x, under.left() + wide / 2, under.right() - wide / 2)
						add_thing("crack", Fx.decal("crack", wide, Color.WHITE), {"owner": t.owner, "pos": Vector2(x, under.top + 0.015), "life": 300, "on": under})
			"crack":
				t.node.material_override.albedo_color.a = clampf(t.life / 60.0, 0, 1)
			"ping", "homing", "stroke", "prim", "clone", "package":
				Skills.step(self, t, foe)
			_:
				Ultimates.step_thing(self, t, foe)
	# Fire is drawn from the attack itself.
	for f in fighters:
		f.marker = Skills.marker(self, f)
		f.incoming = things.any(func(q): return q.owner != f and q.kind in ["runner", "program", "message", "ping", "homing", "prim", "package"] and q.get("vel", Vector2.ONE) != Vector2.ZERO and absf(q.pos.x - f.pos.x) < 2.6)
		f.orbit = things.filter(func(q): return q.kind == "glyph" and q.owner == f and q.held and q.life > 0).size()
		f.glyph_in = Fighter.NO_GLYPH
		for q in things:
			if q.kind == "glyph" and q.owner != f and q.life > 0 and not q.held:
				f.glyph_in = mini(f.glyph_in, Ultimates.glyph_time(q, f))
			elif q.kind == "package" and q.owner != f and q.life > 0 and not q.held:
				f.glyph_in = mini(f.glyph_in, Skills.package_time(q, f))
		if f.is_active() and f.move.has("fire") and f.frame % 2 == 0:
			var from := Vector3(f.pos.x + f.facing * 0.5, f.pos.y + 1.25, 0.1)
			Fx.flame(self, from, from + Vector3(f.facing * rng.randf_range(2.2, 2.9), rng.randf_range(-0.6, 0.35), rng.randf_range(-0.3, 0.3)))
	for t in things.filter(func(q): return q.life <= 0):
		t.node.queue_free()
	things = things.filter(func(q): return q.life > 0)

func splash(t: Dictionary, foe: Fighter) -> void:
	var at := Vector3(t.pos.x, maxf(t.pos.y, 0.2), 0.3)
	burst(at, t.color, 22, 1.8)
	sound.emit("splash")
	var radius := 0.7
	if phase == "fight" and Rect2(t.pos - Vector2(radius, radius), Vector2(radius, radius) * 2).intersects(foe.hurtbox()):
		strike(foe, t.move, 1 if foe.pos.x >= t.owner.pos.x else -1)
	var under := arena.floor_under(t.pos.x, t.pos.y + 0.5)
	if under and t.pos.y - under.top < 2.2:
		for old in things:
			if old.kind == "puddle" and old.owner == t.owner and t.owner.multi == 0:
				old.life = mini(old.life, 20)
		var edge := minf(1.1, under.wide() / 2)
		add_thing("puddle", Fx.puddle(t.color), {"owner": t.owner, "pos": Vector2(clampf(t.pos.x, under.left() + edge, under.right() - edge), under.top + 0.02), "life": 300, "sting": 0, "on": under})

# Places the CPU should avoid, as [x, how far to stay away].
func danger_for(f: Fighter) -> Array:
	var out := []
	for t in things:
		if t.owner != f and t.kind in ["cube", "logo", "puddle", "drip", "shape", "line"] and not t.get("done", false):
			out.append([t.pos.x, 1.6])
	var foe := foe_of(f)
	if foe.depth != 0.0 and boot > 0.75:   # Xue is about to come out of TTY3
		out.append([foe.pos.x, 1.6])
	return out + arena.danger(f)

func burst(at: Vector3, color: Color, count: int, size: float) -> void:
	Fx.burst(self, at, color, count, size)

func present() -> void:
	arena.draw()
	if home:
		for t in things:
			if t.has("on"):   # what lies on a sheet of paper is no wider than that
				t.node.scale.z = Arena.FLAT
	for i in 2:
		var f: Fighter = fighters[i]
		if freeze == 0:
			f.draw()
		var full := f.evade / float(Fighter.EVADE_TIME)
		for q in bars[i]:
			q.visible = not f.hidden and f.depth == 0.0 and f.state not in ["ko", "win"]
			q.position = Vector3(f.pos.x, f.pos.y - 0.2, 0.5)
		bars[i][0].scale = Vector3(1.06, 0.15, 1)
		bars[i][1].scale = Vector3(maxf(full, 0.001), 0.09, 1)
		bars[i][1].position.x -= (1.0 - full) / 2
		var glow := full >= 1.0 and (not f.can_evade() or int(clock * 12) % 2 == 0)   # blinks when it would help now
		bars[i][1].material_override.albedo_color = Color(0.3, 1, 0.5) if glow else (Color.WHITE if full >= 1.0 else Color(0.6, 0.6, 0.6))
		notes[i].visible = f.pledge > 0 or f.root > 0 or f.mangled > 0 or f.armed > 0 or f.rolled > 0 or f.pounce > 0 or f.queued > 0 or f.multi > 0 or f.held > 0 or f.use_left > 0 or (recompile > 0 and f.id == "larry")
		if f.mangled > 0:
			notes[i].text = "config edited  %d" % ceili(f.mangled / 60.0)
			notes[i].modulate = foe_of(f).info.color
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		if f.root > 0:
			notes[i].text = "root #  %d" % ceili(f.root / 60.0)
			if f.has_root_ult():
				notes[i].text = "%s: %s\n" % [glyphs[i].call("special"), f.info.root[0]] + notes[i].text
			notes[i].modulate = Color(1, 0.35, 0.3)
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		for q in [[f.pounce, "pounce: when they attack  %d", f], [f.rolled, "rolled up  %d", foe_of(f)], [f.multi, "Multibrush x6  %d", f]]:
			if q[0] > 0:
				notes[i].text = q[1] % ceili(q[0] / 60.0)
				notes[i].modulate = q[2].info.color
				notes[i].position = Vector3(f.pos.x, f.pos.y + (1.3 if f.rolled > 0 else 2.15), 0.3)
		if f.queued > 0:
			notes[i].text = "Waiting (QR: %d)" % int(f.queued * 4.94)
			notes[i].modulate = foe_of(f).info.color
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		if f.armed > 0:
			notes[i].text = "# %s  %d" % [f.info.root[0], ceili(f.armed / 60.0)]
			notes[i].modulate = Color(1, 0.15, 0.1) if f.id == "tux" else f.info.color
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		if recompile > 0 and f.id == "larry":
			notes[i].text = "[%3d%%] emerge %s" % [mini(100 - recompile * 100 / WORLD_TIME, 99), next_map]
			notes[i].modulate = Color(0.5, 1, 0.5)
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		elif f.use_left > 0:
			notes[i].text = "USE=\"%s%s\"  %d" % ["+" if f.use_on else "-", f.use, ceili(f.use_left / 60.0)]
			notes[i].modulate = Color(0.5, 1, 0.5) if f.use_on else Color(1, 0.35, 0.3)
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		if f.held > 0:
			notes[i].text = "D: %.2f m, %.2f m" % [f.pos.x, f.pos.y]
			notes[i].modulate = Color(1, 0.6, 0.2)
			notes[i].position = Vector3(f.pos.x, f.pos.y + 1.7, 0.3)
		if f.pledge > 0:
			notes[i].text = "pledge(\"stdio\")  %d" % ceili(f.pledge / 60.0)
			notes[i].modulate = Color(1, 0.9, 0.2) if f.pledge_rest == 0 else Color(1, 0.3, 0.25)
			notes[i].position = Vector3(f.pos.x, f.pos.y + 2.15, 0.3)
		var keys: Array = f.ult.prompt() if f.ult else f.queue.slice(0, 3).map(func(e): return [e[1], false])   # or what waits in the queue
		var next := keys.find_custom(func(k): return not k[1])
		for n in 3:
			var l: Label3D = prompts[i][n]
			l.visible = n < keys.size()
			if l.visible:
				var done: bool = keys[n][1]
				l.text = "✓" if done else glyphs[i].call(keys[n][0])
				l.modulate = Color(1, 1, 1, 0.6) if done else BUTTON_COLORS[keys[n][0]]
				l.scale = Vector3.ONE * (1.35 if n == next else 0.9) * minf(1.0, 2.0 / l.text.length())   # long names of keys
				l.position = Vector3(f.pos.x + (n - (keys.size() - 1) / 2.0) * 0.62, f.pos.y + 2.55, 0.3)
	shake = move_toward(shake, 0, 0.012)
