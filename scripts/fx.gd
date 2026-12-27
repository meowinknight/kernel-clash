class_name Fx
# Small visual building blocks, all made in code.

static var is_cartoon := false
static var usual_font: Font
static var usual_theme_font: Font
static var comic_font: FontFile
static var enabled := true   # tests turn particles off
static var ball_mesh: SphereMesh
static var glow_cache := {}

static func glow(color: Color, energy := 1.6) -> StandardMaterial3D:
	var key := [color.to_rgba32(), energy]
	if not glow_cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
		if glow_cache.size() > 200:
			glow_cache.clear()
		glow_cache[key] = m
	return glow_cache[key]

# Everything written in Larry's paper world is in a comic font, and the usual one comes back afterwards.
static func cartoon(on: bool, root: Node) -> void:
	if on == is_cartoon:
		return
	is_cartoon = on
	var theme := ThemeDB.get_default_theme()
	if usual_font == null:
		usual_font = ThemeDB.fallback_font
		usual_theme_font = theme.default_font
		comic_font = load("res://art/comic_neue.ttf")
		comic_font.fallbacks = [usual_font]   # for signs it does not have
	theme.default_font = comic_font if on else usual_theme_font
	ThemeDB.fallback_font = comic_font if on else usual_font
	root.propagate_notification(Control.NOTIFICATION_THEME_CHANGED)
	for l in root.find_children("*", "Label3D", true, false):   # these do not notice by themselves
		var text: String = l.text
		l.text = text + " "
		l.text = text

static func flat(color: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

static func part(mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	return n

static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func ball(radius: float, color: Color) -> MeshInstance3D:
	if ball_mesh == null:
		ball_mesh = SphereMesh.new()
		ball_mesh.radial_segments = 16
		ball_mesh.rings = 8
	var n := part(ball_mesh, glow(color))
	n.scale = Vector3.ONE * radius * 2
	return n

static func burst(parent: Node, at: Vector3, color: Color, count: int, size: float) -> void:
	if not enabled:
		return
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.07
	m.height = 0.14
	m.radial_segments = 6
	m.rings = 3
	m.material = glow(color, 2.0)
	p.mesh = m
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.45
	p.spread = 180
	p.initial_velocity_min = 2.0 * size
	p.initial_velocity_max = 5.0 * size
	p.gravity = Vector3(0, -9, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = at   # before it is added: it starts at once, wherever it is then
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

# A picture sheet played once, or part of it; the caller moves and removes it.
static func sheet(file: String, across: int, down: int, size: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = load("res://art/%s.png" % file)
	s.hframes = across
	s.vframes = down
	s.pixel_size = size / (s.texture.get_width() / float(across))
	s.shaded = false
	return s

# One lick of Konqi's fire. The pictures burn upwards, so they are turned to point forward.
static func flame(parent: Node, from: Vector3, to: Vector3) -> void:
	if not enabled:
		return
	var s := sheet("flame", 5, 5, 2.6)
	var first := randi() % 13
	s.frame = first
	parent.add_child(s)
	s.position = from
	s.rotation.z = Vector2(to.x - from.x, to.y - from.y).angle() - PI / 2
	s.scale = Vector3.ONE * 0.3
	var t := s.create_tween()
	t.set_parallel()
	t.tween_property(s, "position", to, 0.32)
	t.tween_property(s, "scale", Vector3.ONE, 0.32)
	t.tween_property(s, "frame", first + 12, 0.32)
	t.tween_property(s, "modulate:a", 0.0, 0.12).set_delay(0.2)
	t.chain().tween_callback(s.queue_free)

# A puff of smoke where Xue vanishes or appears.
static func smoke(parent: Node, at: Vector3) -> void:
	if not enabled:
		return
	var s := sheet("smoke", 6, 5, 2.6)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.modulate = Color(0.82, 0.82, 0.85)
	parent.add_child(s)
	s.position = at
	s.scale = Vector3.ONE * 0.6
	var t := s.create_tween()
	t.set_parallel()
	t.tween_property(s, "frame", 29, 0.6)
	t.tween_property(s, "scale", Vector3.ONE * 1.15, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(s, "modulate:a", 0.0, 0.4).set_delay(0.2)
	t.chain().tween_callback(s.queue_free)

# Kiki's brush stroke: the picture stretched along a path. Call again to redraw it.
static func stroke(node: MeshInstance3D, points: Array, wide: float, color: Color) -> void:
	if node.mesh == null:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://art/brush.png")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.mesh = ImmediateMesh.new()
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override.albedo_color = color
	var path := []
	for p in points:
		if path.is_empty() or path[-1].distance_to(p) > 0.02:
			path.append(p)
	var mesh: ImmediateMesh = node.mesh
	mesh.clear_surfaces()
	if path.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in path.size():
		var along: Vector2 = path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var side := along.normalized().orthogonal() * wide / 2
		for k in [1, -1]:
			mesh.surface_set_uv(Vector2(i / float(path.size() - 1), 0.5 + k * 0.5))
			mesh.surface_add_vertex(Vector3(path[i].x + side.x * k, path[i].y + side.y * k, 0.45))
	mesh.surface_end()

# A flat 1 x 1 piece of a bar, always drawn on top; order decides which piece is in front.
static func bar(color: Color, order: int) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = order
	m.albedo_color = color
	var n := MeshInstance3D.new()
	n.mesh = QuadMesh.new()
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func cube() -> Node3D:
	var root := Node3D.new()
	var orange := glow(Color(1, 0.55, 0.1), 2.5)
	for i in 4:
		var edge := part(box(Vector3(1.5, 0.04, 0.06)), orange, Vector3(0, 0.03, 0.72).rotated(Vector3.UP, i * PI / 2))
		edge.rotation.y = i * PI / 2
		root.add_child(edge)
	var solid := part(box(Vector3.ONE * 1.4), flat(Color(0.62, 0.62, 0.64)))
	solid.name = "Solid"
	root.add_child(solid)
	pose_cube(root, 0, 0)
	return root

static func pose_cube(root: Node3D, rise: float, age: int) -> void:
	var solid: Node3D = root.get_node("Solid")
	solid.visible = rise > 0.01
	solid.position.y = -0.75 + rise * 1.45
	for i in 4:
		root.get_child(i).visible = age > 30 or (age / 4) % 2 == 0

# The logo picture stacked in thin layers, which gives it solid-looking thickness.
static func logo() -> Node3D:
	var root := Node3D.new()
	var tex: Texture2D = load("res://art/gpl_logo.png")
	var quad := QuadMesh.new()
	quad.size = Vector2(4.4, 4.4 * tex.get_height() / tex.get_width())
	for i in 12:
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if i < 11:
			m.albedo_texture_force_srgb = false
			m.albedo_color = Color(0.45, 0.4, 0.42)
		root.add_child(part(quad, m, Vector3(0, quad.size.y / 2, -0.2 + i * 0.06)))
	var ring := CylinderMesh.new()
	ring.top_radius = 1.0
	ring.bottom_radius = 1.0
	ring.height = 0.02
	var shade := StandardMaterial3D.new()
	shade.albedo_color = Color(0.7, 0, 0, 0.45)
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mark := part(ring, shade)
	mark.name = "Mark"
	root.add_child(mark)
	return root

static func pose_logo(root: Node3D, height: float, size: float) -> void:
	var mark: Node3D = root.get_node("Mark")
	mark.position.y = -height + 0.04
	var r := clampf(2.4 - height * 0.25, 0.8, 2.2)
	mark.scale = Vector3(r, 1, r * 0.6)
	root.scale = Vector3.ONE * maxf(size, 0.01)

# A picture lying flat on the ground.
static func decal(file: String, size: float, color: Color) -> MeshInstance3D:
	var quad := PlaneMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://art/%s.png" % file)
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var n := part(quad, m)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func puddle(color: Color) -> Node3D:
	var root := Node3D.new()
	var d := decal("splat", 3.0, color)
	d.rotation.y = randf() * TAU
	d.position.y = 0.02
	root.add_child(d)
	return root

# The explosion sheet (4 by 4 pictures) played once.
static func explosion(parent: Node, at: Vector3, size: float) -> void:
	if not enabled:
		return
	var s := sheet("explosion", 4, 4, size)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(s)
	s.position = at
	var t := s.create_tween()
	t.tween_property(s, "frame", 15, 0.75)
	t.tween_callback(s.queue_free)

# A soft see-through glow behind a fighter.
static func aura(color: Color) -> Sprite3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(color, 0.75), Color(color, 0.4), Color(color, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = 3.4 / 256.0
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.position = Vector3(0, 1.0, -0.7)
	s.modulate.a = 0.0
	return s

# One of Suzanne's primitives: cube, sphere, cone, cylinder or ring. Its material can fade.
static func shape(kind: int, color: Color) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	match kind:
		0:
			mesh = box(Vector3.ONE * 0.48)
		1:
			mesh = SphereMesh.new()
			mesh.radius = 0.28
			mesh.height = 0.56
		2, 3:
			mesh = CylinderMesh.new()
			mesh.top_radius = 0.0 if kind == 2 else 0.24
			mesh.bottom_radius = 0.28 if kind == 2 else 0.24
			mesh.height = 0.52
		_:
			mesh = TorusMesh.new()
			mesh.inner_radius = 0.13
			mesh.outer_radius = 0.3
	var mat := flat(color.lerp(Color(0.7, 0.7, 0.7), 0.5))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	return part(mesh, mat)

# A small block with a program's name on it.
static func program(text: String, color: Color) -> Node3D:
	var root := Node3D.new()
	root.add_child(part(box(Vector3(0.16 + text.length() * 0.1, 0.26, 0.2)), flat(color)))
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.modulate = Color(0.08, 0.08, 0.08)
	l.position.z = 0.105
	root.add_child(l)
	return root

# Gnu's laptop, with the screen towards him: +Z is away from him.
static func laptop(color: Color) -> Node3D:
	var root := Node3D.new()
	var gray := flat(Color(0.62, 0.62, 0.65))
	var dark := flat(Color(0.09, 0.09, 0.11))
	root.add_child(part(box(Vector3(0.86, 0.06, 0.56)), gray))
	for row in 4:
		for n in 9:
			root.add_child(part(box(Vector3(0.07, 0.03, 0.07)), dark, Vector3(-0.34 + n * 0.085, 0.04, 0.2 - row * 0.09)))
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.03, 0.28)
	lid.rotation.x = 0.35
	root.add_child(lid)
	lid.add_child(part(box(Vector3(0.86, 0.58, 0.04)), gray, Vector3(0, 0.29, 0)))
	var lit := flat(color)
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lid.add_child(part(box(Vector3(0.78, 0.5, 0.01)), dark, Vector3(0, 0.29, -0.022)))
	for n in 5:   # lines of Lisp
		var wide: float = [0.5, 0.36, 0.58, 0.28, 0.44][n]
		lid.add_child(part(box(Vector3(wide, 0.03, 0.01)), lit, Vector3(0.34 - wide / 2 - (n % 3) * 0.04, 0.46 - n * 0.08, -0.028)))
	var l := Label3D.new()   # the sticker on the back
	l.text = "GNU\nEmacs"
	l.font_size = 56
	l.pixel_size = 0.003
	l.outline_size = 0
	l.modulate = Color(0.12, 0.12, 0.14)
	l.position = Vector3(0, 0.29, 0.023)
	lid.add_child(l)
	return root

# Puffy's firewall: see-through bricks across the whole map.
static func firewall() -> Node3D:
	var root := Node3D.new()
	for row in 16:
		for n in 5:
			var c := Color(1.0, 0.5, 0.12, 0.6) if (row + n) % 2 == 0 else Color(0.95, 0.38, 0.1, 0.6)
			var mat := flat(c)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			root.add_child(part(box(Vector3(0.44, 0.44, 0.94)), mat, Vector3(0.05 if row % 2 == 0 else -0.05, -0.6 + row * 0.5, -2.0 + n + (0.25 if row % 2 == 0 else -0.25))))
	var l := Label3D.new()
	l.text = "pf: block all"
	l.font_size = 56
	l.outline_size = 16
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0, 2.75, 0.5)
	root.add_child(l)
	return root

# The gray squares a picture editor shows where there is nothing.
static func checks(wide: float) -> MeshInstance3D:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	for i in 4:
		img.set_pixel(i % 2, i / 2, Color(0.4, 0.4, 0.4) if (i % 2 + i / 2) % 2 == 0 else Color(0.6, 0.6, 0.6))
	var mat := flat(Color(0.9, 0.9, 0.9))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(wide, 24, 1)
	var quad := QuadMesh.new()
	quad.size = Vector2(wide, 24)
	var m := part(quad, mat)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func landing_mark() -> Node3D:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.8
	disc.bottom_radius = 0.8
	disc.height = 0.02
	var mat := flat(Color(0, 0, 0, 0.45))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var root := Node3D.new()
	root.add_child(part(disc, mat))
	return root

# The line Xue walks on inside TTY3.
static func tty_floor(depth: float) -> MeshInstance3D:
	var mat := flat(Color(0.75, 0.75, 0.75))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return part(box(Vector3(60, 0.05, 0.6)), mat, Vector3(0, -0.03, depth))

# A chat bubble with a tail, pointing the way it flies.
static func bubble(text: String, color: Color) -> Node3D:
	var root := Node3D.new()
	var wide := 0.35 + text.length() * 0.13
	var mat := flat(color.lerp(Color.WHITE, 0.55))
	root.add_child(part(box(Vector3(wide, 0.42, 0.14)), mat))
	var tail := part(box(Vector3(0.16, 0.16, 0.12)), mat, Vector3(-wide * 0.3, -0.22, 0))
	tail.rotation.z = PI / 4
	root.add_child(tail)
	var l := Label3D.new()
	l.text = text
	l.font_size = 56
	l.pixel_size = 0.005
	l.outline_size = 0
	l.modulate = Color(0.1, 0.1, 0.1)
	l.position.z = 0.08
	root.add_child(l)
	return root

# What Larry compiles: a box with the name of the package on it, one metre high until posed.
static func package() -> Node3D:
	var root := Node3D.new()
	root.add_child(part(box(Vector3(1.5, 1, 0.8)), flat(Color(0.56, 0.52, 0.78))))
	for y in [-0.5, 0.5]:   # like the frames of the Portage map
		root.add_child(part(box(Vector3(1.56, 0.07, 0.86)), flat(Color(0.93, 0.93, 0.96)), Vector3(0, y, 0)))
	for n in 2:
		var l := Label3D.new()
		l.font_size = 64
		l.outline_size = 0 if n == 0 else 18
		l.modulate = Color(0.08, 0.06, 0.14) if n == 0 else Color(0.55, 1, 0.55)
		l.no_depth_test = n == 1
		l.position = Vector3(0, 0, 0.42) if n == 0 else Vector3(0, 0.78, 0.3)
		root.add_child(l)
	return root

static func name_package(node: Node3D, text: String) -> void:
	var l: Label3D = node.get_child(3)
	l.text = text.get_slice("/", 1)
	l.pixel_size = minf(0.0075, 1.38 / (l.text.length() * 38.0))
	node.set_meta("name", text)

static func pose_package(node: Node3D, tall: float, building: bool, done: float) -> void:
	node.scale = Vector3.ONE * tall
	var l: Label3D = node.get_child(4)
	l.visible = building
	l.pixel_size = 0.004 / tall
	l.position.y = 0.5 + 0.2 / tall
	l.text = "[%3d%%] %s" % [mini(int(done * 100), 100), node.get_meta("name")]

# One of Tux's character missiles, in the colour of whoever it belongs to.
static func glyph(text: String, color: Color) -> Node3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 120
	l.pixel_size = 0.005
	l.outline_size = 36
	tint_glyph(l, color)
	return l

static func tint_glyph(l: Label3D, color: Color) -> void:
	l.modulate = color.lerp(Color.WHITE, 0.25)
	l.outline_modulate = color.darkened(0.8)

# Sets it on fire, with the flames blown back by its flight. Call it every frame; heat goes from 0 to 1.
static func burn(node: Node3D, vel: Vector2, age: int, heat: float) -> void:
	if not enabled:
		return
	var s: Sprite3D = node.get_node_or_null("Fire")
	if s == null:
		s = sheet("flame", 5, 5, 2.6)
		s.name = "Fire"
		s.offset = Vector2(0, 22)   # the hottest part sits on the character
		s.position.z = -0.05
		s.render_priority = -2      # behind the text and its outline
		node.add_child(s)
	s.frame = (age / 2) % 25
	s.rotation.z = (Vector2(0, 0.6) - vel.normalized()).angle() - PI / 2 - node.rotation.z
	s.scale = Vector3.ONE * lerpf(0.7, 1.05, heat)
	trail(node, vel, int(lerpf(7, 16, heat)))

# A plain orange streak behind something that flies, wide at the front and fading out. Longest is in frames.
static func trail(node: Node3D, vel: Vector2, longest: int) -> void:
	var n: MeshInstance3D = node.get_node_or_null("Trail")
	if n == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.render_priority = -3   # behind the fire
		n = MeshInstance3D.new()
		n.name = "Trail"
		n.mesh = ImmediateMesh.new()
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.top_level = true       # stays where it was drawn
		n.set_meta("path", [])
		node.add_child(n)
		n.global_transform = Transform3D.IDENTITY
	var path: Array = n.get_meta("path")
	if n.get_meta("way", 0.0) != signf(vel.x):   # parried: a new one, the other way
		path.clear()
		n.set_meta("way", signf(vel.x))
	path.push_front(node.global_position)
	if path.size() > longest:
		path.resize(longest)
	var mesh: ImmediateMesh = n.mesh
	mesh.clear_surfaces()
	if path.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in path.size():
		var left := 1.0 - i / float(path.size() - 1)
		var along: Vector3 = path[maxi(i - 1, 0)] - path[mini(i + 1, path.size() - 1)]
		var side := Vector3(-along.y, along.x, 0).normalized() * 0.24 * left
		for k in [1, -1]:
			mesh.surface_set_color(Color(1.0, 0.5, 0.1, 0.85 * left))
			mesh.surface_add_vertex(path[i] + side * k - Vector3(0, 0, 0.1))
	mesh.surface_end()

# Four corners closing in on whoever a character missile is aiming at. Call it every frame, sure goes from 0 to 1.
static func lock_on(node: Node3D, at: Vector3, sure: float, color: Color) -> void:
	if not enabled:
		return
	var n: Node3D = node.get_node_or_null("Lock")
	if n == null:
		n = Node3D.new()
		n.name = "Lock"
		n.top_level = true
		for i in 4:
			var out := Vector2(1 if i % 2 == 0 else -1, 1 if i < 2 else -1)
			for flat_one in [true, false]:
				var q := bar(color.lerp(Color.WHITE, 0.25), 15)
				q.scale = Vector3(0.34, 0.07, 1) if flat_one else Vector3(0.07, 0.34, 1)
				q.position = Vector3(out.x * (0.83 if flat_one else 0.965), out.y * (0.965 if flat_one else 0.83), 0)
				n.add_child(q)
		node.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.BACK, (1.0 - sure) * PI / 2).scaled(Vector3.ONE * lerpf(2.0, 0.95, sure)), at)
	n.visible = sure < 0.6 or int(sure * 20) % 2 == 0   # blinks once it is sure

static func lock_off(node: Node3D) -> void:
	var n := node.get_node_or_null("Lock")
	if n:
		n.queue_free()
