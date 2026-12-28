class_name Paper
extends Node3D
# A fighter who is a flat drawing: Larry. The drawing is cut into pieces (tools/larry.py). Each is a fine mesh
# hanging on anchors, which are the bones of a skeleton, so legs and tail bend instead of coming apart.
# He takes the place of the model in a Rig and has his own poses.

const APART := 0.0015      # between two pieces, metres
const CELL := 24.0         # of the mesh, in pixels of the drawing
# Degrees. Positive turns a leg forward, and the head and body nose up.
# lean: the body over the legs. rear: all of him, around his hind legs. nod: head forward. go, up: metres.
# turn: around himself. roll: over on his side. crumple, plane: 0 to 1.
const BASE := {"lean": 0.0, "rear": 0.0, "head": 0.0, "nod": 0.0, "go": 0.0, "up": 0.0, "turn": 0.0, "roll": 0.0, "tail": 0.0, "crumple": 0.0, "plane": 0.0,
	"hn": 0.0, "hnl": 0.0, "hf": 0.0, "hfl": 0.0, "fn": 0.0, "fnl": 0.0, "ff": 0.0, "ffl": 0.0}
const POSES := {
	"idle": {}, "menu": {},
	"air": {"lean": 6.0, "head": 10.0, "fn": 38.0, "fnl": -45.0, "ff": 18.0, "ffl": -50.0, "hn": -28.0, "hf": -42.0, "tail": -40.0},
	"dash": {"lean": -5.0, "head": -22.0, "nod": 0.06, "fn": 42.0, "ff": 30.0, "hn": -42.0, "hf": -30.0, "up": 0.08, "tail": -70.0},
	"block": {"turn": 58.0, "head": -12.0},
	"hit": {"rear": 14.0, "head": 24.0, "fn": 30.0, "ff": 12.0, "crumple": 1.0, "tail": 30.0},
	"dizzy": {"lean": -6.0, "head": -34.0, "crumple": 0.35, "fn": -8.0, "ff": 8.0},
	"ko": {"roll": 86.0, "head": -10.0, "crumple": 0.3},
	"win": {"rear": 34.0, "head": 12.0, "fn": 55.0, "fnl": -50.0, "ff": 25.0, "ffl": -45.0, "tail": -60.0},
	"headbutt_wind": {"lean": 8.0, "head": 30.0, "nod": -0.05, "go": -0.12},
	"headbutt": {"lean": -10.0, "head": -48.0, "nod": 0.12, "go": 0.22, "hn": -20.0, "hf": -26.0, "tail": -30.0},
	# turns around and kicks with his hind legs
	"mule_wind": {"turn": -110.0, "lean": -4.0, "hn": 24.0, "hf": 30.0, "head": -14.0},
	"mule": {"turn": -180.0, "rear": -24.0, "hn": -72.0, "hf": -58.0, "head": 20.0, "go": 0.35, "up": 0.25, "fn": 18.0, "ff": 26.0},
	"kick_wind": {"fn": -20.0, "ff": -10.0, "head": -10.0},
	"kick": {"rear": 12.0, "fn": 72.0, "ff": 55.0, "hn": -20.0, "hf": -30.0, "head": 14.0},
	"uppercut_wind": {"lean": -14.0, "head": -58.0, "nod": 0.05},
	"uppercut": {"rear": 38.0, "head": 34.0, "nod": 0.05, "fn": 40.0, "fnl": -55.0, "ff": 22.0, "ffl": -50.0},
	"sweep_wind": {"lean": 6.0, "fn": -22.0, "ff": -14.0},
	"sweep": {"lean": 5.0, "up": -0.16, "fn": 68.0, "ff": 56.0, "hn": 34.0, "hf": 40.0, "head": 10.0},
	"dive_wind": {"rear": 16.0, "fn": 60.0, "fnl": -70.0, "ff": 50.0, "ffl": -70.0, "hn": 20.0, "hf": 24.0},
	"dive": {"rear": -26.0, "head": -20.0, "fn": 24.0, "ff": 36.0, "hn": -20.0, "hf": -34.0, "tail": -80.0},
	"cast_wind": {"rear": 18.0, "head": 20.0, "fn": 45.0, "fnl": -60.0, "ff": 12.0},
	"cast": {"lean": -8.0, "head": -20.0, "nod": 0.1},
	"summon": {"rear": 26.0, "head": 30.0, "fn": 50.0, "fnl": -50.0, "ff": 24.0, "ffl": -40.0, "tail": -50.0},
	"emerge_wind": {"lean": 5.0, "head": 16.0, "nod": -0.03},
	"emerge": {"lean": -12.0, "head": -44.0, "nod": 0.12, "go": 0.1},
	"plane_wind": {"crumple": 0.5, "lean": -8.0, "head": -30.0},
	"plane": {"plane": 1.0},
}
const LIMBS := {"hn": "hind_near", "hnl": "hind_near_low", "hf": "hind_far", "hfl": "hind_far_low", "fn": "front_near", "fnl": "front_near_low", "ff": "front_far", "ffl": "front_far_low"}

static var meshes := {}
var skel := Skeleton3D.new()
var body := Node3D.new()       # everything flat, turned with him
var plane := Node3D.new()
var now := BASE.duplicate()
var paints := []               # materials
var size := 1.0                # metres in a pixel
var data: Dictionary
var ids := {}
var aim := Vector2.RIGHT       # where he is flying
var tail_was := 0.0

func build(info: Dictionary, height: float) -> void:
	data = info
	size = height / info.high
	add_child(body)
	body.add_child(skel)
	for a in info.anchors:
		ids[a[0]] = skel.add_bone(a[0])
		var at := place(a[2], a[3])
		if a[1] != "":
			skel.set_bone_parent(ids[a[0]], ids[a[1]])
			at -= skel.get_bone_global_rest(ids[a[1]]).origin
		skel.set_bone_rest(ids[a[0]], Transform3D(Basis.IDENTITY, at))
	skel.reset_bone_poses()
	var skin := skel.create_skin_from_rest_transforms()
	for n in info.layers.size():
		var layer: Array = info.layers[n]
		if not meshes.has(layer[0]):
			meshes[layer[0]] = sheet(layer)
		for back in [true, false]:
			var m := MeshInstance3D.new()
			m.mesh = meshes[layer[0]]
			m.skin = skin
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://art/paper.gdshader")
			paint.set_shader_parameter("art", load("res://characters/larry_%s.png" % layer[0]))
			paint.set_shader_parameter("back", back)
			paints.append(paint)
			m.material_override = paint
			m.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 5, 4))
			skel.add_child(m)
			m.skeleton = NodePath("..")
			m.position.x = (n + (0 if back else info.layers.size())) * APART
	add_child(plane)
	fold_plane(height)
	plane.visible = false

# A place on the drawing, standing on the ground and looking along +Z.
func place(x: float, y: float) -> Vector3:
	return Vector3(0, (data.foot - y) * size, (x - data.middle) * size)

static func ease_in(v: float, a: float, b: float) -> float:
	return smoothstep(a, b, v)

# One piece as a fine grid, with how much every point hangs on each anchor.
func sheet(layer: Array) -> ArrayMesh:
	var wide := ceili(layer[3] / CELL)
	var high := ceili(layer[4] / CELL)
	var spots := PackedVector3Array()
	var uvs := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var order := PackedInt32Array()
	for j in high + 1:
		for i in wide + 1:
			var uv := Vector2(float(i) / wide, float(j) / high)
			var x: float = layer[1] + uv.x * layer[3]
			var y: float = layer[2] + uv.y * layer[4]
			spots.append(place(x, y))
			uvs.append(uv)
			var on := [[ids[layer[5]], 1.0]]
			for limb in layer[6]:
				var inside: float = ease_in(x, limb[2] - 25, limb[2] + 25) * (1.0 - ease_in(x, limb[3] - 25, limb[3] + 25))
				if inside <= 0.0:
					continue
				var chain := []
				var left := inside
				for n in range(limb[0].size() - 1, -1, -1):   # from the tip up: what one does not hold, the one above it may
					var joint: float = data.anchors[ids[limb[0][n]]][3]
					var w: float = left * ease_in(y, joint - limb[1][n], joint + limb[1][n])
					left -= w
					chain.append([ids[limb[0][n]], w])
				on[0][1] = 1.0 - (inside - left)
				on.append_array(chain)
				break
			for n in 4:
				bones.append(on[n][0] if n < on.size() else 0)
				weights.append(on[n][1] if n < on.size() else 0.0)
			if i < wide and j < high:
				var at := j * (wide + 1) + i
				order.append_array([at, at + 1, at + wide + 1, at + 1, at + wide + 2, at + wide + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = spots
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# The same sheet of paper as a plane: two wings, a keel, his spots, and black edges like the drawing.
func fold_plane(height: float, spots := Color(0.012, 0.012, 0.012)) -> void:
	var nose := Vector3(0, 0, 0.62)
	var keel := Vector3(0, -0.24, -0.5)
	var l := Vector3(0.05, 0.03, -0.5)
	var r := Vector3(-0.05, 0.03, -0.5)
	var tip_l := Vector3(0.5, 0.16, -0.5)
	var tip_r := Vector3(-0.5, 0.16, -0.5)
	var white := Color(0.93, 0.93, 0.93)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in [[nose, l, tip_l, white], [nose, r, tip_r, white * 0.86], [nose, keel, l, white * 0.7], [nose, keel, r, white * 0.7]]:
		for n in 3:
			st.set_color(Color(t[3], 1))
			st.add_vertex(t[n])
	for w in [[l, tip_l], [r, tip_r]]:   # spots, just off the wings on both sides
		for q in [[0.35, 0.25, 0.62, 0.2, 0.55, 0.65], [0.72, 0.55, 0.97, 0.4, 0.95, 0.85], [0.7, 0.05, 0.98, 0.02, 0.9, 0.3]]:
			for side in [0.006, -0.006]:
				for n in 3:
					st.set_color(spots)
					st.add_vertex(nose.lerp(w[0].lerp(w[1], q[n * 2 + 1]), q[n * 2]) + Vector3(0, side, 0))
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mesh.material_override = mat
	plane.add_child(mesh)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	for e in [[nose, tip_l], [nose, tip_r], [nose, keel], [tip_l, l], [tip_r, r], [l, keel], [r, keel], [nose, l], [nose, r]]:
		var line := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.028, 0.028, e[0].distance_to(e[1]))
		line.mesh = box
		line.material_override = black
		plane.add_child(line)
		line.position = (e[0] + e[1]) / 2
		line.basis = Basis.looking_at(e[1] - e[0], Vector3.UP if absf((e[1] - e[0]).normalized().y) < 0.9 else Vector3.RIGHT)
	plane.position.y = height * 0.5

func knows(id: String) -> bool:
	return POSES.has(id)

# Too long for some places in the menus?
func long() -> bool:
	return true

func pick(on: bool) -> void:
	for p in paints:
		p.set_shader_parameter("picked", on)

func swing(bone: String, degrees: float) -> void:
	skel.set_bone_pose_rotation(ids[bone], Quaternion(Vector3.RIGHT, -deg_to_rad(degrees)))

func pose(id: String, speed: float, t: float, walk: float, color: Color) -> void:
	var want: Dictionary = BASE.merged(POSES.get(id, {}), true)
	for k in now:
		now[k] = lerpf(now[k], want[k], speed)
	var stride := sin(t * 13.0) * walk
	var rock := sin(t * 3.4) if id == "air" else 0.0   # a sheet of paper in the air
	var woozy := sin(t * 5.0) * 9.0 if id == "dizzy" else 0.0
	swing("root", 0.0)
	swing("body", now.lean + sin(t * 3.0) * 0.8 + stride * 1.5)
	swing("head", now.head - now.lean * 0.6 + sin(t * 3.0 + 0.6) * 2.0 - stride * 4.0 + woozy)
	var head := skel.get_bone_rest(ids.head).origin
	skel.set_bone_pose_position(ids.head, head + Vector3(0, 0, now.nod))
	for k in LIMBS:
		var step := 0.0
		if k.length() == 2:   # opposite corners together
			step = stride * 26.0 * (1.0 if k in ["hn", "ff"] else -1.0)
		else:
			step = -maxf(0.0, cos(t * 13.0) * (1.0 if k in ["hnl", "ffl"] else -1.0)) * 30.0 * walk
		swing(LIMBS[k], now[k] + step)
	for n in 3:
		swing("tail_%d" % (n + 1), sin(t * 2.6 - n * 0.8) * (6.0 + n * 4.0) + now.tail * (0.6 if n == 0 else 0.25))
	# The hind feet stay where they are when he rears up, the front ones when he bows.
	var pivot := Vector3(0, 0, (300.0 if now.rear >= 0.0 else 700.0) - data.middle) * size
	var up := Basis(Vector3.RIGHT, -deg_to_rad(now.rear + rock * 9.0))
	body.basis = Basis(Vector3.UP, deg_to_rad(now.turn) * -side()) * Basis(Vector3.BACK, deg_to_rad(now.roll) * lying()) * up
	body.position = Vector3(0, now.up + absf(stride) * 0.04, now.go) + body.basis * -pivot + pivot
	# Whatever is drawn in front has to be nearer to the camera, from both sides.
	var near := 1.0
	if is_inside_tree():
		var eye := get_viewport().get_camera_3d()
		near = signf(body.global_basis.x.dot(eye.global_position - global_position if eye else Vector3(0, 0.3, 1)))
	skel.scale = Vector3(near if near != 0.0 else 1.0, 1, 1)
	var folded: float = now.plane
	body.visible = folded < 0.6
	plane.visible = not body.visible
	if body.visible:
		body.scale = Vector3(1, 1.0 - folded * 1.4, 1.0 - folded * 0.5)
	else:
		plane.scale = Vector3.ONE * clampf((folded - 0.4) / 0.6, 0.1, 1.0)
		plane.rotation = Vector3(-atan2(aim.y, absf(aim.x)), 0, sin(t * 9.0) * 0.25 + 0.35 * side())
	for p in paints:
		p.set_shader_parameter("flash", color)
		p.set_shader_parameter("crumple", now.crumple)

# 1 when he looks to the right of the screen, -1 to the left.
func side() -> float:
	return 1.0 if not is_inside_tree() or global_basis.z.x >= 0.0 else -1.0

func lying() -> float:
	return side()
