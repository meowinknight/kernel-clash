extends Node
# Dev tool: measures frame cost of a CPU fight with vsync off.
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var app = load("res://main.tscn").instantiate()
	add_child(app)
	app.sfx.set_volume(0)
	app.picks = [1, 4]
	app.map = maxi(Maps.NAMES.find(" ".join(OS.get_cmdline_user_args())), 0)   # e.g. -- Portage
	app.start_match()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	await get_tree().create_timer(2.5).timeout
	var variants := {"full": func(): pass}
	if OS.get_cmdline_user_args().has("variants"):
		variants["no msaa"] = func(): get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		variants["no glow"] = func(): app.stage.find_children("*", "WorldEnvironment", true, false)[0].environment.glow_enabled = false
		variants["no shadow"] = func(): app.stage.find_children("*", "DirectionalLight3D", true, false)[0].shadow_enabled = false
	for v in variants:
		variants[v].call()
		await get_tree().create_timer(0.5).timeout
		var n := 0
		var gpu := 0.0
		var cpu := 0.0
		var phys := 0.0
		var worst := 0.0
		var t := Time.get_ticks_usec()
		var last := t
		while Time.get_ticks_usec() - t < 4000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
			n += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())
			phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000
		print("%s: %.0f fps, gpu %.1f ms, render cpu %.1f, physics %.1f, worst frame %.1f, draws %d" % [v, n / 4.0, gpu / n, cpu / n, phys / n, worst, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
