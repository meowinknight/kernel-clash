extends Node3D
# Dev tool: renders every fighter in many poses to the path given after "--".
func _ready():
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.4, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 23.5
	cam.position = Vector3(0, 0, 20)
	add_child(cam)
	var poses := ["menu", "idle", "walk", "air", "block", "punch", "kick", "smash", "headbutt", "hit", "win", "slide"]
	for r in Roster.ORDER.size():
		for c in poses.size():
			var rig := Rig.new()
			add_child(rig)
			rig.setup(Roster.ORDER[r])
			rig.position = Vector3(-14 + c * 2.55, 9.6 - r * 2.15, 0)
			rig.rotation_degrees.y = 30 if c == 0 else 68
			rig.pose("idle" if poses[c] == "walk" else poses[c], 1.0, 0.12, 1.0 if poses[c] == "walk" else 0.0)
	for f in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
