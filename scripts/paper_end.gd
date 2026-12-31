class_name PaperEnd
extends Node3D
# How a knock-out looks in Larry's paper world: a flat picture is taken of the loser, and something happens
# to it that can only happen to paper. Only for show; which one it is comes from the duel.

const KINDS := ["torn", "shredded", "crumpled", "burnt", "folded", "erased"]
const SAID := {"torn": "TORN APART", "shredded": "SHREDDED", "crumpled": "CRUMPLED", "burnt": "BURNT", "folded": "FOLDED", "erased": "ERASED"}
const WIDE := 3.4            # metres on the picture
const MIDDLE := 0.95         # height of its centre
const BODY := 2.1            # what the fighter takes of it
const FPS := 12.0

var kind := ""
var dir := 1
var age := 0.0
var shown := -1
var color := Color.WHITE
var arena: Arena
var paint := ShaderMaterial.new()
var parts := []              # [node, middle, own numbers]
var ball: Node3D
var plane: Paper
var rubber: Node3D
var where := Vector2.ZERO
var duel: Duel

static func make(d: Duel, f: Fighter, what: String, towards: int) -> void:
	if not Fx.enabled:
		return
	var e := PaperEnd.new()
	e.kind = what
	e.dir = towards
	e.color = f.info.color
	e.arena = d.arena
	e.duel = d
	e.where = f.pos
	d.add_child(e)
	e.position = Vector3(f.pos.x, f.pos.y, 0.12)
	e.take_picture(f)
	e.build()
	e.show_at(0.0)

func take_picture(f: Fighter) -> void:
	var v := SubViewport.new()
	v.size = Vector2i(640, 640)
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = WIDE
	c.position = Vector3(0, MIDDLE, 6)
	v.add_child(c)
	c.current = true
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.9
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 20, 0)
	v.add_child(sun)
	var rig := Rig.new()
	v.add_child(rig)
	rig.setup(f.id)
	rig.rotation.y = f.facing * deg_to_rad(66)
	rig.cut_out(true)
	rig.pose("dizzy", 1.0, 0.0, 0.0)
	if rig.paper is Geeko:
		rig.paper.wear(1.0)
	paint.shader = preload("res://art/ending.gdshader")
	paint.set_shader_parameter("picture", v.get_texture())
	var edge := (WIDE - BODY) / 2 / WIDE
	paint.set_shader_parameter("part", Vector4(edge, edge, BODY / WIDE, BODY / WIDE))

# A piece of the picture. The corners are in metres from its centre.
func piece(corners: PackedVector2Array, numbers := []) -> void:
	var middle := Vector2.ZERO
	for q in corners:
		middle += q / corners.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in Geometry2D.triangulate_polygon(corners):
		var q := corners[n]
		st.set_uv(Vector2(0.5 + q.x / WIDE, 0.5 - q.y / WIDE))
		st.add_vertex(Vector3(q.x - middle.x, q.y - middle.y, 0))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = paint
	add_child(m)
	parts.append([m, middle + Vector2(0, MIDDLE), numbers])

func build() -> void:
	var h := WIDE / 2
	match kind:
		"torn":
			var left := PackedVector2Array([Vector2(-h, h)])
			var right := PackedVector2Array([Vector2(h, h)])
			for n in 12:   # a ragged line down the middle
				var q := Vector2((0.09 if n % 2 else -0.09) + randf_range(-0.05, 0.05), h - WIDE * n / 11.0)
				left.append(q)
				right.append(q)
			left.append(Vector2(-h, -h))
			right.append(Vector2(h, -h))
			piece(left, [-1.0, 0.0])
			piece(right, [1.0, 0.0])
		"shredded":
			for n in 15:
				var x := -BODY / 2 + BODY * n / 15.0
				var w := BODY / 15.0
				piece(PackedVector2Array([Vector2(x, h), Vector2(x + w, h), Vector2(x + w, -h), Vector2(x, -h)]), [(n - 7) / 7.0, randf_range(0.0, 0.35)])
		_:
			piece(PackedVector2Array([Vector2(-h, h), Vector2(h, h), Vector2(h, -h), Vector2(-h, -h)]))
	match kind:
		"crumpled":
			ball = MeshInstance3D.new()
			ball.mesh = crumpled_ball()
			add_child(ball)
		"folded":
			plane = Paper.new()
			plane.add_child(plane.plane)
			plane.fold_plane(0.0, color)
			add_child(plane)
		"erased":
			rubber = Node3D.new()
			rubber.add_child(Fx.part(Fx.box(Vector3(0.34, 0.5, 0.1)), plain(Color(1, 0.5, 0.6))))
			rubber.add_child(Fx.part(Fx.box(Vector3(0.38, 0.36, 0.12)), plain(Color(0.25, 0.4, 0.85)), Vector3(0, 0.26, 0)))
			rubber.position.z = 0.15
			add_child(rubber)

static func plain(c: Color) -> StandardMaterial3D:
	var m := Fx.flat(c)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

# White paper with creases, and what can still be seen of the loser's colour.
func crumpled_ball() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := []
	for i in 7:
		var ring := []
		for j in 10:
			var up := PI * i / 6.0
			var round_ := TAU * j / 10.0
			ring.append(Vector3(sin(up) * cos(round_), cos(up), sin(up) * sin(round_)) * 0.36 * (1.0 if i in [0, 6] else randf_range(0.78, 1.12)))
		at.append(ring)
	for i in 6:
		for j in 10:
			var k := (j + 1) % 10
			for t in [[at[i][j], at[i][k], at[i + 1][j]], [at[i][k], at[i + 1][k], at[i + 1][j]]]:
				var shade := randf_range(0.62, 1.0)
				st.set_color(((color if randf() < 0.35 else Color.WHITE) * shade).lerp(Color(shade, shade, shade), 0.25))
				for q in t:
					st.add_vertex(q)
	var mesh := st.commit()
	var m := plain(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	return mesh

func _process(dt: float) -> void:
	age += dt
	var picture := int(age * FPS)
	if picture == shown:
		return
	shown = picture
	show_at(picture / FPS)

# How high the ground is under a place next to where it happened, or far below.
func ground(x: float) -> float:
	var y := arena.top_at(where.x + x, where.y) if is_instance_valid(arena) else Arena.NONE
	return y - where.y if y != Arena.NONE else -12.0

func show_at(t: float) -> void:
	match kind:
		"torn", "shredded":   # pulled apart, then every piece topples over
			for p in parts:
				var out: float = p[2][0]
				var pull := smoothstep(0.0, 0.5, t)
				var late := maxf(t - 0.5 - p[2][1], 0.0)
				var tilt := minf(late * late * 3.2, 1.45)
				var x: float = p[1].x + out * ((0.3 if kind == "torn" else 0.45) * pull + minf(late, 0.7) * 0.5)
				var floor_ := ground(x)
				var y := floor_ + 0.05 + MIDDLE * cos(tilt)
				if floor_ < -6.0:   # nothing under it
					y = MIDDLE - late * late * 4.5
				p[0].position = Vector3(x, y, 0.004 * absf(out))
				p[0].rotation = Vector3(tilt, 0, -out * 0.1 * pull * cos(tilt))
		"crumpled":
			var press := smoothstep(0.0, 0.42, t)
			parts[0][0].visible = press < 1.0
			parts[0][0].position = Vector3(0, MIDDLE, 0)
			parts[0][0].scale = Vector3(1.0 - press * 0.75 + 0.1 * float(shown % 2), 1.0 - press * 0.8, 1)
			parts[0][0].rotation.z = press * 0.9 * dir
			ball.visible = press >= 1.0
			var roll := maxf(t - 0.42, 0.0)
			var x := dir * 2.6 * (1.0 - exp(-roll * 1.1))   # slower and slower
			var high := MIDDLE
			var fall := roll
			var up := 1.2
			for n in 6:   # bounces, each lower
				var time := (up + sqrt(up * up + 2.0 * 9.0 * maxf(high - 0.33, 0.0))) / 9.0
				if fall <= time or n == 5:
					break
				fall -= time
				high = 0.33
				up = 3.4 * pow(0.62, n)
			var y := maxf(high + up * fall - 4.5 * fall * fall, 0.33) if up > 0.6 else 0.33
			if ground(x) < -6.0:   # over the edge
				where_fell = minf(where_fell, roll) if where_fell >= 0.0 else roll
				y = 0.33 - 9.0 * (roll - where_fell) * (roll - where_fell)
			else:
				y += ground(x)
			ball.position = Vector3(x, y, 0)
			ball.rotation.z = -x * 2.9
		"burnt":
			paint.set_shader_parameter("burnt", clampf(t / 1.7, 0.001, 1.2))
			parts[0][0].position = Vector3(0, MIDDLE, 0)
			if t > 0.05 and t < 1.7:
				var line := MIDDLE - BODY / 2 + BODY * clampf(t / 1.7 * 1.4 - 0.17, 0, 1)   # as in the shader
				duel.burst(position + Vector3(randf_range(-0.4, 0.4), line, 0.1), Color(0.9, 0.3, 0.05) if shown % 2 else Color(0.15, 0.15, 0.15), 5, 0.7)
		"folded":
			var fold := smoothstep(0.0, 0.45, t)
			parts[0][0].visible = fold < 1.0
			parts[0][0].position = Vector3(0, MIDDLE, 0)
			parts[0][0].scale = Vector3(1.0 - fold * 0.92, 1.0 - fold * 0.35, 1)
			parts[0][0].rotation.z = -fold * 1.2 * dir
			plane.visible = fold >= 1.0
			var fly := maxf(t - 0.45, 0.0)
			var now := path(fly)
			var next := path(fly + 0.02)
			plane.position = Vector3(now.x, now.y, 0.3)
			var way := next - now
			plane.rotation = Vector3(0, 0, way.angle())
			plane.plane.rotation = Vector3(0, deg_to_rad(66), 0)
			plane.plane.position = Vector3.ZERO
		"erased":
			var done := clampf(t / 1.8, 0.0, 1.0)
			paint.set_shader_parameter("rubbed", maxf(done, 0.001))
			parts[0][0].position = Vector3(0, MIDDLE, 0)
			parts[0][0].visible = done < 1.0
			var row := done * 5.0
			var x := fposmod(row, 1.0) if int(row) % 2 == 0 else 1.0 - fposmod(row, 1.0)
			rubber.visible = t < 2.0
			rubber.position = Vector3((x - 0.5) * BODY, MIDDLE + BODY / 2 - (floorf(minf(row, 4.9)) + 0.5) * BODY / 5.0 + 0.15, 0.15)
			rubber.rotation.z = 0.35 if int(row) % 2 == 0 else -0.15
			if done < 1.0 and shown % 2:
				duel.burst(position + rubber.position - Vector3(0, 0.3, 0), Color(1, 0.6, 0.68), 3, 0.5)

var where_fell := -1.0

# Up, one loop, and away.
func path(t: float) -> Vector2:
	const LOOP := 0.85
	var first := Vector2(dir * 1.6, 0.5)
	if t < 0.4:
		return Vector2(0, MIDDLE) + first * (t / 0.4)
	if t < 0.4 + LOOP:
		var a := (t - 0.4) / LOOP * TAU
		return Vector2(0, MIDDLE) + first + Vector2(dir * (sin(a) * 0.8 + a * 0.12), (1.0 - cos(a)) * 0.8)
	var rest := t - 0.4 - LOOP
	return Vector2(0, MIDDLE) + first + Vector2(dir * (TAU * 0.12 + rest * 7.0), rest * rest * 1.8)
