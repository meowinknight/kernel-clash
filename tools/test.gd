extends Node
# Headless checks; tools/test.sh runs all parts at once.
# ./godot --headless res://tools/test.tscn -- rules | flow | online | sync SHARD SHARDS | cpu SHARD SHARDS
var d: Duel
var a: Fighter
var b: Fighter
var failed := 0

func check(what: String, ok: bool) -> void:
	print("ok   " if ok else "FAIL ", what)
	failed += int(not ok)

func run(n: int, x := {}, y := {}) -> void:
	for i in n:
		d.tick(x, y)

# A fresh match with the round under way and the fighters at the given places.
func fight(p1: String, p2: String, ax := -0.55, bx := 0.55, map := "Gray") -> void:
	if d:
		d.free()
	d = Duel.new()
	d.arena = Maps.make(map)
	d.arena.rng.seed = hash(p1 + p2)
	add_child(d)
	d.setup([p1, p2])
	d.rng.seed = 3
	a = d.fighters[0]
	b = d.fighters[1]
	run(90)
	a.pos.x = ax
	b.pos.x = bx

# A fight in which player 1 has just started their ultimate.
func ultimate(p1: String, p2: String, ax: float, bx: float, pick := 0) -> void:
	fight(p1, p2, ax, bx)
	a.ult_pick = pick
	a.meter = Fighter.MAX_METER
	press("special")

func press(k: String, y := {}) -> void:
	d.tick({k: true}, y)

func _ready() -> void:
	Fx.enabled = false
	var args := OS.get_cmdline_user_args()
	if args[0] == "cpu":
		matchups(int(args[1]), int(args[2]))
	elif args[0] == "flow":
		await flow()
	elif args[0] == "sync":
		sync(int(args[1]), int(args[2]))
	elif args[0] == "online":
		await online()
	else:
		rules()
	print("FAILED: %d" % failed)
	if d:
		d.free()
	await get_tree().create_timer(0.3).timeout   # music needs a moment to stop
	get_tree().quit(mini(failed, 1))

func rules() -> void:
	for id in Roster.ORDER:   # a loose hand or foot would stay behind when the limb moves
		var rig := Rig.new()
		add_child(rig)
		rig.setup(id)
		var loose := []
		for limb in ["arm_l", "arm_r", "leg_l", "leg_r"]:
			for part in rig.info[limb]:
				var at := rig.bone(part[1])
				while at >= 0 and at != rig.bone(part[0]):
					at = rig.skel.get_bone_parent(at)
				if at < 0:
					loose.append(part[1])
		check("%s: arms and legs are in one piece %s" % [id, loose if loose else ""], loose.is_empty())
		rig.free()
	for id in Roster.ORDER:
		for m in ["light", "heavy"]:
			if m == "heavy" and Roster.DATA[id].has("skill"):
				continue
			fight(id, "tux")
			press(m)
			run(60)
			check("%s %s hits once" % [id, m], b.hp == 100 - Roster.DATA[id][m].damage)
	fight("tux", "gnu", -3, 3)
	press("heavy")
	run(60)
	check("out of range attack misses", b.hp == 100)
	fight("puffy", "konqi")
	press("heavy", {"block": true})
	run(60, {}, {"block": true})
	check("block gives chip damage only", b.hp == 98 and b.guard < Fighter.MAX_GUARD)
	b.guard = 5
	b.pos.x = a.pos.x + 1.1
	press("heavy", {"block": true})
	run(24, {}, {"block": true})
	check("an empty guard bar stuns", b.state == "dizzy")
	# ---- parries ----
	for early in [0, 7, 8]:   # frames between pressing block and the hit
		fight("puffy", "konqi")
		press("heavy")
		while a.frame < a.move.startup - early: run(1)   # it lands the frame after the startup
		run(early + 1, {}, {"block": true})
		if early < 8:
			check("parry: block pressed %d frames early parries" % early, b.hp == 100 and b.guard == Fighter.MAX_GUARD and a.hp == 94 and a.state == "dizzy")
		else:
			check("parry: 8 frames early is only a block", b.hp == 98 and a.hp == 100 and b.state == "blockstun")
	fight("puffy", "konqi")
	press("heavy")
	while a.frame < a.move.startup: run(1)
	run(1, {}, {"block": true})
	while d.freeze > 0: run(1)
	press("heavy", {"heavy": true})
	run(25)
	check("parry: the attacker is stunned long enough to be punished", a.hp < 94 and b.hp == 100)
	fight("puffy", "konqi")
	press("heavy", {"block": true})
	run(2)
	while a.frame < a.move.startup: run(1)
	run(1, {}, {"block": true})
	check("parry: mashing block does not work", a.hp == 100 and b.hp == 98)
	fight("puffy", "konqi")
	b.blocking = true
	b.parry_left = 3
	b.facing = -b.facing
	d.strike(b, a.info.heavy, 1)
	check("parry: also from behind", b.hp == 100)
	b.blocking = true
	b.parry_left = 3
	d.strike(b, {"damage": 14, "stun": 30, "push": Vector2(5, 11)}, 1, true)
	check("parry: also what cannot be blocked", b.hp == 100 and b.state == "free")
	run(1)
	run(12)
	run(1, {}, {"block": true})
	check("parry: a success resets the cooldown", b.parry_left > 0)
	for id in ["emule", "pidgin", "tux", "xue"]:   # the multi-hit ultimates: time the first, hold through the rest
		ultimate(id, "gnu", -4, 1)
		if id == "tux":
			for n in 3:
				press("light")
		var left := 600
		while left > 0 and not (id == "xue" and b.tell != Fighter.NO_TELL and (a.ult.t - 1) % 46 >= 41) and not (id != "xue" and d.things.any(func(t): return t.node.visible and t.get("delay", 0) <= 0 and b.hurtbox().grow(0.5).has_point(t.pos + Vector2(0, 0.3)))):
			run(1)
			left -= 1
		run(260, {}, {"block": true})
		check("parry: %s ultimate, holding after the first (%d health)" % [id, b.hp], b.hp == 100 and left > 0)
	check("parry: catching Xue's shadow stuns her", a.hp == 94 and a.ult == null)
	fight("tux", "gnu", -4, 1)
	b.blocking = true
	b.parry_left = 3
	d.strike(b, a.info.heavy, 1)
	while d.freeze > 0: run(1, {}, {"block": true})
	run(5, {}, {"block": true})
	check("parry: holding keeps the window open", b.parry_left > 20)
	run(1)
	check("parry: letting go closes it", b.parry_left == 0)
	fight("konqi", "tux", -2, 2)
	a.meter = Fighter.MAX_METER
	press("special")
	run(21)
	run(8, {}, {"block": true})
	check("parry: even Konqi's popups", b.locks == 0 and a.state == "dizzy")
	fight("gnu", "tux", -3, 1)
	press("special")
	while not d.things.any(func(t): return t.node.visible and b.hurtbox().grow(0.4).has_point(t.pos)): run(1)
	run(60, {}, {"block": true})
	check("parry: projectiles vanish, the thrower is not hurt (%d and %d health, %s, %d left)" % [b.hp, a.hp, a.state, d.things.size()], b.hp >= 98 and a.hp == 100 and a.state == "free")
	fight("tux", "gnu", -3, 3)
	a.meter = Fighter.MAX_METER
	press("normal")
	check("the other special button saves a full meter", a.state == "attack" and a.move == a.info.special and a.meter == Fighter.MAX_METER)
	run(90)
	press("special")
	check("and the special button still does the ultimate", a.state == "ult")

	fight("puffy", "konqi")
	press("light")
	while not a.connected: run(1)
	press("heavy")
	run(40)
	check("light cancels into heavy, with combo scaling", b.hp == 100 - 5 - roundi(12 * 0.85))
	fight("tux", "konqi", -2, 2)
	press("jump")
	run(12)
	press("jump")
	check("double jump", a.vel.y > 10)
	run(3)
	press("jump")
	check("no triple jump", a.vel.y < 11)
	run(120)
	check("lands on the island", a.grounded and a.pos.y == 0)
	fight("tux", "konqi", -1, 1)
	press("dash")
	run(1)
	check("dash dodges", a.state == "dash" and a.take(b.info.light, -1) == "miss")
	fight("tux", "konqi", -6.2, 3)
	run(22, {"x": -1.0})
	check("walking off the ledge falls", a.pos.y < 0)
	run(80)
	check("a fall costs 20 health", a.hp == 80)

	# ---- specials ----
	fight("tux", "konqi", -2.5, 1)
	press("special")
	run(45)
	check("tux: belly slide crosses the gap and launches", b.hp == 89 and b.pos.y > 0)
	fight("tux", "kiki", -2.5, 1)
	d.add_thing("lob", Node3D.new(), {"owner": b, "move": b.info.special, "color": Color.RED, "pos": Vector2(-1, 1.15), "vel": Vector2(-2, 3.0), "life": 10})
	a.pos.x = -1.4
	press("special")
	run(9)
	check("tux: slide passes under projectiles", a.hp == 100)

	fight("gnu", "tux", -3, 1)
	press("special")
	run(14)
	check("gnu: lobs a volley of programs", d.things.size() == Duel.VOLLEY)
	run(90)
	check("gnu: several of them hit for a little each (%d damage)" % (100 - b.hp), b.hp < 97 and b.hp >= 84 and d.things.is_empty())
	fight("konqi", "tux", -1, 1)
	press("special")
	run(100)
	check("konqi: fire hits several times (%d damage)" % (100 - b.hp), b.hp <= 92 and b.hp >= 75)
	fight("kiki", "tux", -2, 2)
	press("special")
	run(80)
	var puddles := d.things.filter(func(t): return t.kind == "puddle")
	check("kiki: paint leaves a puddle", puddles.size() == 1)
	b.pos.x = puddles[0].pos.x
	b.enter("free")
	var hp := b.hp
	run(90)
	check("kiki: the puddle slows and stings", b.slowed > 0 and b.hp < hp)
	fight("suzanne", "tux", -3, 2)
	press("special")
	run(65)
	check("suzanne: the cube hits a foe who stays", b.hp == 88)
	fight("suzanne", "tux", -3, 1)
	press("special")
	run(20)
	run(45, {}, {"x": 1.0})
	check("suzanne: the cube can be dodged", b.hp == 100)
	fight("wilber", "tux", -4, 4)
	run(160)
	a.hp = 60
	a.pos.x = 0
	run(30)
	press("special")
	run(20)
	check("wilber: undo restores place and at most 25 health", a.hp == 85 and a.pos.x < -3.5)
	fight("xue", "tux", -3, 2)
	press("special")
	run(13)
	check("xue: blinks behind the foe", a.pos.x > b.pos.x and a.facing == -1)
	run(30)
	check("xue: and strikes", b.hp == 92)

	# ---- ultimates ----
	for id in Roster.ORDER:
		for pick in Roster.DATA[id].ults.size():
			ultimate(id, "tux", -3, 3, pick)
			b.pos.x = a.pos.x + 1.0
			run(4)
			b.take(a.info.heavy, -1)
			var twice := a.vel
			var ok: bool = a.state == "ult"
			a.take(b.info.heavy, -1)
			var hit := a.vel
			fight(id, "tux")
			a.take(b.info.heavy, -1)
			check("%s ultimate %d: interrupting doubles the knockback" % [id, pick + 1], ok and hit.is_equal_approx(a.vel * 2.0) and twice.length() < 1.0)
	fight("tux", "gnu", -3, 3)
	a.meter = 99
	press("special")
	check("no ultimate without a full meter", a.state == "attack")
	fight("gnu", "konqi")
	press("heavy")
	run(40)
	check("damage fills both meters", a.meter > 10 and b.meter > 8)

	ultimate("gnu", "tux", -3, 3)
	for n in 3:
		press("light")
		run(3)
	run(150)
	check("gnu: mashing drops the logo", b.hp == 70)
	check("gnu: it leaves a crack in the ground", d.things.any(func(t): return t.kind == "crack"))
	run(330)
	check("gnu: which fades away", d.things.is_empty())
	ultimate("gnu", "tux", -3, 3)
	run(26)
	var glow: Node3D = a.ult.node
	check("gnu: glows while meditating", glow.get_parent() == a and glow.modulate.a > 0.5)
	press("light")
	run(180)
	check("gnu: too few presses fizzle", b.hp == 100 and a.ult == null)
	check("gnu: and the glow ends with it", not is_instance_valid(glow) or glow.is_queued_for_deletion())
	ultimate("tux", "gnu", -4, 1)
	for i in 3:
		press("light")
	check("tux: nothing comes out during the wind-up", d.things.is_empty())
	run(130)
	check("tux: 3 presses send 3 sliders (%d damage)" % (100 - b.hp), b.hp <= 84 and b.hp >= 76)
	ultimate("tux", "gnu", -4, 1)
	press("light")
	run(26)
	check("tux: one press sends one", d.things.size() == 1 and a.state == "ult")
	run(180)
	check("tux: he stops if the others never come", a.ult == null and b.hp == 92)
	garbage()
	ultimate("konqi", "tux", -2, 2)
	run(26)
	check("konqi: opens 3 windows", b.locks == 3)
	run(40, {}, {"x": 1.0, "jump": true, "heavy": true})
	check("konqi: the enemy cannot act", b.locks == 3 and b.pos.x < 2.1 and b.state == "free")
	for i in 3:
		run(13)
		press("jump", {"light": true})
	check("konqi: 3 presses close them", b.locks == 0)
	run(5, {}, {"x": 1.0})
	check("konqi: then control is back", b.vel.x > 1)
	ultimate("kiki", "tux", -3, 1)
	run(24)
	var from := a.pos.x
	run(30)
	check("kiki: the line moves on without steering", a.ult.points.size() == 30 and a.ult.at.x > from + 4)
	run(6, {"aim": Vector2(0, 1)})
	check("kiki: and follows the stick", a.ult.at.y > 1.05)
	press("light")
	check("kiki: the brush stroke follows the whole line", d.things.any(func(t): return t.kind == "line" and t.node.mesh.get_surface_count() == 1 and t.node.get_aabb().size.x > 4))
	check("kiki: drawing does no damage yet", b.hp == 100)
	run(20)
	check("kiki: finishing it cuts whoever is on it", b.hp == 76)
	ultimate("kiki", "tux", -3, 1)
	run(70)
	press("light")
	b.pos.x = -5
	b.pos.y = 0
	a.pos.x = 5
	run(20)
	check("kiki: stepping off the line avoids it", b.hp == 100)
	ultimate("suzanne", "tux", -3, 0)
	run(26)
	check("suzanne: three shapes", d.things.size() == 3)
	d.things[0].pos = b.pos + Vector2(0, 1)
	run(1)
	check("suzanne: contact hurts and the shape fades", b.hp == 90 and d.things[0].life <= 20)
	b.pos.x = -6.4
	run(330)
	check("suzanne: all shapes disappear", d.things.is_empty())
	ultimate("wilber", "tux", -3, 2)
	run(90)
	check("wilber: paint lands and covers the view", b.hp == 92 and b.paint > 0)
	run(180)
	check("wilber: for 3 seconds", b.paint == 0)
	ultimate("xue", "tux", -3, 1)
	run(24 + 23, {"x": 1.0})
	check("xue: the shadow shows the chosen side", b.tell == 1 and a.ult.node.visible and a.hidden)
	run(24, {"x": 1.0})
	while d.freeze > 0: run(1)
	check("xue: an unblocked strike hurts", b.hp == 93)
	run(170, {"x": 1.0})
	check("xue: four strikes in all, then she is back", b.hp == 72 and a.ult == null and not a.hidden and a.grounded)
	ultimate("xue", "tux", -3, 1)
	run(240, {"x": 1.0}, {"block": true, "x": 1.0})
	check("xue: blocking toward the shadow stops every strike", b.hp == 100)
	ultimate("xue", "tux", -3, 1, 1)
	press("light")
	run(40)
	check("xue: she waits for all 3 presses", a.state == "ult" and a.depth == 0)
	run(160)
	check("xue: and gives up if they never come", a.ult == null and a.depth == 0)
	ultimate("xue", "tux", -3, 1, 1)
	a.hp = 50
	for i in 3:
		press("light")
		run(2)
	check("xue: mashing 3 times works at any moment, even in the wind-up", a.ult.hits == 3)
	run(20)
	var began := a.pos.x
	run(60, {"x": 1.0, "y": 1.0})
	check("xue: she walks, holding up does not make her fly", a.pos.y == 0)
	check("xue: she is inside TTY3 and out of reach", a.depth < 0 and not a.hidden and d.boot > 0.3 and a.take(b.info.heavy, 1) == "miss")
	check("xue: and runs where she is steered", a.pos.x > began + 3)
	press("jump")
	run(10)
	var high := a.pos.y
	run(50)
	check("xue: she can jump in there and comes back down", high > 1 and a.pos.y == 0)
	var stay := a.pos.x
	run(20)
	check("xue: she stays put without input", is_equal_approx(a.pos.x, stay))
	b.pos.x = -5
	while a.ult: run(1)
	check("xue: she leaps out where she was, not at the enemy", absf(a.pos.x - stay) < 0.1 and a.depth == 0 and a.grounded and d.boot < 0)
	run(20)
	check("xue: healed, and misses an enemy who is elsewhere", a.hp == 62 and b.hp == 100)
	ultimate("xue", "tux", -3, 1, 1)
	for i in 3:
		press("light")
		run(2)
	while a.ult: run(1, {"x": clampf(b.pos.x - a.pos.x, -1, 1)})
	run(10)
	check("xue: landing on the enemy hits", b.hp == 84)

	# ---- directional and air attacks ----
	fight("tux", "gnu")
	d.tick({"heavy": true, "y": 1.0}, {})
	while b.state != "hit": run(1)
	check("up + heavy launches", b.vel.y > 10 and a.move.pose == "uppercut")
	while d.freeze > 0: run(1)
	press("jump")
	run(2)
	check("a landed launcher can be cancelled into a jump", not a.grounded)
	fight("tux", "gnu")
	press("jump")
	run(2)
	d.tick({"heavy": true, "y": 1.0}, {})
	run(1)
	check("keyboard: jump key + heavy at the same time also launches", a.grounded and a.move.pose == "uppercut")
	fight("tux", "gnu")
	d.tick({"heavy": true, "y": -1.0}, {})
	run(12, {}, {"block": true})
	check("down + heavy sweeps, and wears a block down faster", a.move.pose == "sweep" and b.guard < Fighter.MAX_GUARD - 15 and b.hp >= 98)
	fight("tux", "gnu", -0.5, 0.4)
	a.pos.y = 1.6
	a.grounded = false
	press("light")
	run(14)
	check("air light hits", b.hp == 95)
	run(40)
	check("landing ends an air attack", a.state == "free" and a.grounded)
	fight("gnu", "tux", -0.5, 0.4)
	a.pos.y = 3.0
	b.pos.y = 2.4
	a.grounded = false
	b.grounded = false
	a.vel.y = 6
	b.vel.y = 6
	press("heavy")
	while b.state != "hit": run(1)
	check("air heavy spikes the foe down", b.vel.y < -8)

	# ---- sudo pickup ----
	fight("tux", "gnu", -4, 4)
	d.pickups = true
	d.sudo_wait = 1
	run(60)
	check("sudo: the box lands on a floor", d.sudo != null and d.sudo.position.y < 0.5)
	a.pos.x = d.sudo.position.x
	run(2)
	check("sudo: touching it gives root", a.root > 0 and d.sudo == null)
	b.pos.x = a.pos.x + 1.1
	a.face(b)
	press("light")
	run(15)
	check("sudo: root does double damage", b.hp == 90)
	run(20)
	d.strike(a, b.info.heavy, -1)
	check("sudo: and cannot be knocked back", a.vel == Vector2.ZERO and a.state == "free" and a.hp == 86)

	# ---- Puffy, eMule, Pidgin ----
	fight("puffy", "tux", 0, -0.9)
	a.facing = 1
	a.move = a.info.special
	a.enter("attack")
	run(20)
	check("puffy: the spikes also hit behind him", b.hp == 89)
	fight("emule", "tux")
	press("special")
	while b.state != "hit": run(1)
	check("emule: the kick sends the foe flying", b.vel.x > 11)
	fight("pidgin", "tux", -3, 3)
	press("special")
	run(130)
	check("pidgin: homing messages arrive (%d damage)" % (100 - b.hp), b.hp <= 96 and b.hp >= 88 and d.things.is_empty())
	fight("pidgin", "tux", -2, 2)
	press("special")
	run(14)
	b.pos = Vector2(-1, 3.5)
	b.grounded = false
	b.vel = Vector2(0, 9)
	run(90)
	check("pidgin: and they turn after the foe", b.hp < 100)
	fight("pidgin", "tux", -2, 1)
	press("light")
	run(30)
	check("pidgin: light shoots", b.hp == 97)
	fight("pidgin", "tux", -4, 4)
	var highest := 0.0
	for n in 6:
		d.tick({"heavy": true, "y": 1.0}, {})
		for i in 14:
			run(1)
			highest = maxf(highest, a.pos.y)
	check("pidgin: flaps to %.1f m, 3 times" % highest, highest > 3.5 and highest < 13.0 and a.charges <= 0)
	run(200)
	check("pidgin: landing gives the flaps back", a.grounded and a.charges == 3)

	dummy()
	# ---- the training dummy's colour ----
	fight("gnu", "tux")
	d.training = true
	d.strike(b, a.info.light, 1)
	check("dummy: red on the first hit", b.tint == Duel.TRUE_COMBO)
	while d.freeze > 0: run(1)
	run(5)
	d.strike(b, a.info.light, 1)
	check("dummy: still red when hit during the stun", b.tint == Duel.TRUE_COMBO)
	while b.state == "hit": run(1)
	run(5)
	d.strike(b, a.info.light, 1)
	check("dummy: green after a gap", b.tint == Duel.ESCAPABLE)
	while b.state == "hit": run(1)
	run(Duel.COMBO_GAP + 2)
	check("dummy: normal again afterwards", b.tint.a == 0.0)

	# ---- evade ----
	fight("gnu", "tux")
	press("heavy")
	run(3)
	press("", {"dash": true})   # too early: this must not be kept for the stun
	b.enter("free")
	while b.state != "hit": run(1)
	while d.freeze > 0: run(1)
	run(3)
	check("evade: not by a press from before the hit", b.state == "hit" and b.evade == Fighter.EVADE_TIME)
	press("", {"dash": true})
	check("evade: breaks out of a stun", b.state in ["free", "dash"] and b.invuln > 20 and b.evade == 0 and b.vel.x > 5)
	b.invuln = 0
	d.strike(b, a.info.light, 1)
	while d.freeze > 0: run(1)
	press("", {"dash": true})
	run(1)
	check("evade: not again until the bar is full", b.state == "hit")
	run(Fighter.EVADE_TIME)
	check("evade: it fills in 10 seconds", b.evade == Fighter.EVADE_TIME)
	b.parried(1)
	press("", {"dash": true})
	check("evade: also out of a parry stun", b.state == "dash")

	# ---- class skills ----
	fight("tux", "gnu", -1.2, 1.0)
	press("heavy")
	while b.state != "hit": run(1)
	while d.freeze > 0: run(1)
	run(2)
	check("tux: pogo hits and bounces off", b.hp == 90 and a.vel.y > 5 and a.state == "free")
	press("heavy")
	run(40)
	check("tux: and can go again", b.hp < 90)
	fight("xue", "gnu", -1.2, 0.2)
	d.tick({"heavy": true, "x": 1.0}, {})
	run(30)
	check("xue: dashes through the foe", a.pos.x > b.pos.x and b.hp == 95)
	fight("xue", "gnu")
	b.facing = 1
	d.strike(b, a.info.light, 1, false, true)
	check("xue: more damage from behind", b.hp == 94)
	fight("kiki", "tux", -2, 0)
	d.tick({"heavy": true, "x": 1.0}, {})
	run(20)
	check("kiki: the stroke hits, once", b.hp == 92)
	run(30)
	check("kiki: and stays", b.hp == 92 and d.things.size() == 1)
	fight("kiki", "pidgin", -3, 3)
	press("heavy")
	run(12)
	press("", {"light": true})
	run(50)
	check("kiki: the stroke stops shots", a.hp == 100)
	fight("suzanne", "tux", -3, 1.5)
	press("heavy")
	run(35)
	check("suzanne: the shape waits", d.things.size() == 1 and b.hp == 100)
	press("light")
	run(40)
	check("suzanne: a hit sends it at the foe", b.hp == 90)
	fight("suzanne", "tux", -3, -1.2)
	press("heavy")
	run(35)
	a.pos.x = -4.5
	b.pos.x = -1.1
	b.enter("free")
	var left_hp := a.hp
	press("", {"light": true})
	run(40)
	check("suzanne: but the foe can send it back", a.hp == left_hp - 10)
	fight("wilber", "tux", -3, 2)
	press("heavy")
	run(30)
	a.pos.x = 1.0
	press("heavy")
	run(12)
	check("wilber: swaps with the clone, which strikes", a.pos.x < -2.5 and b.hp == 89)
	run(30)
	check("wilber: the clone is gone afterwards", d.things.is_empty())

	ultimate("puffy", "tux", -4, 0)
	run(30)
	check("pledge: starts", b.pledge > 0)
	run(30)
	press("", {"light": true})
	run(20, {}, {"x": 1.0})
	check("pledge: walking and light attacks are allowed", b.hp == 100)
	run(20)
	press("", {"jump": true})
	check("pledge: a jump is a violation", b.hp == 91 and b.state == "hit" and b.pos.y < 0.2)
	run(80)
	press("", {"heavy": true})
	run(80)
	press("", {"special": true})
	run(5)
	check("pledge: over after 3 violations", b.pledge == 0 and b.breaches == 3 and b.hp < 85)
	ultimate("puffy", "tux", -4, 0)
	run(24 + 310)
	check("pledge: or after 5 seconds", b.pledge == 0 and b.hp == 100)
	ultimate("emule", "tux", -4, 0)
	run(34)
	var ends := d.things.map(func(t): return t.dir)
	check("peers: come from both sides", 1 in ends and -1 in ends or d.things.size() == 1)
	run(230)
	check("peers: hurt whoever stays (%d damage)" % (100 - b.hp), b.hp <= 82 and b.hp >= 60 and d.things.is_empty())
	ultimate("pidgin", "tux", -4, 0)
	run(26)
	check("unread: 8 messages wait around the foe", d.things.size() == 8 and b.hp == 100)
	run(320)
	check("unread: and hit one by one (%d damage)" % (100 - b.hp), b.hp <= 85 and b.hp >= 60 and d.things.is_empty())
	ultimate("pidgin", "tux", -4, 0)
	run(320, {}, {"block": true, "x": 0.0})
	check("unread: blocking stops those from the front", b.hp > 100 - 8 * 5 * 0.8)

	# ---- Portage map ----
	fight("tux", "gnu", -6, 6, "Portage")
	var em: Emerge = d.arena
	em.force = "ok"
	while em.state != "build": run(1)
	a.pos.x = em.spot
	b.pos.x = em.spot + em.package[1] / 2 + 1.0
	while em.state != "installed": run(1)
	check("emerge: a finished package hurts whoever is under it", a.hp == 88 and b.hp == 100)
	check("emerge: and pushes them out of the block", absf(a.pos.x - em.spot) >= em.package[1] / 2 + 0.3)
	while d.freeze > 0: run(1)
	a.enter("free")
	a.vel = Vector2.ZERO
	a.grounded = false
	a.pos = Vector2(em.spot, 3)
	run(50)
	check("emerge: the block can be stood on", a.grounded and is_equal_approx(a.pos.y, em.package[2]))
	b.pos = Vector2(em.spot + em.package[1] / 2 + 1.0, 0)
	b.enter("free")
	run(40, {}, {"x": -1.0})
	check("emerge: its sides are solid", b.pos.x > em.spot + em.package[1] / 2 + 0.3 and b.pos.y == 0)
	while em.state == "installed": run(1)
	run(40)
	check("emerge: unmerging drops you back to the floor", a.pos.y == 0 and a.grounded)
	fight("tux", "gnu", -6, 6, "Portage")
	em = d.arena
	em.force = "fail"
	var heard := []
	d.sound.connect(func(id): heard.append(id))
	while em.state != "build": run(1)
	a.pos.x = em.spot
	b.pos.x = em.spot + (em.package[1] / 2 + 1.2) * (1 if em.spot < 0 else -1)
	while em.state == "build": run(1, {"block": true})
	check("emerge: a failed build launches you, even blocking", a.hp == 86 and a.vel.y > 8 and b.hp == 100)
	check("sound: a failed build plays the explosion, the rest is off", heard.count("explosion") == 1 and Sfx.has("explosion") and not Sfx.has("hit"))
	var songs := Maps.NAMES.map(func(m): return Maps.SONGS.get(m, "")) + [Sfx.MENU_SONG]
	check("music: every map and the menu have a song %s" % [songs.filter(func(s): return not Sfx.has_song(s))], songs.all(func(s): return Sfx.has_song(s) and Sfx.SONGS.has(s)))
	check("emerge: a failed build leaves no block", not em.solid().has_area())
	var fails := 0
	for i in 4000:
		fails += int(em.rng.randi() % Emerge.FAIL_ONE_IN == 0)
	check("emerge: builds fail 1 time in 4 (%.1f%%)" % (fails / 40.0), absf(fails / 4000.0 - 0.25) < 0.03)

	# ---- other maps ----
	for map in Maps.NAMES:
		fight("tux", "gnu", 0, 0, map)
		d.start_round()
		run(80)
		check("%s: both fighters start on a floor" % map, a.grounded and b.grounded and a.pos.y == a.floor.top and b.pos.y == b.floor.top and a.hp == 100)
	fight("tux", "gnu", -3.4, 0, "Kernel panic")
	d.arena.wait = 99999
	press("jump")
	run(12)
	press("jump")
	run(45)
	check("thin floors: jumped onto from below", a.grounded and is_equal_approx(a.pos.y, 1.9))
	run(1, {"y": -1.0, "jump": true})
	run(40)
	check("thin floors: down + jump drops through", a.grounded and a.pos.y == 0)

	fight("tux", "gnu", -1.7, 1.7, "Kernel panic")
	var kernel: Panic = d.arena
	kernel.wait = 0
	while kernel.state != "warn" or Panic.WARN - kernel.frame > 18: run(1)
	press("jump")
	while kernel.state != "panic" or kernel.frame < 12: run(1)
	check("panic: hurts who stands, not who jumps", a.hp == 100 and b.hp == 86)
	run(200)
	check("panic: over after a while, only one hit", kernel.state == "calm" and kernel.screen.is_empty() and b.hp == 86)

	fight("tux", "gnu", -4, 4, "Git merge")
	var git: Merge = d.arena
	git.frame = Merge.TOGETHER
	while git.state != "apart": run(1)
	check("merge: the branches carry whoever stands on them", is_equal_approx(a.pos.x, -4 - Merge.OUT) and is_equal_approx(b.pos.y, Merge.RISE) and a.grounded and b.grounded)
	check("merge: with a gap between them", git.top_at(0.0, 1.0) == Arena.NONE)
	git.frame = Merge.APART
	while git.state != "close": run(1)
	run(Merge.CLOSE - 1)
	a.pos.x = -0.5
	run(2)
	check("merge: standing on the seam is a conflict", a.hp == 86 and b.hp == 100 and git.state == "together")
	run(60)
	check("merge: and the platform is whole again", git.main.x1 == 0 and git.feature.x0 == 0 and b.pos.y == 0 and b.grounded)

	fight("tux", "gnu", -5, 0, "Dependency hell")
	var deps: Depends = d.arena
	deps.yank = 99999
	a.pos = Vector2(-4.5, 5)
	a.grounded = false
	run(40)
	check("depends: standing on curl", a.grounded and a.floor == deps.find("curl").floor)
	a.hp = 100
	d.strike(a, {"damage": 31, "stun": 5, "push": Vector2.ZERO}, 1)
	check("depends: damage breaks the package below", deps.find("curl").state == "shake" and deps.find("my-app").state == "shake" and deps.find("openssl").state == "ok")
	run(130)
	check("depends: it falls, and what needs it falls too", deps.find("curl").state == "gone" and deps.find("my-app").state == "gone" and deps.find("libpng").state == "ok" and a.floor == deps.find("openssl").floor)
	d.strike(b, {"damage": 31, "stun": 5, "push": Vector2.ZERO}, 1)
	check("depends: glibc never breaks", deps.find("glibc").state == "ok")
	run(560)
	check("depends: they are installed again", deps.pkgs.all(func(p): return p.state == "ok" and p.floor.on))

	fight("tux", "gnu", -1.5, 1.5, "Pipeline")
	d.start_round()
	run(90)
	var pipe: Pipeline = d.arena
	var stood := a.pos.x
	run(60)
	check("pipeline: the belt carries you", absf(a.pos.x - stood - Pipeline.SPEED) < 0.05 and a.grounded)
	run(120)
	check("pipeline: down to the next belt", a.pos.y == 0 or b.pos.y == 0)
	b.pos = Vector2(1.5, 5)
	b.grounded = false
	pipe.frame = Pipeline.FORWARD - 1
	run(60)
	stood = b.pos.x
	run(30)
	check("pipeline: and sometimes backwards", pipe.side == -1 and b.pos.x < stood - 0.5)
	fight("tux", "gnu", 5.5, -5, "Pipeline")
	a.pos.y = 0
	run(200)
	check("pipeline: /dev/null is a fall", a.hp == 80)

	fight("tux", "gnu", -2, 2, "Screensaver")
	var saver: Saver = d.arena
	saver.rest = [0, 0]
	saver.at = Vector2(-2, 1.9)
	saver.vel = Vector2.ZERO
	run(2)
	check("saver: touching the logo hurts, once", a.hp == 90 and b.hp == 100)
	saver.at = Vector2(5.5, 5.1)
	saver.vel = Vector2(3, 3)
	run(40)
	check("saver: a perfect corner fills both meters", a.meter == Fighter.MAX_METER and b.meter == Fighter.MAX_METER)
	check("saver: and it bounces back", saver.vel.x < 0 and saver.vel.y < 0)
	saver.at = Vector2(0, 4)
	saver.vel = Vector2(3.3, -2.1)
	var out := false
	for i in 3000:
		saver.tick(d)
		out = out or not Saver.AREA.grow(0.01).encloses(saver.box())
	check("saver: never leaves the screen area", not out)

	# ---- rounds ----
	fight("tux", "gnu")
	b.hp = 5
	press("light")
	run(30)
	check("a K.O. scores the round", d.phase == "over" and d.wins == [1, 0])
	run(300)
	b.pos.x = a.pos.x + 1.1
	b.hp = 5
	press("light")
	run(240)
	check("two rounds win the match", d.phase == "match")
	fight("tux", "gnu", -3, 3)
	d.time_left = 5
	run(10)
	check("time out with equal health is a draw", d.last_result == "DRAW" and d.wins == [0, 0])

	# ---- devices ----
	var c := Controls.new(0)
	c.forced_pad = 5
	for button in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_DOWN]:
		var e := InputEventJoypadButton.new()
		e.device = 5
		e.button_index = button
		e.pressed = true
		Input.parse_input_event(e)
	var trigger := InputEventJoypadMotion.new()
	trigger.device = 5
	trigger.axis = JOY_AXIS_TRIGGER_LEFT
	trigger.axis_value = 1.0
	Input.parse_input_event(trigger)
	Input.flush_buffered_events()
	var got := c.human()
	check("gamepad attacks map correctly", got.jump and got.light and got.heavy and got.special and got.normal and got.dash and got.block)
	check("holding a button does not repeat it", not c.human().light)
	var nav := c.menu()
	check("gamepad works in menus", nav.ok and nav.back and nav.down and not c.menu().down)

# The real app: every mode and map starts, and the arcade ladder can be climbed to the end.
func flow() -> void:
	var app = load("res://main.tscn").instantiate()
	add_child(app)
	for c in app.controls:   # not the real controllers: whoever is playing would press buttons in here
		c.forced_pad = 99
	var step := func(n: int):
		for i in n:
			await get_tree().physics_frame
	await step.call(5)
	for m in app.MAPS.size():
		app.map = m
		app.mode = "cpu"
		app.picks = [m % 10, (m + 3) % 10]
		app.start_match()
		await step.call(130)
		check("app: a match runs on " + app.MAPS[m], app.screen == "fight" and app.duel.phase == "fight")
	app.mode = "training"
	app.start_match()
	await step.call(100)
	app.open_pause("Paused")
	check("training: the pause menu has the dummy's options", app.items.size() == 6)
	app.items[2].adjust.call(-2)   # always parries
	app.close_pause()
	await step.call(5)
	check("training: and they work", app.dummy.guard == 3 and app.duel.fighters[1].perfect and app.duel.fighters[1].blocking)
	app.start_match()
	await step.call(100)
	check("training: also in the next match", app.duel.fighters[1].perfect)
	app.show_select("arcade")
	app.picks[0] = 7
	app.locked[0] = true
	await step.call(3)
	check("arcade: starts after picking one fighter", app.screen == "fight" and app.ladder.size() == Roster.ORDER.size() - 1)
	app.duel.wins = [0, 2]
	app.duel.set_phase("match")
	await step.call(55)
	check("arcade: losing does not advance", app.beaten == 0 and app.items.size() == 2)
	app.items[0].action.call()
	var met := {}
	for n in Roster.ORDER.size() - 1:
		await step.call(3)
		met[app.picks[1]] = true
		app.duel.wins = [2, 0]
		app.duel.set_phase("match")
		await step.call(55)
		if n < Roster.ORDER.size() - 2:
			app.items[0].action.call()
	check("arcade: every other fighter is met once, then it is cleared", met.size() == Roster.ORDER.size() - 1 and not met.has(7) and app.ladder.is_empty() and app.beaten == met.size())
	app.show_title()
	await step.call(3)
	check("app: back to the title", app.screen == "title" and app.duel == null)
	app.queue_free()

# The training dummy's options.
func dummy() -> void:
	var brain := Controls.new(1)
	var start := func(does: String, guard: String, after: String, p := "gnu", q := "puffy", gap := 1.1) -> Dummy:
		fight(p, q, -gap / 2, gap / 2)
		d.training = true
		var it := Dummy.new()
		it.does = Dummy.DOES.find(does)
		it.guard = Dummy.GUARDS.find(guard)
		it.after = Dummy.AFTER.find(after)
		it.rng.seed = 5
		brain.rng.seed = 5
		return it
	var go := func(it: Dummy, n: int, x := {}) -> void:
		for i in n:
			d.tick(x if i == 0 else {}, it.command(d, b, a, brain) if d.freeze == 0 else {})
	for id in Roster.ORDER:   # every kind of attack against a dummy that always blocks or parries
		for k in ["light", "heavy", "normal"]:
			for guard in ["Always blocks", "Always parries"]:
				var it: Dummy = start.call("Stands", guard, "Nothing", id)
				go.call(it, 5)
				var got := {}
				d.sound.connect(func(s): got[s] = true)
				go.call(it, 75, {k: true})
				var bad: bool = got.has("hit") or got.has("heavy") or (got.has("block") if guard == "Always parries" else got.has("parry"))
				check("dummy: %s against %s %s" % [guard.to_lower(), id, k], not bad)
	var it: Dummy = start.call("Stands", "Off", "Nothing")
	go.call(it, 60, {"light": true})
	check("dummy: off means it is hit", b.hp == 94)
	it = start.call("Stands", "Blocks after first hit", "Nothing")
	go.call(it, 24, {"light": true})
	check("dummy: the first hit lands", b.hp == 94)
	b.pos.x = a.pos.x + 1.1
	go.call(it, 20, {"light": true})
	check("dummy: and a late second one is blocked", b.hp == 93)
	go.call(it, 150)
	b.pos.x = a.pos.x + 1.1
	go.call(it, 12, {"light": true})
	check("dummy: until the combo is over", b.hp == 94)
	it = start.call("Stands", "Off", "Evades")
	for n in 3:
		b.pos.x = a.pos.x + 1.1
		b.dash_wait = 0
		var dashed := false
		go.call(it, 1, {"light": true})
		for i in 25:
			go.call(it, 1)
			dashed = dashed or b.state == "dash"
		check("dummy: evades hit %d" % (n + 1), dashed)
		go.call(it, 60)
	it = start.call("Stands", "Always blocks", "Hits back")
	go.call(it, 60, {"heavy": true})
	check("dummy: hits back after a block", a.hp < 100 and b.hp >= 97)
	for does in ["Light attack", "Heavy attack", "Special", "Ultimate"]:
		it = start.call(does, "Off", "Nothing", "tux", "emule", 1.1)
		var times := [0]
		b.cue.connect(func(s): times[0] += int(s == ("bell" if does == "Ultimate" else "whoosh")))
		for n in 500:
			a.pos.x = -0.55
			go.call(it, 1)
		check("dummy: repeats its %s (%d times)" % [does.to_lower(), times[0]], times[0] >= 2)
	it = start.call("Walks", "Off", "Nothing", "tux", "gnu", 3.0)
	var places := {}
	for n in 600:
		go.call(it, 1)
		places[roundi(b.pos.x)] = true
	check("dummy: walks around without falling", places.size() >= 4 and b.hp == 100 and b.pos.y == 0.0)
	it = start.call("Jumps", "Off", "Nothing", "tux", "gnu", 3.0)
	var top := 0.0
	for n in 120:
		go.call(it, 1)
		top = maxf(top, b.pos.y)
	check("dummy: jumps", top > 1.0)
	it = start.call("Random", "Random", "Nothing")
	it.does = 0
	var answers := {}
	d.sound.connect(func(s): answers[s] = true)
	for n in 20:
		b.pos.x = a.pos.x + 1.1
		go.call(it, 80, {"light": true})
	check("dummy: random guard does all three", answers.has("hit") and answers.has("block") and answers.has("parry"))
	it = start.call("Fights back", "Off", "Nothing", "tux", "gnu", 3.0)
	var low := 100
	for n in 900:
		go.call(it, 1)
		low = mini(low, a.hp)
	check("dummy: fights back", low < 100)
	it = start.call("Ultimate", "Off", "Nothing", "gnu", "tux", 5.0)
	b.ult_pick = 1
	go.call(it, 700)
	low = 100
	for n in 300:
		go.call(it, 1)
		low = mini(low, a.hp)
	check("dummy: Tux also shoots what circles him", low < 100)
	ultimate("tux", "gnu", -3, 2, 1)
	d.training = true
	it = Dummy.new()
	it.guard = 3
	go.call(it, 40)
	go.call(it, 1, {"special": true})
	low = 100
	for n in 200:
		go.call(it, 1)
		low = mini(low, a.hp)   # he heals again
	check("dummy: always parries returns Tux's characters", b.hp == 100 and low == 90)

# Tux's character missiles, and parrying them back and forth.
func garbage() -> void:
	var flying := func(who): return d.things.filter(func(t): return t.kind == "glyph" and t.owner == who and not t.held)
	ultimate("tux", "gnu", -3, 2, 1)
	run(36)
	check("tux: 5 characters circle him, and he is free", d.things.size() == 5 and a.orbit == 5 and a.state == "free")
	var seen := {}
	for n in 20:
		run(1)
		seen[d.things[0].node.text] = true
	check("tux: and keep changing (%d signs in 20 frames)" % seen.size(), seen.size() >= 4)
	run(30, {"x": -1.0})
	run(200)
	check("tux: they follow him and wait", a.orbit == 5 and b.hp == 100 and d.things.all(func(q): return absf(q.pos.x - a.pos.x) < 1.3))
	press("special")
	run(10)
	check("tux: special shoots one", a.orbit == 4 and flying.call(a).size() == 1)
	run(90)
	check("tux: which hurts", b.hp == 93 and a.orbit == 4)
	a.meter = Fighter.MAX_METER
	press("special")
	run(20)
	check("tux: a full meter waits until they are used up", a.orbit == 3 and a.meter == Fighter.MAX_METER)
	press("normal")
	check("tux: the other special button still slides", a.move == a.info.special and a.orbit == 3)
	run(100)
	a.blocking = true
	a.facing = 1
	a.take(b.info.light, -1)
	run(2)
	check("tux: a blocked hit does not cancel them", a.orbit == 3)
	run(40)
	a.pos.x = -3.0
	b.pos.x = 3.0
	press("special")
	run(6)
	a.take(b.info.light, -1)
	run(2)
	check("tux: a hit loses those still circling, not the one in flight", a.orbit == 0 and flying.call(a).size() == 1 and d.things.size() == 1)
	ultimate("tux", "gnu", -3, 2, 1)
	for n in 300:
		run(1, {"special": a.orbit > 0 and n % 4 == 0})
	check("tux: mashing shoots all 5 (%d damage)" % (100 - b.hp), b.hp <= 80 and b.hp >= 60 and d.things.is_empty())
	ultimate("tux", "gnu", -3, 2, 1)
	for n in 300:
		run(1, {"special": a.orbit > 0 and n % 4 == 0}, {"block": true})
	check("tux: they can be blocked", b.hp == 95 and a.hp == 100 and d.things.is_empty())
	# Only one, shot right away.
	var serve := func() -> Dictionary:
		ultimate("tux", "gnu", -3, 2, 1)
		run(36)
		for t in d.things.slice(1):
			t.life = 0
		press("special")
		run(5)
		return d.things[0]
	# Press block just in time, and let go again after the parry.
	var answer := func(t: Dictionary, who: Fighter) -> bool:
		for n in 200:
			var near: bool = t.owner != who and who.glyph_in <= 4
			run(1, {"block": near and who == a}, {"block": near and who == b})
			if t.owner == who:
				return true
		return false
	var t: Dictionary = serve.call()
	check("glyph: a parry changes its owner", answer.call(t, b) and b.hp == 100 and t.vel.x < 0 and t.move.damage == 10)
	run(120)
	check("glyph: and it hits the one who sent it", a.hp == 90 and b.hp == 100 and d.things.is_empty())
	t = serve.call()
	var rally := 0
	var speeds := []
	for n in 12:
		if not answer.call(t, b if n % 2 == 0 else a):
			break
		rally += 1
		speeds.append(t.vel.length())
	check("glyph: a rally can go on (%d)" % rally, rally == 12 and a.hp == 100 and b.hp == 100)
	check("glyph: every parry adds damage (%d after 12), the speed has a limit" % t.move.damage, speeds[1] > speeds[0] and speeds[11] <= Ultimates.GLYPH_FASTEST + 0.01 and t.move.damage == 7 + 12 * Ultimates.GLYPH_GROWS and Ultimates.GLYPH_HIT.damage == 7)
	ultimate("tux", "gnu", -3, 2, 1)
	run(36)
	press("special")
	run(16)
	press("special")
	while b.glyph_in > 4: run(1)
	run(150, {"block": false}, {"block": true})
	check("glyph: holding block parries only the first", b.hp < 100 and b.hp == 99 and a.hp == 90)
	for level in 3:   # the CPU on both sides
		var longest := 0
		for n in 12:
			t = serve.call()
			var bots := [Controls.new(0), Controls.new(1)]
			for i in 2:
				bots[i].rng.seed = n * 2 + i
				bots[i].level = level
			while t.life > 0:
				d.tick(bots[0].cpu(a, b), bots[1].cpu(b, a))
			longest = maxi(longest, t.returns)
		print("     longest CPU rally, level %d: %d" % [level, longest])
		if level == 2:
			check("glyph: the hard CPU can keep up a rally", longest >= 2)

# Every fighter against every other, CPU driven.
func matchups(shard: int, shards: int) -> void:
	var pair := 0
	var wins := {}
	var stuck := []
	var longest := 0
	var ults := 0
	var parries := [0]
	var falls := {}
	for p in Roster.ORDER:
		for q in Roster.ORDER:
			if p == q:
				continue
			pair += 1
			if pair % shards != shard:
				continue
			fight(p, q, -2.6, 2.6, Maps.NAMES[(pair / shards) % Maps.NAMES.size()])
			a.ult_pick = pair % 2
			b.ult_pick = (pair / 2) % 2
			d.sound.connect(func(id): parries[0] += int(id == "parry"))
			var map: String = Maps.NAMES[(pair / shards) % Maps.NAMES.size()]
			falls[map] = falls.get(map, [0, 0])
			falls[map][1] += 1
			d.sound.connect(func(id): falls[map][0] += int(id == "fall"))
			var bots := [Controls.new(0), Controls.new(1)]
			for i in 2:
				bots[i].rng.seed = hash(p + q) + i
				bots[i].level = 2
			var n := 0
			while d.phase == "fight" and n < 9000:
				if d.freeze > 0:
					d.tick({}, {})
				else:
					d.tick(bots[0].cpu(a, b, d.danger_for(a)), bots[1].cpu(b, a, d.danger_for(b)))
				n += 1
				for i in 2:
					if d.fighters[i].state == "ult" and d.fighters[i].frame == 1:
						ults += 1
				if not a.pos.is_finite() or absf(a.pos.x) > 40 or absf(b.pos.x) > 40:
					n = 9000
			longest = maxi(longest, n)
			if n >= 9000:
				stuck.append(p + "/" + q)
			if a.hp != b.hp:
				var w: String = p if a.hp > b.hp else q
				wins[w] = wins.get(w, 0) + 1
	print("     falls per round: ", falls)
	check("CPU pairings %d/%d finish a round (longest %ds)" % [shard + 1, shards, longest / 60], stuck.is_empty())
	print("     wins: ", wins, "  per round: %.1f ultimates, %.1f parries" % [ults / float(pair) * shards, parries[0] / float(pair) * shards])

# Two games that only exchange inputs, over a bad connection: slow, uneven, and losing packets.
func sync(shard: int, shards: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11 + shard
	var print_of := 0
	for n in Roster.ORDER.size() * 2:
		if n % shards != shard:
			continue
		var ids := [Roster.ORDER[n % 10], Roster.ORDER[(n * 3 + 1 + n / 10) % 10]]
		var map: String = Maps.NAMES[n % Maps.NAMES.size()]
		var games := []
		var steps := []
		var bots := []
		for i in 2:
			var g := Duel.new()
			g.arena = Maps.make(map)
			g.match_seed = 1000 + n
			g.pickups = n % 2 == 0
			add_child(g)
			g.setup(ids, [n % 2, n / 2 % 2])
			games.append(g)
			steps.append(Lockstep.new(i, 4))
			bots.append(Controls.new(i))
			bots[i].rng.seed = n * 2 + i
			bots[i].level = 2
		var wire := []   # [arrives at, for whom, data]
		var sums := [{}, {}]
		var now := 0
		while now < 9000 and not games.all(func(g): return g.phase == "over"):
			now += 1
			for i in 2:
				if i == 1 and now < 25:   # starts late
					continue
				var g: Duel = games[i]
				if i == 0:   # only one of them draws a background
					g.arena.filler(dice)
				if g.phase != "over":
					var both: Array = steps[i].step(func(): return bots[i].cpu(g.fighters[i], g.fighters[1 - i], g.danger_for(g.fighters[i])))
					if not both.is_empty():
						g.tick(both[0], both[1])
						steps[i].note(g.checksum())
						sums[i][steps[i].frame] = g.checksum()
				var b := StreamPeerBuffer.new()
				steps[i].write(b)
				if dice.randf() > 0.15:
					wire.append([now + dice.randi_range(2, 7), 1 - i, b.data_array])
			for w in wire.filter(func(w): return w[0] <= now):
				var b := StreamPeerBuffer.new()
				b.data_array = w[2]
				steps[w[1]].read(b)
			wire = wire.filter(func(w): return w[0] > now)
		var played: int = steps[0].frame
		var what := "%s against %s on %s" % [ids[0], ids[1], map]
		check("sync: %s stays the same for %d frames" % [what, played], played > 90 and games[0].phase == "over" and sums[0] == sums[1] and not steps[0].split and not steps[1].split)
		check("sync: %s waits little (%d frames, delay %d and %d)" % [what, now - played, steps[0].delay, steps[1].delay], now - played < 60 + played * 0.1)
		print_of = hash([print_of, sums[0]])
		for g in games:
			g.free()
	print("     fingerprint: %x (must be the same on every system)" % print_of)

# Two whole apps in one process, connected through the real sockets but without the brokers.
func online() -> void:
	# ---- small parts ----
	for cmd in [{"x": 1.0, "y": -1.0, "aim": Vector2(-1, 1), "block": true, "dash": true}, {}, {"x": 0.5, "light": true, "normal": true}]:
		var back := Lockstep.unpack(Lockstep.pack(cmd))
		var same: bool = absf(back.x - cmd.get("x", 0.0)) < 0.01 and absf(back.y - cmd.get("y", 0.0)) < 0.01 and back.aim.distance_to(cmd.get("aim", Vector2.ZERO)) < 0.01
		check("online: an input survives packing %s" % [cmd], same and Lockstep.BUTTONS.all(func(k): return back[k] == cmd.get(k, false)))
	var off := 0.0
	for i in 2000:
		var x := (i - 1000) * 0.0137
		var v := Vector2(sin(i * 1.7), cos(i * 2.3)) * (0.1 + i % 7)
		off = maxf(off, maxf(absf(Exact.sine(x) - sin(x)), absf(Exact.cosine(x) - cos(x))))
		off = maxf(off, absf(angle_difference(Exact.angle(v), atan2(v.y, v.x))))
	for v in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(-1, 1), Vector2(1, -1)]:
		off = maxf(off, absf(angle_difference(Exact.angle(v), v.angle())) - 1e-6)
	check("online: own maths agree with the built-in ones (off by %.12f)" % off, off < 1e-9)
	var bad := Lockstep.new(0, 3)
	bad.note(0)
	bad.compare(30, 0, 1)
	bad.compare(30, 1, 2)
	check("online: two different games are noticed", bad.split)
	var n := Net.new()
	n.secret = n.crypto.generate_random_bytes(32)
	var box := n.seal("[[\"10.0.0.1\",5]]")
	check("online: addresses can be read again with the secret", n.unseal(box) == "[[\"10.0.0.1\",5]]" and "10.0" not in Marshalls.base64_to_raw(box).get_string_from_ascii())
	n.secret = n.crypto.generate_random_bytes(32)
	check("online: but not with another one", n.unseal(box) == "")
	n.state = "browse"
	for junk in ["", "[]", "{", "{\"name\":5}", "{\"name\":[1,2],\"map\":1,\"key\":\"x\"}", "{\"name\":[1,\"a\"],\"map\":1,\"key\":\"x\"}"]:
		n.on_message(n.root() + "lobby/0123456789abcdef", junk.to_utf8_buffer())
	check("online: broken lobbies are ignored", n.lobbies.is_empty())
	n.state = "off"

	var m := Mqtt.new("nowhere")
	m.addresses = ["127.0.0.1", "127.0.0.1"]   # nobody listens there
	m.knock()
	for i in 8000:   # Windows takes its time to say that nobody is there
		if m.state != "wait":
			m.poll()
			OS.delay_msec(1)
	check("online: a broker with only dead addresses is given up for now", m.state == "wait" and m.addresses.is_empty() and m.retry_at > Time.get_ticks_msec())

	# ---- names, and typing with a gamepad ----
	check("online: names lose what does not belong there", Net.read_name("  a\n\u202eb\u0301\u200b ") == "ab" and Net.read_name("\u200b ") == "Player" and Net.read_name("x".repeat(99)).length() == Net.LONGEST_NAME and Net.read_name("Mëw Ж 猫") == "Mëw Ж 猫")
	var pad := Controls.new(0)
	pad.forced_pad = 98
	var board := Typing.new()
	add_child(board)
	board.setup(pad, true, "", "ab", 8)
	var got := []
	board.done.connect(func(t): got.append(t))
	var tap := func(k):
		board.steer({k: true})
		board.steer({k: false})
	tap.call(JOY_BUTTON_Y)      # shift: a capital
	tap.call(JOY_BUTTON_A)      # q
	tap.call("right")
	tap.call(JOY_BUTTON_A)      # w
	tap.call(JOY_BUTTON_X)      # space
	tap.call("up")
	tap.call(JOY_BUTTON_A)      # 2
	check("typing: gamepad letters, shift and space (%s)" % board.field.text, board.field.text == "abQw 2")
	tap.call(JOY_BUTTON_B)
	tap.call("up")              # around to the last row
	check("typing: delete, and the edges wrap around", board.field.text == "abQw " and board.at.y == Typing.ROWS.size())
	for i in 60:
		board.steer({JOY_BUTTON_B: true})
	check("typing: holding delete empties it", board.field.text == "")
	board.steer({JOY_BUTTON_B: false})
	for i in 20:
		board.insert("x")
	check("typing: stops at the longest", board.field.text.length() == 8)
	tap.call(JOY_BUTTON_START)
	check("typing: start is done, once", got == ["xxxxxxxx"])
	board.free()

	# ---- two apps ----
	var apps := []
	for i in 2:
		var app = load("res://main.tscn").instantiate()
		add_child(app)
		for c in app.controls:
			c.forced_pad = 99
		apps.append(app)
	var both := func(f: Callable, most: int) -> bool:
		for i in most:
			if apps.all(f):
				return true
			await get_tree().physics_frame
		return apps.all(f)
	var secret := Crypto.new().generate_random_bytes(32)
	for i in 2:
		var net: Net = apps[i].online.net
		net.me = i
		net.name = ["Ann", "Bob"][i]
		net.them = ["Bob", "Ann"][i]
		apps[i].online.talk = true
		net.id = "%016x" % i
		net.open_udp()
		net.secret = secret
	for i in 2:
		apps[i].online.net.punch([["127.0.0.1", 9], ["127.0.0.1", apps[1 - i].online.net.udp.get_local_port()]])
		apps[i].screen = "waiting"
		apps[i].online.note = Ui.label(apps[i].ui, "", 20, Rect2())
		apps[i].menu(apps[i].ui, [["Cancel", null]].map(func(e): return [apps[i].fixed(e[0]), null]), 0, 0, Vector2.ZERO)
	check("online: both connect and choose fighters", await both.call(func(x): return x.screen == "select" and x.mode == "online", 200))
	check("online: both know the names", apps.all(func(x): return x.online.names == ["Ann", "Bob"]))
	for t in ["one", "two \u202e", "three"]:
		apps[0].online.say(t)
	apps[1].online.say("x".repeat(500))
	var texts := func(x) -> Array: return x.online.lines.filter(func(l): return l.who == 0).map(func(l): return l.text)
	check("chat: everything arrives once and in order", await both.call(func(x): return texts.call(x) == ["Ann: one", "Ann: two", "Ann: three"] and x.online.lines.any(func(l): return l.text == "Bob: " + "x".repeat(Online.LONGEST)), 300))
	apps[1].online.talk = false
	apps[0].online.say("hidden")
	await both.call(func(x): return x.online.unsent.is_empty(), 200)
	check("chat: nothing is shown when it is off", apps[0].online.unsent.is_empty() and not texts.call(apps[1]).has("Ann: hidden") and apps[1].online.shown_name("Ann") != "Ann")
	apps[1].online.talk = true
	apps[1].online.open_chat(false, "half a sen")
	apps[0].picks[0] = 1
	apps[1].picks[1] = 6
	apps[1].ult_picks[1] = 1
	for i in 2:
		apps[i].locked[i] = true
	check("online: the match starts", await both.call(func(x): return x.screen == "fight" and x.duel.phase == "fight", 400))
	check("online: with the same fighters", apps.all(func(x): return x.duel.fighters[0].id == Roster.ORDER[1] and x.duel.fighters[1].id == Roster.ORDER[6] and x.duel.fighters[1].ult_pick == 1))
	check("chat: a half-written message survives the start of the match", apps[1].online.typing != null and apps[1].online.typing.field.text == "half a sen" and apps[1].controls[0].deaf)
	apps[1].online.typing.finish(true)
	check("chat: and can be sent from the fight", await both.call(func(x): return x.online.lines.any(func(l): return l.text == "Bob: half a sen"), 200) and apps[1].online.typing == null and not apps[1].controls[0].deaf)
	# Garbage, signed and unsigned, changes nothing.
	var from: Net = apps[0].online.net
	for i in 300:
		var junk := from.crypto.generate_random_bytes(randi() % 60)
		from.send(16 + i % 6, PackedByteArray([1]) + junk if i % 6 != 2 else junk.slice(0, 20))
		from.udp.set_dest_address(from.peer[0], from.peer[1])
		from.udp.put_packet(junk)
	apps[1].open_pause("Menu")
	await both.call(func(_x): return false, 60)
	check("online: garbage is ignored and an open menu does not stop the fight", apps.all(func(x): return x.screen == "fight" and x.online.stage == "fight" and x.online.step.frame > 100) and absi(apps[0].online.step.frame - apps[1].online.step.frame) < 12)
	for x in apps:   # nobody plays, so let time run out quickly, at the same moment for both
		x.online.step.sums.clear()
	var at: int = maxi(apps[0].online.step.frame, apps[1].online.step.frame) + 20
	var done := [false, false]
	for i in 60:
		for k in 2:
			var x = apps[k]
			if not done[k] and x.online.step.frame == at:
				done[k] = true
				x.duel.wins = [1, 0]
				x.duel.fighters[1].hp = 5
				x.duel.time_left = 10
		await get_tree().physics_frame
	check("online: the match ends for both", await both.call(func(x): return x.online.stage == "after" and x.items.size() == 3, 600))
	apps[0].items[0].action.call()
	await both.call(func(_x): return false, 30)
	check("online: a rematch waits for both", apps.all(func(x): return x.online.stage == "after"))
	apps[1].items[0].action.call()
	check("online: the rematch starts", await both.call(func(x): return x.online.stage == "fight" and x.online.number == 2 and x.duel.phase == "fight", 400))
	apps[0].online.step.compare(990, 0, 1)
	apps[0].online.step.compare(990, 1, 2)
	check("online: a match that is no longer the same goes back to choosing", await both.call(func(x): return x.screen == "select" and x.online.number == 3, 60))
	apps[1].show_title()
	check("online: leaving tells the other side", await both.call(func(x): return x.screen in ["title", "lobbies"] and x.online.net.state != "linked", 60))
	apps[0].show_title()
	for x in apps:
		x.queue_free()
	await get_tree().physics_frame
