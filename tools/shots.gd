extends Node
# Dev tool: plays through the real app and saves screenshots.
# ./godot res://tools/shots.tscn -- FOLDER menus|fights|ults|art|emerge
var app
var out: String
func snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
func wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
func start(p: int, q: int, ax: float, bx: float) -> void:
	app.mode = "training"
	app.picks = [p, q]
	app.start_match()
	app.duel.phase_frame = 85
	await wait(50)
	app.duel.fighters[0].pos = app.duel.arena.nearest(Vector2(ax, 0))
	app.duel.fighters[1].pos = app.duel.arena.nearest(Vector2(bx, 0))
	await wait(20)
func press(who: int, k: String) -> void:
	app.duel.fighters[who].remember({k: true})
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	app = load("res://main.tscn").instantiate()
	add_child(app)
	app.sfx.set_volume(0)
	await wait(50)
	if args[1] == "menus":
		await snap("a1_title")
		app.show_howto()
		await wait(25)
		await snap("a2_howto")
		app.show_select("cpu")
		app.picks = [7, 8]
		app.locked[0] = true
		app.paint_select()
		await wait(35)
		await snap("a3_select")
		await start(0, 1, -2, 2)
		app.open_pause("PAUSED")
		await wait(5)
		await snap("a4_pause")
		app.close_pause()
		app.duel.training = false
		app.duel.fighters[1].hp = 3
		app.duel.fighters[0].pos.x = 1.0
		press(0, "heavy")
		await wait(60)
		await snap("a5_ko")
	elif args[1] in ["ults", "tty3"]:
		for s in [["d1_boot", 0, 1, 0, 1, 60], ["d2_popups", 2, 0, 0, 0, 40], ["d3_popups_cpu", 2, 0, 0, 1, 40], ["d4_line", 3, 1, 0, 1, 62], ["d5_shapes", 4, 3, 0, 1, 60],
				["d6_paint", 5, 1, 0, 0, 110], ["d7_shadow", 6, 0, 0, 1, 62], ["d8_tty3", 6, 0, 1, 1, 0]]:
			if args[1] == "tty3" and s[0] != "d8_tty3":
				continue
			await start(s[1], s[2], -2.5, 2)
			if s[4] == 0:   # the CPU's ultimate against player 1
				app.picks = [s[2], s[1]]
				app.start_match()
				app.duel.phase_frame = 85
				await wait(20)
			var who: int = 0 if s[4] == 1 else 1
			var f: Fighter = app.duel.fighters[who]
			f.ult_pick = s[3]
			f.meter = 100
			press(who, "special")
			if s[0] == "d8_tty3":
				await wait(10)
				f.ult.hits = 2
				await wait(2)
				await snap("d8_mash")
				f.ult.hits = 3
				f.ult.wind = 0
				await wait(20)
				f.ult.at.x = -1.2
				await wait(75)
				await snap("d8_inside")
				f.remember({"jump": true})
				await wait(14)
				await snap("d8_jump")
				await wait(82)
			else:
				await wait(s[5])
			await snap(s[0])
	elif args[1] == "dummy":   # the training dummy's options
		await start(0, 1, -2, 2)
		await snap("t1_start")
		app.dummy.guard = 2
		app.dummy.does = 6
		app.open_pause("Paused")
		app.cursor = 2
		app.paint_menu()
		await wait(5)
		await snap("t2_options")
	elif args[1] == "random":   # Tux's character missiles
		app.show_select("cpu")
		app.picks = [0, 1]
		app.ult_picks = [1, 0]
		app.paint_select()
		await wait(35)
		await snap("r1_select")
		await start(0, 1, -3.0, 2.5)
		var f: Fighter = app.duel.fighters[0]
		var foe: Fighter = app.duel.fighters[1]
		f.ult_pick = 1
		f.meter = 100
		press(0, "special")
		await wait(50)
		await snap("r2_orbit")
		await wait(12)
		await snap("r2_later")
		press(0, "special")
		for n in 200:   # hit nothing, send the first one back
			await wait(1)
			var near: Array = app.duel.things.filter(func(t): return t.kind == "glyph" and t.owner == f and not t.held and foe.glyph_in < 4)
			if not near.is_empty():
				app.duel.parry(foe, 1, false)
				Ultimates.return_glyph(app.duel, near[0], foe)
				break
		await wait(14)
		await snap("r3_return")
	elif args[1] == "moves":
		for q in [["m1_launch", 0, 1, {"heavy": true, "y": 1.0}, 26, 0.0], ["m2_sweep", 3, 4, {"heavy": true, "y": -1.0}, 14, 0.0], ["m3_air", 2, 5, {"light": true}, 9, 1.4], ["m4_dive", 8, 6, {"heavy": true}, 14, 2.2]]:
			await start(q[1], q[2], -0.55, 0.55)
			var f: Fighter = app.duel.fighters[0]
			if q[5] > 0.0:
				f.pos.y = q[5]
				f.grounded = false
				f.vel.y = 3.0
			f.remember(q[3])
			await wait(q[4])
			await snap(q[0])
		app.pickups = true
		await start(7, 9, -2.0, 2)
		app.duel.sudo_wait = 0
		await wait(30)
		app.duel.fighters[0].root = 200
		await wait(2)
		await snap("m5_sudo")
		app.mode = "arcade"
		app.picks = [0, 1]
		app.start_arcade()
		app.duel.wins = [2, 0]
		app.duel.set_phase("match")
		await wait(70)
		await snap("m6_arcade")
	elif args[1] == "skills":
		for q in [["s0_pogo", 0, 1, -1.2, 1.0, {"heavy": true}, 20], ["s1_flap", 9, 2, -2.0, 2.0, {"heavy": true, "y": 1.0}, 7], ["s2_homing", 9, 1, -2.5, 2.0, {"special": true}, 36], ["s3_slip", 6, 7, -1.2, 0.2, {"heavy": true, "x": 1.0}, 10], ["s4_stroke", 3, 8, -1.5, 1.5, {"heavy": true, "x": 1.0, "y": 0.4}, 16], ["s5_ball", 4, 0, -2.0, 1.5, {"heavy": true}, 32], ["s6_clone", 5, 0, -1.8, 1.5, {"heavy": true}, 26]]:
			await start(q[1], q[2], q[3], q[4])
			var f: Fighter = app.duel.fighters[0]
			f.remember(q[5])
			await wait(q[6])
			if q[0] == "s6_clone":
				f.pos.x = 0.5
				await wait(5)
			await snap(q[0])
		await start(6, 1, -0.6, 0.6)
		app.duel.fighters[1].evade = 250
		await wait(2)
		await snap("t0_bars")
		await start(1, 6, -0.6, 0.6)
		app.duel.strike(app.duel.fighters[1], app.duel.fighters[0].info.heavy, 1)
		await wait(16)
		app.duel.fighters[1].remember({"dash": true})
		await wait(5)
		await snap("t1_evade")
		app.show_select("versus")
		app.picks = [9, 6]
		app.paint_select()
		await wait(20)
		await snap("s7_select")
	elif args[1] == "new":
		for q in [["k1_puff", 7, 8, "special", 0, 20], ["k2_pledge", 7, 0, "special", 100, 60], ["k3_kick", 8, 9, "special", 0, 22], ["k4_peers", 8, 2, "special", 100, 62], ["k5_message", 9, 7, "special", 0, 24], ["k6_unread", 9, 1, "special", 100, 60]]:
			await start(q[1], q[2], -1.0 if q[0] in ["k1_puff", "k3_kick"] else -2.5, 0.5 if q[0] in ["k1_puff", "k3_kick"] else 1.5)
			app.duel.fighters[0].meter = q[4]
			press(0, q[3])
			await wait(q[5])
			await snap(q[0])
	elif args[1] == "maps":
		for n in [6, 2, 3, 4, 5]:
			app.map = n
			await start(n - 2, n + 1, -1.8, 1.8)
			await snap("h%d_a" % n)
			var w: Arena = app.duel.arena
			if n == 6:
				w.frame = Pipeline.FORWARD - 60
				await wait(5)
				await snap("h6_b")
				continue
			match n:
				2:
					w.wait = 0
					while w.state != "warn" or w.frame < 112: await wait(1)
					press(0, "jump")
					while w.state != "panic": await wait(1)
					await wait(5)
				3:
					w.frame = 9999
					while w.state != "apart": await wait(1)
					await wait(40)
				4:
					w.snap(w.find("openssl"), 30, app.duel)
					await wait(42)
				5:
					w.at = Vector2(1.2, 2.6)
					w.vel = Vector2(3.3, -2.1)
					await wait(14)
			await snap("h%d_b" % n)
	elif args[1] == "parry":
		app.show_howto()
		await wait(25)
		await snap("g1_howto")
		await start(0, 2, -0.5, 0.6)
		var hero: Fighter = app.duel.fighters[1]
		press(0, "heavy")
		while app.duel.fighters[0].state != "attack": await wait(1)
		while app.duel.fighters[0].frame < app.duel.fighters[0].move.startup - 3: await wait(1)
		app.duel.parry(hero, 1, true)
		await wait(18)
		await snap("g2_parry")
	elif args[1] == "art2":
		await start(2, 6, -1.6, 1.2)
		press(0, "special")
		for i in 2:
			await wait(26 if i == 0 else 10)
			await snap("f1_fire_%d" % i)
		await start(3, 1, -3, 1.5)
		var k: Fighter = app.duel.fighters[0]
		k.meter = 100
		press(0, "special")
		await wait(30)
		for i in 62:   # up, over and down through the foe
			k.ult.angle = 1.0 - i * 0.03
			await wait(1)
		await snap("f2_stroke")
		press(0, "light")
		while not app.duel.things.any(func(q): return q.kind == "line" and q.age >= Ultimates.LINE_DELAY + 3): await wait(1)
		await snap("f3_cut")
		await start(6, 0, -2.5, 2)
		press(0, "special")
		await wait(19)
		await snap("f4_blink")
		await start(6, 0, -2.5, 2)
		app.duel.fighters[0].meter = 100
		press(0, "special")
		await wait(36)
		await snap("f5_vanish")
		await wait(44)
		await snap("f6_strike")
	elif args[1] == "art":
		await start(1, 0, -2.5, 2)
		var g: Fighter = app.duel.fighters[0]
		g.meter = 100
		press(0, "special")
		await wait(40)
		await snap("e1_glow")
		for k in g.ult.keys.duplicate():
			press(0, k)
			await wait(4)
		await wait(120)
		await snap("e2_crack")
		await start(3, 0, -2, 2)
		press(0, "special")
		await wait(80)
		await snap("e3_puddle")
		for who in [1, 0]:   # Wilber paints the CPU, then player 1
			await start(5, 1, -2.5, 2)
			app.duel.fighters[who].paint = 180
			app.duel.fighters[who].paint_color = Color(0.9, 0.3, 0.6)
			await wait(50)
			await snap("e4_paint_%d" % who)
		app.map = 1
		await start(0, 1, -5.5, 5.5)
		var em: Emerge = app.duel.arena
		em.force = "fail"
		em.frame = 230
		while em.state != "build": await wait(1)
		app.duel.fighters[1].pos.x = em.spot + 0.3
		while em.state == "build": await wait(1)
		for i in 3:
			await wait(6 + i * 4)
			await snap("e5_boom_%d" % i)
	elif args[1] == "emerge":
		app.map = 1
		for r in ["ok", "fail"]:
			await start(0, 1, -5.5, 5.5)
			var e: Emerge = app.duel.arena
			e.force = r
			e.rng.seed = 4 if r == "ok" else 11
			e.frame = 230
			while e.state != "build": await wait(1)
			app.duel.fighters[0].pos.x = e.spot - e.package[1] / 2 - 1.2
			app.duel.fighters[1].pos.x = e.spot + 0.3
			await wait(e.package[3] - 60)
			await snap("c1_build_" + r)
			while e.state == "build": await wait(1)
			await wait(10 if r == "fail" else 45)
			if r == "ok":
				app.duel.fighters[0].pos = Vector2(e.spot, 2)
				app.duel.fighters[0].grounded = false
				await wait(30)
			await snap("c2_end_" + r)
	else:
		for s in [["b1_programs", 1, 0, -2.5, 2, 34], ["b4_slide", 0, 5, -2, 1, 20], ["b5_fire", 2, 6, -1.2, 1, 40], ["b6_paint", 3, 5, -2, 2, 75], ["b8_cube", 4, 3, -2, 2, 52], ["b9_blink", 6, 4, -2, 2, 19]]:
			await start(s[1], s[2], s[3], s[4])
			press(0, "special")
			await wait(s[5])
			await snap(s[0])
	print("fps %d, physics %.1f ms" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
	get_tree().quit()
