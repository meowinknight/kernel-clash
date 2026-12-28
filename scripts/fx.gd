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

# A command that fades in, rises and fades out again. It looks like Larry's USE flag.
const TYPING := 0.034          # seconds for each character of such a text
const TYPED := 0.5             # and the most for all of them

# What a text looks like after that many characters, with the cursor behind it. As many lines as in the end.
static func typed(text: String, n: int) -> String:
	return text if n >= text.length() else text.left(n) + "_" + "\n".repeat(text.count("\n", n))

static func pop(parent: Node, at: Vector3, text: String, color: Color) -> void:
	if not enabled:
		return
	var l := Label3D.new()
	l.text = typed(text, 0)
	l.font_size = 60
	l.outline_size = 30
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT   # so that it grows to the right, but is centred when complete
	l.offset.x = -ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x / 2.0
	l.pixel_size = 0.0045
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 30
	l.outline_render_priority = 29
	l.modulate = Color(color, 0)
	l.outline_modulate.a = 0.0
	l.position = at
	parent.add_child(l)
	var time := minf(text.length() * TYPING, TYPED)
	var t := l.create_tween().set_parallel()
	t.tween_method(func(n: int): l.text = typed(text, n), 0, text.length(), time)
	t.tween_property(l, "position:y", at.y + 1.1, 1.0 + time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	for part_of in ["modulate:a", "outline_modulate:a"]:
		t.tween_property(l, part_of, 1.0, 0.08)
		t.tween_property(l, part_of, 0.0, 0.35).set_delay(0.65 + time)
	t.chain().tween_callback(l.queue_free)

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
static func flame(parent: Node, from: Vector3, to: Vector3, kind := "flame") -> void:
	if not enabled:
		return
	var s := sheet(kind, 5, 5, 2.6)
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

# A small cloud that drifts up.
static func puff(parent: Node, at: Vector3, size: float) -> void:
	if not enabled:
		return
	var s := sheet("smoke", 6, 5, 2.6)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.modulate = Color(0.75, 0.75, 0.78, 0.8)
	s.frame = 6
	parent.add_child(s)
	s.position = at
	s.scale = Vector3.ONE * size * 0.4
	var t := s.create_tween().set_parallel()
	t.tween_property(s, "frame", 29, 0.9)
	t.tween_property(s, "position:y", at.y + 0.6, 0.9)
	t.tween_property(s, "scale", Vector3.ONE * size, 0.9)
	t.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.4)
	t.chain().tween_callback(s.queue_free)

static func brush() -> Node3D:
	var root := Node3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.025
	rod.bottom_radius = 0.015
	rod.height = 0.5
	root.add_child(part(rod, flat(Color(0.55, 0.32, 0.18)), Vector3(0, 0.05, 0)))
	var ring := CylinderMesh.new()
	ring.top_radius = 0.034
	ring.bottom_radius = 0.028
	ring.height = 0.09
	root.add_child(part(ring, flat(Color(0.75, 0.76, 0.78), 0.3), Vector3(0, 0.34, 0)))
	var tip := ball(0.06, Color.WHITE)
	tip.name = "Tip"
	tip.scale = Vector3(0.1, 0.24, 0.1)
	tip.position.y = 0.46
	root.add_child(tip)
	return root

static func dip(node: Node3D, color: Color) -> void:
	var tip: MeshInstance3D = node.get_node("Tip")
	if tip.get_meta("color", Color.WHITE) != color:
		tip.set_meta("color", color)
		tip.material_override = glow(color)

# A drop of paint on the floor that dries up.
static func drip(parent: Node, at: Vector3, color: Color) -> void:
	if not enabled:
		return
	var n := decal("splat", randf_range(0.2, 0.36), color)
	n.rotation.y = randf() * TAU
	parent.add_child(n)
	n.position = at
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.5).set_delay(0.8)
	t.tween_callback(n.queue_free)

# Quick strokes of a pencil.
static func sketch(parent: Node, at: Vector3) -> void:
	if not enabled:
		return
	for i in 9:
		var n := part(box(Vector3(randf_range(0.5, 1.1), 0.022, 0.01)), glow(Color(0.1, 0.1, 0.11), 1.0))
		parent.add_child(n)
		n.position = at + Vector3(randf_range(-0.3, 0.3), randf_range(-0.6, 0.6), randf_range(0.0, 0.1))
		n.rotation.z = 0.7 + randf_range(-0.25, 0.25) + (PI / 2 if i % 3 == 0 else 0.0)
		var long := n.scale
		n.scale = Vector3(0.01, 1, 1)
		var t := n.create_tween()
		t.tween_interval(i * 0.018)
		t.tween_property(n, "scale", long, 0.06)
		t.tween_interval(0.25)
		t.tween_property(n, "scale", Vector3(1, 0.01, 1), 0.15)
		t.tween_callback(n.queue_free)

# The trail of Kiki's brush, painted along a bow. bow: from and to in degrees, forward is 0 and up 90; both radii,
# how high its middle is, how wide the paint is.
static func swipe(parent: Node, at: Vector2, facing: int, bow: Array, color: Color, edge := Color.TRANSPARENT) -> void:
	if not enabled:
		return
	var points := []
	for i in 19:
		var a := deg_to_rad(lerpf(bow[0], bow[1], i / 18.0))
		points.append(at + Vector2(facing * cos(a) * bow[2], bow[4] + sin(a) * bow[3]))
	for layer in [[edge, bow[5] * 1.35, 0.44], [color, bow[5], 0.47]]:
		var paint: Color = layer[0]
		var wide: float = layer[1]
		if paint.a == 0.0:
			continue
		var n := MeshInstance3D.new()
		parent.add_child(n)
		n.position = Vector3(0, 0, layer[2])
		stroke(n, points.slice(0, 5), wide, paint)
		var t := n.create_tween()
		t.tween_method(func(k: float): stroke(n, points.slice(0, 5 + int(k * 14)), wide, paint), 0.0, 1.0, 0.08)
		t.tween_interval(0.1)
		t.tween_method(func(k: float): stroke(n, points.slice(int(k * 15)), wide, Color(paint, paint.a * (1.0 - k))), 0.0, 1.0, 0.2)
		t.tween_callback(n.queue_free)

# A block with orange edges that shoots out of a fist and goes back in.
static func extrude(parent: Node, at: Vector2, facing: int, long: float) -> void:
	if not enabled:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(at.x, at.y, 0.25)
	root.add_child(part(box(Vector3(long, 0.3, 0.3)), flat(Color(0.66, 0.66, 0.68)), Vector3(facing * long / 2, 0, 0)))
	for y in [-0.15, 0.15]:
		for z in [-0.15, 0.15]:
			root.add_child(part(box(Vector3(long, 0.03, 0.03)), glow(Color(1, 0.55, 0.1), 2.0), Vector3(facing * long / 2, y, z)))
	root.add_child(part(box(Vector3(0.02, 0.32, 0.32)), glow(Color(1, 0.7, 0.35), 1.5), Vector3(facing * long, 0, 0)))
	root.scale.x = 0.05
	var t := root.create_tween()
	t.tween_property(root, "scale:x", 1.0, 0.06)
	t.tween_interval(0.09)
	t.tween_property(root, "scale:x", 0.05, 0.1)
	t.tween_callback(root.queue_free)

# The yellow line of a new loop cut, sliding along whoever is cut.
static func loop_cut(parent: Node, at: Vector2) -> void:
	if not enabled:
		return
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.56
	var n := part(ring, glow(Color(1, 0.9, 0.15), 2.5))
	parent.add_child(n)
	n.position = Vector3(at.x, at.y + 0.2, 0.1)
	n.rotation.x = 0.25
	var t := n.create_tween()
	t.tween_property(n, "position:y", at.y + 1.55, 0.16).set_trans(Tween.TRANS_SINE)
	t.tween_property(n, "position:y", at.y + 0.85, 0.14).set_trans(Tween.TRANS_SINE)
	t.tween_property(n, "scale", Vector3(1.35, 0.1, 1.35), 0.16)
	t.tween_callback(n.queue_free)

# A cube that is cut out of whoever is there.
static func boolean(parent: Node, at: Vector2) -> void:
	if not enabled:
		return
	var m := flat(Color(1, 0.55, 0.15, 0.45))
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var n := part(box(Vector3.ONE * 1.5), m, Vector3(at.x, at.y + 0.9, 0.2))
	parent.add_child(n)
	n.rotation = Vector3(0.4, 0.6, 0)
	n.scale = Vector3.ONE * 0.1
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.07)
	t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.1)
	t.tween_callback(n.queue_free)
	shatter(parent, at + Vector2(0, 0.9), 10, 0.16, Color(0.66, 0.66, 0.68))

# Small cubes flying apart.
static func shatter(parent: Node, at: Vector2, count: int, size: float, color: Color) -> void:
	if not enabled:
		return
	for i in count:
		var n := part(box(Vector3.ONE * size * randf_range(0.6, 1.3)), flat(color if i % 3 else Color(1, 0.55, 0.15)))
		parent.add_child(n)
		n.position = Vector3(at.x + randf_range(-0.4, 0.4), at.y + randf_range(-0.4, 0.4), randf_range(0.0, 0.5))
		var to := n.position + Vector3(randf_range(-2.2, 2.2), randf_range(-0.6, 2.0), randf_range(0, 0.6))
		var t := n.create_tween().set_parallel()
		t.tween_property(n, "position", to, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(n, "rotation", Vector3(randf_range(-6, 6), randf_range(-6, 6), 0), 0.5)
		t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.2).set_delay(0.32)
		t.chain().tween_callback(n.queue_free)

# A rectangle over somebody in which everything is blurred, smeared or inverted.
static func filter() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 2.1)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/filter.gdshader")
	m.render_priority = 5
	var n := part(quad, m)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func eraser() -> Node3D:
	var root := Node3D.new()
	root.add_child(part(box(Vector3(0.26, 0.42, 0.2)), flat(Color(0.95, 0.5, 0.55)), Vector3(0, 0.36, 0)))
	root.add_child(part(box(Vector3(0.28, 0.34, 0.22)), flat(Color(0.25, 0.45, 0.85))))
	root.add_child(part(box(Vector3(0.285, 0.06, 0.225)), flat(Color(0.95, 0.95, 0.95)), Vector3(0, 0.06, 0)))
	return root

# The bucket of Bucket fill. Children: Pail turns, Pour is the falling paint, Flood what is on the floor.
static func bucket(color: Color) -> Node3D:
	var root := Node3D.new()
	var pail := Node3D.new()
	pail.name = "Pail"
	root.add_child(pail)
	var metal := flat(Color(0.72, 0.74, 0.78), 0.35)
	metal.metallic = 0.5
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := CylinderMesh.new()
	wall.top_radius = 0.72
	wall.bottom_radius = 0.52
	wall.height = 1.15
	wall.cap_top = false
	pail.add_child(part(wall, metal))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.69
	rim.outer_radius = 0.78
	pail.add_child(part(rim, metal, Vector3(0, 0.57, 0)))
	var full := CylinderMesh.new()
	full.top_radius = 0.68
	full.bottom_radius = 0.68
	full.height = 0.04
	pail.add_child(part(full, glow(color, 1.0), Vector3(0, 0.45, 0)))
	var handle := TorusMesh.new()
	handle.inner_radius = 0.7
	handle.outer_radius = 0.75
	var bow := part(handle, metal, Vector3(0, 0.55, 0))
	bow.rotation.x = 1.1
	pail.add_child(bow)
	var stream := CylinderMesh.new()
	stream.top_radius = 0.36
	stream.bottom_radius = 0.52
	stream.height = 1.0
	var pour := part(stream, glow(color, 1.0))
	pour.name = "Pour"
	pour.visible = false
	root.add_child(pour)
	var flood := decal("splat", 6.0, color)
	flood.name = "Flood"
	flood.visible = false
	root.add_child(flood)
	return root

# A mouse pointer to hit somebody with. The tip is far up, the hands hold the other end.
static func cursor() -> Node3D:
	var root := Node3D.new()
	var flat_ := PackedVector2Array()
	for p in Xfwm.ARROW:
		flat_.append(Vector2((p.x - 5.5) / 16.5, (15.0 - p.y) / 16.5).rotated(0.38))
	root.add_child(part(slab(flat_, 0.05), flat(Color(0.97, 0.97, 0.97))))
	var edge := Geometry2D.offset_polygon(flat_, 0.045)
	root.add_child(part(slab(edge[0], 0.036), flat(Color(0.05, 0.05, 0.06))))
	for n in root.get_children():
		n.material_override = n.material_override.duplicate()
		n.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	return root

# A flat shape with some thickness.
static func slab(shape: PackedVector2Array, half: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(shape)
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, side))
		for i in tris:
			st.add_vertex(Vector3(shape[i].x, shape[i].y, half * side))
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var out := (b - a).orthogonal().normalized()
		st.set_normal(Vector3(out.x, out.y, 0))
		for v in [Vector3(a.x, a.y, half), Vector3(b.x, b.y, half), Vector3(b.x, b.y, -half), Vector3(a.x, a.y, half), Vector3(b.x, b.y, -half), Vector3(a.x, a.y, -half)]:
			st.add_vertex(v)
	return st.commit()

# The button that closes a window, closing on somebody.
static func close_button(parent: Node, at: Vector2) -> void:
	if not enabled:
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.position = Vector3(at.x, at.y + 0.9, 0.55)
	for turn in [PI / 4, -PI / 4]:
		for layer in [[0.3, Color(0.05, 0.05, 0.06), 0.0], [0.2, Color(1, 0.25, 0.25), 0.02]]:
			var n := part(box(Vector3(2.0 + layer[0] * 0.5, layer[0], 0.02)), glow(layer[1], 1.3), Vector3(0, 0, layer[2]))
			n.rotation.z = turn
			root.add_child(n)
	root.scale = Vector3.ONE * 1.7
	var t := root.create_tween()
	t.tween_property(root, "scale", Vector3.ONE * 0.75, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_interval(0.16)
	t.tween_property(root, "scale", Vector3(1.1, 0.01, 1), 0.12)
	t.tween_callback(root.queue_free)

# KWin's Fall apart: a window goes to pieces.
static func apart(parent: Node, at: Vector3, color: Color) -> void:
	if not enabled:
		return
	for i in 18:
		var n := part(box(Vector3(randf_range(0.12, 0.32), randf_range(0.1, 0.24), 0.02)), flat([Color(0.94, 0.94, 0.95), Color(0.28, 0.31, 0.34), Color(0.24, 0.68, 0.91), color][i % 4]))
		parent.add_child(n)
		n.position = at + Vector3(randf_range(-0.4, 0.4), randf_range(-0.6, 0.6), 0)
		var way := Vector3(n.position.x - at.x, n.position.y - at.y, randf_range(-0.2, 0.5)).normalized() * randf_range(1.0, 2.6)
		var t := n.create_tween().set_parallel()
		t.tween_property(n, "position", n.position + way, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(n, "rotation", Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)), 0.7)
		t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.35).set_delay(0.35)
		t.chain().tween_callback(n.queue_free)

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
# Spikes on all sides of a ball.
static func spikes(color: Color, mid: Vector3, radius: float) -> Node3D:
	var root := Node3D.new()
	root.position = mid
	root.scale = Vector3.ONE * 0.01
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.055
	cone.height = 0.34
	cone.radial_segments = 6
	var mat := flat(color)
	for n in 44:   # evenly spread
		var y := 1.0 - 2.0 * (n + 0.5) / 44.0
		var a := n * 2.39996
		var way := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var s := part(cone, mat, way * radius)
		s.quaternion = Quaternion(Vector3.UP, way) if y > -0.99 else Quaternion(Vector3.RIGHT, PI)
		root.add_child(s)
	return root

# What runs along the ground above a tunnel.
static func mound() -> Node3D:
	var root := Node3D.new()
	for q in [[0.0, 0.42, 0.0], [0.34, 0.26, 0.15], [-0.36, 0.28, -0.1], [0.05, 0.25, 0.36]]:
		var b := part(ball(q[1], Color.WHITE).mesh, flat(Color(0.5, 0.48, 0.45)), Vector3(q[0], 0, q[2]))
		b.scale.y = 0.75
		root.add_child(b)
	return root

# The big letters of W^X.
static func letter(parent: Node, at: Vector3, text: String, dir: int) -> void:
	if not enabled:
		return
	var l := Label3D.new()
	l.text = text
	l.font_size = 260
	l.outline_size = 40
	l.pixel_size = 0.005
	l.modulate = Color(1, 0.88, 0.15)
	l.outline_modulate = Color(0.08, 0.06, 0.0)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = at
	l.scale = Vector3.ONE * 0.4
	parent.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector3.ONE * 1.1, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.2)
	t.tween_property(l, "position", at + Vector3(dir * 0.5, 0.5, 0), 0.25)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.25)
	t.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.25)
	t.tween_callback(l.queue_free)

static func firewall() -> Node3D:
	var root := Node3D.new()
	for n in 15:   # it really burns, see Duel.step_wall
		var s := sheet("flame", 5, 5, 2.2)
		s.name = "Flame%d" % n
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.position = Vector3(0.12 if n % 2 == 0 else -0.12, 0.3 + (n / 3) * 1.45, 0.75 - (n % 3) * 0.9)
		root.add_child(s)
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
	l.position = Vector3(0, 2.3, 1.2)
	l.render_priority = 20
	l.outline_render_priority = 19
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

static func tag(text: String, high: float, points := 40) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = points
	l.pixel_size = 0.0055
	l.outline_size = 12
	l.no_depth_test = true
	l.position = Vector3(0, high, 0.4)
	return l

static func round_part(radius: float, thick: float, color: Color) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = thick
	m.radial_segments = 32
	var n := part(m, flat(color, 0.4))
	n.rotation.x = PI / 2
	return n

# What eMule opens, see Files.LIST. The first child is what turns.
static func file(n: int) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var add := func(size: Vector3, color: Color, at := Vector3.ZERO, turn := 0.0) -> void:
		var q := part(box(size), flat(color), at)
		q.rotation.z = turn
		body.add_child(q)
	var high := 0.55
	match n:
		0, 1:   # a sheet of paper
			add.call(Vector3(0.42, 0.54, 0.05), Color(0.95, 0.95, 0.95) if n == 1 else Color(0.6, 0.6, 0.6))
			for i in 4 if n == 1 else 1:
				add.call(Vector3(0.3 if i < 3 else 0.18, 0.035, 0.06), Color(0.25, 0.3, 0.4), Vector3(0.0 if i < 3 else -0.06, 0.16 - i * 0.1, 0.0))
		2:   # a cat in a frame
			add.call(Vector3(0.62, 0.62, 0.05), Color(0.35, 0.75, 1))
			add.call(Vector3(0.4, 0.34, 0.12), Color(1, 0.6, 0.2), Vector3(0, -0.05, 0.03))
			for s in [-1, 1]:
				add.call(Vector3(0.14, 0.14, 0.1), Color(1, 0.6, 0.2), Vector3(s * 0.13, 0.13, 0.03), PI / 4)
				add.call(Vector3(0.05, 0.09, 0.04), Color(0.05, 0.05, 0.05), Vector3(s * 0.09, 0.0, 0.09))
			add.call(Vector3(0.06, 0.04, 0.04), Color(1, 0.5, 0.6), Vector3(0, -0.09, 0.09))
		3:   # two notes
			for s in [-1, 1]:
				var q := ball(0.13, Color(0.3, 0.9, 0.5))
				q.position = Vector3(s * 0.2, -0.22, 0)
				body.add_child(q)
				add.call(Vector3(0.05, 0.5, 0.05), Color(0.2, 0.7, 0.4), Vector3(s * 0.2 + 0.1, 0.03, 0))
			add.call(Vector3(0.45, 0.12, 0.05), Color(0.2, 0.7, 0.4), Vector3(0.1, 0.27, 0))
		4:   # a folder with a zip
			add.call(Vector3(0.8, 0.6, 0.18), Color(1, 0.8, 0.3))
			add.call(Vector3(0.3, 0.1, 0.18), Color(1, 0.8, 0.3), Vector3(-0.22, 0.34, 0))
			for i in 7:
				add.call(Vector3(0.09, 0.045, 0.2), Color(0.3, 0.3, 0.35), Vector3(0.04 * (1 if i % 2 else -1), 0.26 - i * 0.085, 0.01))
		5:   # a window that wants to be clicked
			add.call(Vector3(0.95, 0.66, 0.1), Color(0.83, 0.82, 0.8))
			add.call(Vector3(0.95, 0.14, 0.12), Color(0.05, 0.2, 0.6), Vector3(0, 0.27, 0))
			add.call(Vector3(0.12, 0.09, 0.14), Color(0.85, 0.2, 0.15), Vector3(0.39, 0.27, 0))
			add.call(Vector3(0.4, 0.15, 0.13), Color(0.3, 0.8, 0.35), Vector3(0, -0.18, 0))
			high = 0.6
		6, 8:   # a reel of film
			var r := 0.45 if n == 6 else 0.7
			body.add_child(round_part(r, 0.22 if n == 6 else 0.36, Color(0.16, 0.16, 0.18)))
			for z in [-1, 1]:
				var side := round_part(r * 0.94, 0.03, Color(0.75, 0.76, 0.8))
				side.position.z = z * (0.12 if n == 6 else 0.19)
				body.add_child(side)
				for i in 5:
					var hole := round_part(r * 0.2, 0.05, Color(0.1, 0.1, 0.12))
					hole.position = Vector3(cos(i * TAU / 5) * r * 0.55, sin(i * TAU / 5) * r * 0.55, side.position.z)
					body.add_child(hole)
			high = r + 0.3
		7:   # a pile of books with a belt
			for i in 3:
				add.call(Vector3(0.7, 0.19, 0.4), [Color(0.6, 0.25, 0.65), Color(0.2, 0.4, 0.85), Color(0.25, 0.65, 0.3)][i], Vector3(0, 0.2 - i * 0.2, 0))
			add.call(Vector3(0.13, 0.64, 0.43), Color(0.45, 0.28, 0.12))
			high = 0.6
		9:   # a disc
			body.add_child(round_part(Files.DISC_WIDE, 0.07, Color(0.78, 0.76, 0.9)))
			body.add_child(round_part(Files.DISC_WIDE * 0.93, 0.09, Color(0.45, 0.38, 0.7)))
			body.add_child(round_part(0.38, 0.11, Color(0.85, 0.85, 0.92)))
			body.add_child(round_part(0.15, 0.13, Color(0.12, 0.12, 0.15)))
			for i in 6:   # light on it
				add.call(Vector3(0.62, 0.05, 0.1), Color.from_hsv(i / 6.0, 0.35, 1.0), Vector3(cos(i * 0.14) * 0.76, sin(i * 0.14) * 0.76, 0.01), i * 0.14)
			high = Files.DISC_WIDE + 0.35
	root.add_child(tag(Files.LIST[n][0], high))
	return root

# What comes out of an archive: pictures, or letters.
static func file_piece(n: int, text: String) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	if n == 4:
		body.add_child(part(box(Vector3(0.52, 0.42, 0.04)), flat(Color(0.96, 0.96, 0.96))))
		body.add_child(part(box(Vector3(0.44, 0.32, 0.05)), flat(Color(0.4, 0.7, 1))))
		body.add_child(part(box(Vector3(0.44, 0.11, 0.06)), flat(Color(0.3, 0.7, 0.3)), Vector3(0, -0.11, 0)))
	else:
		var l := tag(text, 0.0, 150)
		l.modulate = Color(1, 0.95, 0.8)
		l.outline_modulate = Color(0.2, 0.1, 0.3)
		l.outline_size = 30
		l.position.z = 0.1
		body.add_child(l)
	return root

# The file that the peers put together: six parts, not yet there, and what is written over them.
static func torrent() -> Node3D:
	var root := Node3D.new()
	for i in 6:
		root.add_child(part(box(Vector3(0.62, 0.42, 0.5)), flat([Files.BLUE, Files.BLUE.lightened(0.25)][(i + i / 3) % 2]), Vector3((i % 3 - 1) * 0.65, (i / 3) * 0.45 - 0.22, 0)))
	root.add_child(tag("", 0.75))
	return root

# A shared folder, as every file manager draws it: blue, with a hand under it.
static func folder() -> Node3D:
	var root := Node3D.new()
	var blue := Color(0.35, 0.6, 1)
	root.add_child(part(box(Vector3(0.9, 0.62, 0.12)), flat(blue)))
	root.add_child(part(box(Vector3(0.34, 0.12, 0.12)), flat(blue), Vector3(-0.26, 0.35, 0)))
	root.add_child(part(box(Vector3(0.8, 0.4, 0.14)), flat(blue.lightened(0.45)), Vector3(0, -0.06, 0.01)))
	root.add_child(part(box(Vector3(0.75, 0.13, 0.3)), flat(Color(1, 0.8, 0.62)), Vector3(0.12, -0.38, 0.05)))
	root.add_child(part(box(Vector3(0.24, 0.22, 0.3)), flat(Color(0.2, 0.35, 0.8)), Vector3(0.58, -0.38, 0.05)))
	return root

# A part on its way from the foe into eMule's bar.
static func chunk(parent: Node, at: Vector3, to: Node3D) -> void:
	if not enabled:
		return
	var n := part(box(Vector3(0.3, 0.3, 0.3)), glow(Files.BLUE))
	n.position = at
	parent.add_child(n)
	var t := n.create_tween()
	t.tween_method(func(k: float) -> void:
		n.position = at.lerp(to.position + Vector3(0, 2.1, 0.5), k) + Vector3(0, sin(k * PI) * 0.9, 0)
		n.rotation = Vector3(k * 5.0, k * 7.0, 0)
		n.scale = Vector3.ONE * (1.0 - k * 0.6), 0.0, 1.0, 0.32)
	t.tween_callback(n.queue_free)

# A round yellow face: 0 happy, 1 crying, 2 angry. The first child is the head.
static func smiley(mood: int) -> Node3D:
	var root := Node3D.new()
	var head := part(ball_of(0.3), flat(Color(1, 0.85, 0.2), 0.5))
	root.add_child(head)
	var dark := flat(Color(0.12, 0.08, 0.05))
	for s in [-1, 1]:
		var eye := part(box(Vector3(0.06, 0.12, 0.05)), dark, Vector3(s * 0.1, 0.08, 0.27))
		root.add_child(eye)
		if mood == 2:
			var brow := part(box(Vector3(0.17, 0.045, 0.05)), dark, Vector3(s * 0.11, 0.17, 0.26))
			brow.rotation.z = s * 0.5
			root.add_child(brow)
		elif mood == 1:
			root.add_child(part(box(Vector3(0.06, 0.16, 0.04)), glow(Color(0.35, 0.7, 1), 0.8), Vector3(s * 0.1, -0.07, 0.29)))
	for i in 7:   # the mouth
		var k := (i - 3) / 3.0
		var y := -0.12 + (k * k * 0.08 if mood == 0 else -k * k * 0.08)
		root.add_child(part(box(Vector3(0.055, 0.045, 0.05)), dark, Vector3(k * 0.14, y, 0.275 - absf(k) * 0.02)))
	return root

static func ball_of(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2
	m.radial_segments = 24
	m.rings = 12
	return m

static func anger(node: Node3D, mad: float) -> void:
	var m: StandardMaterial3D = node.get_child(0).material_override
	m.albedo_color = Color(1, 0.85, 0.2).lerp(Color(1, 0.12, 0.05), mad)
	m.emission_enabled = mad > 0.7
	m.emission = Color(1, 0.1, 0.0) * (mad - 0.7) * 2.0

static func tear(parent: Node, at: Vector3, deep: float) -> void:
	if not enabled:
		return
	var n := part(box(Vector3(0.045, 0.2, 0.045)), glow(Color(0.4, 0.75, 1), 1.0), at)
	parent.add_child(n)
	var t := n.create_tween()
	t.tween_property(n, "position:y", at.y - deep, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(n.queue_free)

static func feathers(parent: Node, at: Vector3, dir: int, count: int) -> void:
	if not enabled:
		return
	for i in count:
		var n := part(box(Vector3(0.24, 0.07, 0.02)), flat(Color(0.62, 0.42, 0.8).lerp(Color.WHITE, randf() * 0.5)), at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), 0))
		parent.add_child(n)
		n.rotation.z = randf() * TAU
		var t := n.create_tween().set_parallel()
		var long := randf_range(0.4, 0.75)
		t.tween_property(n, "position", n.position + Vector3(dir * randf_range(0.3, 1.3), randf_range(-0.7, 0.5), randf_range(0, 0.4)), long).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(n, "rotation", Vector3(randf() * 4, randf() * 4, n.rotation.z + randf_range(-3, 3)), long)
		t.tween_property(n, "scale", Vector3.ONE * 0.05, 0.2).set_delay(long - 0.2)
		t.chain().tween_callback(n.queue_free)

# One of Pidgin's conversations, as a window in the air.
static func chat(text: String) -> Node3D:
	var root := Node3D.new()
	root.add_child(part(box(Vector3(1.2, 0.86, 0.06)), flat(Color(0.9, 0.9, 0.88))))
	root.add_child(part(box(Vector3(1.2, 0.15, 0.08)), flat(Color(0.27, 0.51, 0.83)), Vector3(0, 0.36, 0)))
	root.add_child(part(box(Vector3(1.12, 0.36, 0.075)), flat(Color.WHITE), Vector3(0, 0.08, 0)))
	root.add_child(part(box(Vector3(1.12, 0.17, 0.075)), flat(Color.WHITE), Vector3(0, -0.31, 0)))
	root.add_child(part(box(Vector3(0.08, 0.07, 0.09)), flat(Color(0.85, 0.25, 0.2)), Vector3(0.53, 0.36, 0)))
	for i in 4:   # Font, Insert, Smile!, Attention!
		root.add_child(part(box(Vector3(0.07, 0.07, 0.08)), flat([Color(0.3, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(1, 0.8, 0.2), Color(0.9, 0.4, 0.2)][i]), Vector3(-0.48 + i * 0.14, -0.165, 0)))
	for q in [["Pidgin", Vector3(-0.55, 0.36, 0.05), 30, Color.WHITE], ["(%02d:%02d) Pidgin:" % [randi() % 24, randi() % 60], Vector3(-0.53, 0.19, 0.045), 24, Color(0.75, 0.15, 0.1)], [text, Vector3(-0.53, 0.03, 0.045), 46, Color(0.08, 0.08, 0.08)]]:
		var l := Label3D.new()
		l.text = q[0]
		l.font_size = q[2]
		l.outline_size = 0
		l.pixel_size = 0.0042
		l.modulate = q[3]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = q[1]
		root.add_child(l)
	return root

# As in a task bar: somebody wrote.
static func flash_chat(node: Node3D, on: bool) -> void:
	node.get_child(1).material_override.albedo_color = Color(1, 0.6, 0.1) if on else Color(0.27, 0.51, 0.83)

static func petal() -> Node3D:
	var root := Node3D.new()
	var n := part(ball_of(0.2), flat(Color(1, 0.55, 0.75)))
	n.scale = Vector3(1.5, 0.8, 0.4)
	root.add_child(n)
	return root

# The old messengers of the group chat, made up here: a flower, a butterfly, somebody running, and a #.
static func messenger(n: int) -> Node3D:
	var root := Node3D.new()
	match n:
		0:
			for i in 7:
				var q := part(ball_of(0.19), flat(Color(1, 0.5, 0.72) if i % 2 else Color(1, 0.75, 0.88)), Vector3(cos(i * TAU / 7), sin(i * TAU / 7), 0) * 0.33)
				q.scale = Vector3(1, 1, 0.5)
				root.add_child(q)
			root.add_child(part(ball_of(0.21), flat(Color(1, 0.85, 0.25)), Vector3(0, 0, 0.06)))
			for s in [-1, 1]:
				root.add_child(part(box(Vector3(0.045, 0.09, 0.04)), flat(Color(0.1, 0.1, 0.1)), Vector3(s * 0.07, 0.03, 0.26)))
		1:
			for s in [-1, 1]:
				var wing := Node3D.new()
				root.add_child(wing)
				for q in [[Vector3(0.3, 0.2, 0), 0.27, Color(0.35, 0.45, 1)], [Vector3(0.23, -0.2, 0), 0.2, Color(0.75, 0.4, 1)], [Vector3(0.32, 0.22, 0.04), 0.13, Color(0.7, 0.9, 1)]]:
					var m := part(ball_of(q[1]), flat(q[2]), q[0] * Vector3(s, 1, 1))
					m.scale = Vector3(1, 1, 0.22)
					wing.add_child(m)
			root.add_child(part(box(Vector3(0.09, 0.52, 0.1)), flat(Color(0.15, 0.15, 0.25))))
		2:
			var teal := flat(Color(0.1, 0.72, 0.68))
			root.add_child(part(ball_of(0.17), teal, Vector3(0.12, 1.12, 0)))
			var body := part(box(Vector3(0.2, 0.5, 0.18)), teal, Vector3(0.03, 0.72, 0))
			body.rotation.z = -0.25
			root.add_child(body)
			for i in 4:   # legs, then arms
				var joint := Node3D.new()
				joint.position = Vector3(-0.03, 0.5, 0.07 * (1 if i % 2 else -1)) if i < 2 else Vector3(0.1, 0.92, 0.13 * (1 if i % 2 else -1))
				joint.add_child(part(box(Vector3(0.12, 0.5 if i < 2 else 0.4, 0.12)), teal, Vector3(0, -0.25 if i < 2 else -0.2, 0)))
				root.add_child(joint)
		3:
			var gray := flat(Color(0.35, 0.9, 0.45))
			for s in [-1, 1]:
				var up := part(box(Vector3(0.14, 1.0, 0.16)), gray, Vector3(s * 0.17, 0, 0))
				up.rotation.z = -0.15
				root.add_child(up)
				root.add_child(part(box(Vector3(0.95, 0.14, 0.16)), gray, Vector3(0, s * 0.17, 0)))
	return root

static func pose_messenger(node: Node3D, n: int, k: int, dir: int) -> void:
	match n:
		1:
			for s in 2:
				node.get_child(s).rotation.y = (1 if s == 0 else -1) * (0.55 + sin(k * 0.55) * 0.6)
		2:
			node.scale.x *= dir
			for i in 4:
				node.get_child(2 + i).rotation.z = sin(k * 0.4 + (PI if i in [1, 2] else 0.0)) * 0.95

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
static func lock_on(node: Node3D, at: Vector3, sure: float, color: Color, size := 1.0) -> void:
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
	n.global_transform = Transform3D(Basis(Vector3.BACK, (1.0 - sure) * PI / 2).scaled(Vector3.ONE * lerpf(2.0, 0.95, sure) * size), at)
	n.visible = sure < 0.6 or int(sure * 20) % 2 == 0   # blinks once it is sure

static func lock_off(node: Node3D) -> void:
	var n := node.get_node_or_null("Lock")
	if n:
		n.queue_free()
