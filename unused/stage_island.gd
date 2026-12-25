class_name Stage
extends Node3D
# "Skyroot Isle": an old stone arena on a floating island above the clouds, at dusk.
# Everything is generated here in a low-poly style.

var rng := RandomNumberGenerator.new()
var drift := []       # [node, base y, speed, phase]
var lamps := []
var clock := 0.0
var island := Node3D.new()

func _ready() -> void:
	rng.seed = 42
	build_light()
	add_child(island)
	island.add_child(chunk(Vector2(7.1, 3.3), 5.5, 26, true))
	build_arena()
	build_scenery()
	build_background()

func build_light() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.13, 0.17, 0.42)
	mat.sky_horizon_color = Color(1.0, 0.62, 0.45)
	mat.sky_curve = 0.18
	mat.ground_horizon_color = Color(1.0, 0.62, 0.45)
	mat.ground_bottom_color = Color(0.45, 0.32, 0.5)
	mat.sun_angle_max = 12
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.66, 0.9)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.93, 0.62, 0.55)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	sun.light_color = Color(1, 0.86, 0.7)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	var rim := DirectionalLight3D.new()   # back light, separates fighters from the sky
	rim.rotation_degrees = Vector3(-25, 200, 0)
	rim.light_color = Color(1, 0.55, 0.5)
	rim.light_energy = 0.6
	add_child(rim)

# A floating rock: a rounded outline, flat grass on top, narrowing to a jagged root.
func chunk(half: Vector2, depth: float, sides: int, main := false) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.6
	var rings := []
	# [how deep, how wide]
	for r in [[0.0, 1.0], [0.05, 1.03], [0.16, 0.97], [0.34, 0.78], [0.55, 0.52], [0.78, 0.26], [1.0, 0.03]]:
		var ring := []
		for i in sides:
			var a := TAU * i / sides
			var c := cos(a)
			var s := sin(a)
			var k := pow(pow(absf(c), 4) + pow(absf(s), 4), -0.25)   # squarish outline
			var p: Vector3 = Vector3(c * k * half.x, 0, s * k * half.y) * r[1]
			p.y = -r[0] * depth
			if r[0] > 0.06:
				var n := noise.get_noise_3dv(p * 1.3 + Vector3(0, r[0] * 9, 0))
				p += Vector3(c, 0, s) * n * minf(half.x, half.y) * 0.45 + Vector3(0, n * depth * 0.16, 0)
			ring.append(p)
		rings.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, color: Color):
		st.set_color(color * rng.randf_range(0.92, 1.06))
		for v in [a, b, c]:
			st.add_vertex(v)
	var grass := Color(0.36, 0.55, 0.27)
	for i in sides:
		var j := (i + 1) % sides
		tri.call(Vector3(0, 0, 0), rings[0][i], rings[0][j], grass)
		for r in rings.size() - 1:
			var color: Color = [Color(0.3, 0.47, 0.23), Color(0.45, 0.33, 0.26), Color(0.42, 0.35, 0.36), Color(0.37, 0.32, 0.38), Color(0.32, 0.28, 0.37), Color(0.28, 0.25, 0.36)][r]
			tri.call(rings[r][i], rings[r + 1][i], rings[r + 1][j], color)
			tri.call(rings[r][i], rings[r + 1][j], rings[r][j], color)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := Fx.part(st.commit(), mat)
	m.position.y = -0.09 if main else 0.0
	return m

func build_arena() -> void:
	# Worn paving stones where the fight happens; their tops are at y = 0.
	var stones := [Fx.flat(Color(0.56, 0.55, 0.58)), Fx.flat(Color(0.5, 0.5, 0.55)), Fx.flat(Color(0.61, 0.58, 0.58))]
	for r in 3:
		var x := -6.55
		while x < 6.5:
			var w := minf(rng.randf_range(0.8, 1.5), 6.55 - x)
			if w > 0.25:
				var t := Fx.part(Fx.box(Vector3(w - 0.05, 0.3, 0.95)), stones[rng.randi() % 3], Vector3(x + w / 2, -0.15 - rng.randf() * 0.018, -1.0 + r))
				island.add_child(t)
			x += w
	# Curb stones mark the ledges you can fall from.
	for side in [-1, 1]:
		island.add_child(Fx.part(Fx.box(Vector3(0.22, 0.34, 3.1)), Fx.flat(Color(0.78, 0.66, 0.5)), Vector3(side * 6.62, -0.16, 0)))

func build_scenery() -> void:
	var stone := Fx.flat(Color(0.55, 0.52, 0.58))
	# A ruined gate behind the fighters.
	for side in [-1, 1]:
		var h := 3.3 if side < 0 else 3.3
		var col := CylinderMesh.new()
		col.top_radius = 0.24
		col.bottom_radius = 0.3
		col.height = h
		col.radial_segments = 8
		island.add_child(Fx.part(col, stone, Vector3(side * 1.7, h / 2, -2.45)))
		island.add_child(Fx.part(Fx.box(Vector3(0.8, 0.25, 0.8)), stone, Vector3(side * 1.7, 0.1, -2.45)))
		island.add_child(Fx.part(Fx.box(Vector3(0.75, 0.2, 0.75)), stone, Vector3(side * 1.7, h, -2.45)))
	var beam := Fx.part(Fx.box(Vector3(4.9, 0.4, 0.6)), stone, Vector3(0, 3.55, -2.45))
	island.add_child(beam)
	island.add_child(Fx.part(Fx.box(Vector3(3.9, 0.22, 0.5)), stone, Vector3(0, 2.85, -2.45)))
	var orb := Fx.ball(0.22, Color(0.45, 0.95, 1.0))
	orb.position = Vector3(0, 2.2, -2.45)
	island.add_child(orb)
	drift.append([orb, 2.2, 1.4, 0.0])
	for x in [-5.6, -3.7, 3.7, 5.6]:
		lantern(Vector3(x, 0, -1.95))
	tree(Vector3(-6.0, 0, -2.6), 1.25, island)
	tree(Vector3(-3.0, 0, -2.85), 0.9, island)
	tree(Vector3(4.7, 0, -2.75), 1.15, island)
	tree(Vector3(6.3, 0, -2.4), 0.8, island)
	for i in 9:
		var rock := Fx.ball(rng.randf_range(0.12, 0.3), Color.WHITE)
		rock.material_override = stone
		rock.scale.y *= 0.65
		rock.position = Vector3(rng.randf_range(-6.5, 6.5), 0, [-2.2, 2.3].pick_random() + rng.randf_range(-0.4, 0.4))
		island.add_child(rock)
	grass_tufts()
	# Petals on the wind.
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.06)
	var pink := Fx.flat(Color(1, 0.7, 0.78))
	pink.cull_mode = BaseMaterial3D.CULL_DISABLED
	pink.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	q.material = pink
	p.mesh = q
	p.amount = 45
	p.lifetime = 9
	p.preprocess = 9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 2, 3)
	p.position = Vector3(-4, 5, -1)
	p.direction = Vector3(1, -0.4, 0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0.05, -0.12, 0)
	p.angular_velocity_min = -90
	p.angular_velocity_max = 90
	p.angle_max = 360
	p.particle_flag_rotate_y = true
	add_child(p)

func grass_tufts() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := TAU * i / 5
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.035
		for v in [out * 0.03 - side, out * 0.03 + side, out * 0.13 + Vector3(0, 0.28, 0)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0, v.y / 0.28))
			st.add_vertex(v)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 2.0 + w.x * 1.5 + w.z) * 0.06 * UV.y;
}
void fragment() {
	ALBEDO = mix(vec3(0.07, 0.17, 0.05), vec3(0.3, 0.48, 0.13), UV.y);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = 420
	for i in mm.instance_count:
		var back := rng.randf() < 0.55
		var at := Vector3(rng.randf_range(-6.8, 6.8), -0.09, rng.randf_range(-3.1, -1.6) if back else rng.randf_range(1.6, 3.1))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), at))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	island.add_child(node)

func tree(at: Vector3, size: float, parent: Node3D) -> void:
	var root := Node3D.new()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.07
	trunk.bottom_radius = 0.17
	trunk.height = 1.6
	trunk.radial_segments = 6
	root.add_child(Fx.part(trunk, Fx.flat(Color(0.35, 0.23, 0.2)), Vector3(0, 0.75, 0)))
	var shades := [Color(0.93, 0.5, 0.58), Color(0.98, 0.62, 0.66), Color(0.85, 0.4, 0.52)]
	for b in [[0, 2.0, 0, 0.75], [0.5, 1.7, 0.1, 0.5], [-0.5, 1.75, -0.1, 0.55], [0.1, 2.5, 0.05, 0.5]]:
		var m := SphereMesh.new()
		m.radius = b[3]
		m.height = b[3] * 1.7
		m.radial_segments = 9
		m.rings = 5
		root.add_child(Fx.part(m, Fx.flat(shades[rng.randi() % 3]), Vector3(b[0], b[1], b[2])))
	root.position = at
	root.scale = Vector3.ONE * size
	root.rotation.y = rng.randf() * TAU
	parent.add_child(root)

func lantern(at: Vector3) -> void:
	var dark := Fx.flat(Color(0.2, 0.18, 0.24))
	island.add_child(Fx.part(Fx.box(Vector3(0.1, 1.3, 0.1)), dark, at + Vector3(0, 0.65, 0)))
	island.add_child(Fx.part(Fx.box(Vector3(0.42, 0.08, 0.42)), dark, at + Vector3(0, 1.72, 0)))
	var lamp := Fx.part(Fx.box(Vector3(0.28, 0.36, 0.28)), Fx.glow(Color(1, 0.7, 0.3), 2.4), at + Vector3(0, 1.49, 0))
	island.add_child(lamp)

func build_background() -> void:
	for d in [[-15, -1.5, -16, 2.6], [14, 1.0, -19, 3.2], [-8, 5.0, -30, 3.0], [22, -3, -30, 4.5], [5, -2.5, -26, 2.4], [-27, 3, -38, 6.0], [30, 7, -48, 6.5], [-2, 8.5, -52, 4.5]]:
		var isle := Node3D.new()
		isle.add_child(chunk(Vector2(d[3], d[3] * 0.7), d[3] * 1.5, 12))
		for i in 2:
			tree(Vector3(rng.randf_range(-0.5, 0.5) * d[3], 0, rng.randf_range(-0.2, 0.3) * d[3]), d[3] * rng.randf_range(0.3, 0.45), isle)
		isle.position = Vector3(d[0], d[1], d[2])
		add_child(isle)
		drift.append([isle, d[1], rng.randf_range(0.25, 0.5), rng.randf() * TAU])
	# A sea of clouds far below.
	var noise := FastNoiseLite.new()
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.width = 256
	tex.height = 256
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(n, w.xz * 0.012 + vec2(TIME * 0.004, 0.0)).r;
	float b = texture(n, w.xz * 0.031 - vec2(TIME * 0.007, TIME * 0.002)).r;
	float d = smoothstep(0.25, 0.8, a * 0.65 + b * 0.35);
	float far = smoothstep(20.0, 110.0, length(w.xz));
	ALBEDO = mix(mix(vec3(0.3, 0.2, 0.42), vec3(0.95, 0.62, 0.6), d), vec3(1.0, 0.45, 0.28), far * 0.75);
	ALPHA = 1.0 - smoothstep(100.0, 150.0, length(w.xz));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("n", tex)
	var plane := PlaneMesh.new()
	plane.size = Vector2(320, 320)
	add_child(Fx.part(plane, mat, Vector3(0, -13, 0)))

func animate(dt: float) -> void:
	clock += dt
	for d in drift:
		d[0].position.y = d[1] + sin(clock * d[2] + d[3]) * (0.12 if d[2] > 1.0 else 0.5)
