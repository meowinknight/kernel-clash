class_name Rig
extends Node3D
# Poses a character's skeleton from code. A pose is a set of directions in body space
# (+Z forward, +Y up, +X the character's left), blended every frame.

const BASE := {
	"lean": Vector3(0.08, 0, 0), "head": Vector3.ZERO, "drop": 0.0, "tilt": 0.0, "size": 1.0,
	"ul": Vector3(0.45, -0.8, 0.45), "fl": Vector3(-0.1, 0.5, 1), "ur": Vector3(-0.45, -0.9, 0.2), "fr": Vector3(0.1, 0.6, 1),
	"sl": 1.0, "sr": 1.0, "kick": 1.0,
	"tl": Vector3(0.12, -1, 0.45), "cl": Vector3(0.08, -1, -0.15), "tr": Vector3(-0.12, -1, 0.05), "cr": Vector3(-0.08, -1, -0.5),
}
const SPREAD := {"ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.5, 0.2), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.5, 0.2)}
const POSES := {
	"idle": {},
	"menu": {"lean": Vector3.ZERO, "ul": Vector3(0.5, -1, 0), "fl": Vector3(0.2, -0.7, 0.6), "ur": Vector3(-0.5, -1, 0), "fr": Vector3(-0.2, -0.7, 0.6),
		"tl": Vector3(0.1, -1, 0.05), "cl": Vector3(0.05, -1, -0.05), "tr": Vector3(-0.1, -1, 0.05), "cr": Vector3(-0.05, -1, -0.05)},
	"air": {"ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.5, 0.2), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.5, 0.2),
		"tl": Vector3(0.1, -0.5, 1), "cl": Vector3(0.1, -1, -0.3), "tr": Vector3(-0.1, -1, 0.1), "cr": Vector3(-0.1, -0.6, -1)},
	"dash": {"lean": Vector3(0.5, 0, 0), "ul": Vector3(0.5, -0.4, -1), "fl": Vector3(0.2, -0.3, -1), "ur": Vector3(-0.5, -0.4, -1), "fr": Vector3(-0.2, -0.3, -1),
		"tl": Vector3(0.1, -0.6, 1), "tr": Vector3(-0.1, -0.7, -0.8), "cr": Vector3(-0.1, -0.2, -1)},
	"block": {"lean": Vector3(-0.12, 0, 0), "head": Vector3(0.25, 0, 0), "drop": 0.08,
		"ul": Vector3(0.3, 0.1, 1), "fl": Vector3(-0.5, 1, 0.4), "ur": Vector3(-0.3, 0.1, 1), "fr": Vector3(0.5, 1, 0.4)},
	"hit": {"lean": Vector3(-0.45, 0, 0), "head": Vector3(-0.4, 0, 0),
		"ul": Vector3(0.8, 0.1, 0.8), "fl": Vector3(0.6, 0.3, 1), "ur": Vector3(-0.8, 0.1, 0.8), "fr": Vector3(-0.6, 0.3, 1)},
	"dizzy": {"lean": Vector3(0.35, 0, 0), "head": Vector3(0.4, 0, 0.2), "ul": Vector3(0.3, -1, 0.3), "fl": Vector3(0, -1, 0.3), "ur": Vector3(-0.3, -1, 0.3), "fr": Vector3(0, -1, 0.3)},
	"ko": {"tilt": -1.45, "ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.3, 0), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.3, 0)},
	"win": {"lean": Vector3(-0.1, 0, 0), "head": Vector3(-0.2, 0, 0),
		"ul": Vector3(0.7, 1, 0.1), "fl": Vector3(0.2, 1, 0), "ur": Vector3(-0.7, 1, 0.1), "fr": Vector3(-0.2, 1, 0)},
	"punch_wind": {"lean": Vector3(0, -0.5, 0), "ur": Vector3(-0.6, -0.3, -0.8), "fr": Vector3(-0.1, 0, 1)},
	"punch": {"lean": Vector3(0.2, 0.55, 0), "ur": Vector3(-0.25, 0.1, 1), "fr": Vector3(-0.2, 0.1, 1), "sr": 1.5},
	"kick_wind": {"lean": Vector3(-0.1, -0.3, 0), "tr": Vector3(-0.1, -0.7, -0.8), "cr": Vector3(0, -0.4, -1)},
	"kick": {"lean": Vector3(-0.5, 0.3, 0), "tr": Vector3(-0.1, 0.3, 1), "cr": Vector3(-0.1, 0.35, 1), "kick": 1.4,
		"ul": Vector3(1, 0.2, -0.2), "fl": Vector3(1, 0.4, 0), "ur": Vector3(-1, 0.2, -0.2), "fr": Vector3(-1, 0.4, 0)},
	"headbutt_wind": {"lean": Vector3(-0.4, 0, 0), "head": Vector3(-0.3, 0, 0)},
	"headbutt": {"lean": Vector3(0.75, 0, 0), "head": Vector3(0.5, 0, 0),
		"ul": Vector3(0.6, -0.3, -1), "fl": Vector3(0.4, -0.2, -1), "ur": Vector3(-0.6, -0.3, -1), "fr": Vector3(-0.4, -0.2, -1)},
	"smash_wind": {"lean": Vector3(-0.35, 0, 0), "ul": Vector3(0.4, 1, -0.3), "fl": Vector3(0, 1, -0.5), "ur": Vector3(-0.4, 1, -0.3), "fr": Vector3(0, 1, -0.5), "sl": 1.2, "sr": 1.2},
	"smash": {"lean": Vector3(0.6, 0, 0), "ul": Vector3(0.2, -0.3, 1), "fl": Vector3(0, -0.4, 1), "ur": Vector3(-0.2, -0.3, 1), "fr": Vector3(0, -0.4, 1), "sl": 1.45, "sr": 1.45},
	"cast_wind": {"lean": Vector3(-0.15, 0, 0), "ul": Vector3(0.6, -0.5, -0.5), "fl": Vector3(-0.2, -0.1, 1), "ur": Vector3(-0.6, -0.5, -0.5), "fr": Vector3(0.2, -0.1, 1)},
	"cast": {"lean": Vector3(0.25, 0, 0), "ul": Vector3(0.2, 0.1, 1), "fl": Vector3(-0.1, 0.1, 1), "ur": Vector3(-0.2, 0.1, 1), "fr": Vector3(0.1, 0.1, 1), "sl": 1.2, "sr": 1.2},
	"throw_wind": {"lean": Vector3(-0.2, -0.6, 0), "ur": Vector3(-0.5, 0.7, -0.6), "fr": Vector3(-0.1, 1, -0.4)},
	"throw": {"lean": Vector3(0.35, 0.5, 0), "ur": Vector3(-0.1, -0.1, 1), "fr": Vector3(0, -0.4, 1), "sr": 1.3},
	"breath_wind": {"lean": Vector3(-0.35, 0, 0), "head": Vector3(-0.4, 0, 0)},
	"breath": {"lean": Vector3(0.35, 0, 0), "head": Vector3(-0.15, 0, 0), "ul": Vector3(0.7, -0.4, -0.8), "fl": Vector3(0.6, -0.5, -0.5), "ur": Vector3(-0.7, -0.4, -0.8), "fr": Vector3(-0.6, -0.5, -0.5)},
	"uppercut_wind": {"lean": Vector3(0.3, -0.5, 0), "drop": 0.15, "ur": Vector3(-0.4, -0.9, -0.3), "fr": Vector3(-0.1, -0.5, 1)},
	"uppercut": {"lean": Vector3(-0.25, 0.4, 0), "head": Vector3(-0.3, 0, 0), "ur": Vector3(-0.1, 1, 0.35), "fr": Vector3(0, 1, 0.2), "sr": 1.5},
	"sweep_wind": {"lean": Vector3(0.1, -0.4, 0), "drop": 0.2, "tr": Vector3(-0.3, -0.7, -0.6), "cr": Vector3(-0.2, -0.4, -0.8)},
	"sweep": {"lean": Vector3(-0.55, 0.4, 0), "drop": 0.3, "tr": Vector3(-0.1, -0.45, 1), "cr": Vector3(-0.1, -0.3, 1), "kick": 1.35,
		"ul": Vector3(0.8, -0.5, -0.6), "fl": Vector3(0.5, -0.8, -0.4)},
	"dive_wind": {"lean": Vector3(-0.3, 0, 0), "ul": Vector3(0.5, 1, 0), "fl": Vector3(0.2, 1, 0), "ur": Vector3(-0.5, 1, 0), "fr": Vector3(-0.2, 1, 0),
		"tl": Vector3(0.1, -0.2, 1), "tr": Vector3(-0.1, -0.2, 1)},
	"dive": {"lean": Vector3(0.55, 0, 0), "ul": Vector3(0.2, -0.9, 0.6), "fl": Vector3(0, -1, 0.4), "ur": Vector3(-0.2, -0.9, 0.6), "fr": Vector3(0, -1, 0.4), "sl": 1.4, "sr": 1.4,
		"tl": Vector3(0.1, -0.8, -0.6), "tr": Vector3(-0.1, -0.8, -0.6)},
	"flap_wind": {"lean": Vector3(0.2, 0, 0), "ul": Vector3(0.7, 1, -0.1), "fl": Vector3(0.6, 1, 0), "ur": Vector3(-0.7, 1, -0.1), "fr": Vector3(-0.6, 1, 0), "sl": 1.5, "sr": 1.5},
	"flap": {"lean": Vector3(0.45, 0, 0), "ul": Vector3(0.8, -0.8, 0), "fl": Vector3(0.6, -1, 0), "ur": Vector3(-0.8, -0.8, 0), "fr": Vector3(-0.6, -1, 0), "sl": 1.5, "sr": 1.5,
		"tl": Vector3(0.1, -0.8, -0.7), "tr": Vector3(-0.1, -0.8, -0.7)},
	"puff_wind": {"size": 0.8, "drop": 0.05},
	"puff": {"size": 1.6, "ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.3, 0), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.3, 0)},
	"slide_wind": {"lean": Vector3(-0.3, 0, 0), "drop": 0.15},
	"slide": {"tilt": 1.35, "head": Vector3(-0.9, 0, 0), "ul": Vector3(0.8, -0.4, -0.6), "fl": Vector3(0.5, -0.4, -1), "ur": Vector3(-0.8, -0.4, -0.6), "fr": Vector3(-0.5, -0.4, -1)},
	"meditate": {"lean": Vector3.ZERO, "head": Vector3(0.2, 0, 0), "ul": Vector3(0.6, -0.8, 0.3), "fl": Vector3(-0.75, 0.35, 0.7), "ur": Vector3(-0.6, -0.8, 0.3), "fr": Vector3(0.75, 0.35, 0.7)},
	# hammering on a keyboard, one hand up and the other down
	"type_l": {"lean": Vector3(0.22, 0, 0.05), "head": Vector3(0.3, 0, 0), "ul": Vector3(0.35, 0.1, 0.7), "fl": Vector3(-0.2, 0.9, 1), "ur": Vector3(-0.35, -0.9, 0.7), "fr": Vector3(0.15, -0.15, 1)},
	"type_r": {"lean": Vector3(0.22, 0, -0.05), "head": Vector3(0.3, 0, 0), "ul": Vector3(0.35, -0.9, 0.7), "fl": Vector3(-0.15, -0.15, 1), "ur": Vector3(-0.35, 0.1, 0.7), "fr": Vector3(0.2, 0.9, 1)},
	"summon": {"lean": Vector3(-0.25, 0, 0), "head": Vector3(-0.4, 0, 0), "ul": Vector3(0.4, 1, 0.2), "fl": Vector3(0.1, 1, 0.1), "ur": Vector3(-0.4, 1, 0.2), "fr": Vector3(-0.1, 1, 0.1), "sl": 1.25, "sr": 1.25},
}

static var fit_cache := {}
var skel: Skeleton3D
var info: Dictionary
var hover := 0.0
var posture := 0.0
var now := BASE.duplicate()
var flash := 0.0
var overlay := StandardMaterial3D.new()
var model: Node3D
var outline: ShaderMaterial   # made when first needed
var selected := false
var cardboard := false             # flat, in Larry's paper world
var pivot := Node3D.new()
var foot := 0.0
var paper: Paper              # instead of a model, for a fighter who is a drawing
var ids := {}

func setup(id: String) -> void:
	var data: Dictionary = Roster.DATA[id]
	info = Roster.rig(id)
	hover = data.hover
	posture = data.get("posture", 0.0)
	add_child(pivot)
	if info.has("paper"):
		paper = Paper.new()
		model = paper
		pivot.add_child(paper)
		paper.build(info, data.height)
		skel = paper.skel
		pose("idle", 1.0, 0.0, 0.0)
		return
	model = load("res://characters/%s.glb" % id).instantiate()
	pivot.add_child(model)
	skel = model.find_child("Skeleton3D", true, false)
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.albedo_color = Color(1, 1, 1, 0)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = overlay
		m.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
	pose("menu", 1.0, 0.0, 0.0)
	if not fit_cache.has(id):
		fit_cache[id] = measure()
	var ext: Vector2 = fit_cache[id]
	model.scale = Vector3.ONE * data.height / (ext.y - ext.x)
	foot = ext.x * model.scale.y
	pose("idle", 1.0, 0.0, 0.0)

# The orange line Blender draws around a selected object.
func select(on: bool) -> void:
	if on == selected:
		return
	selected = on
	if paper:
		paper.pick(on)
	else:
		draw_outline()

# The white edge of a cardboard figure.
func cut_out(on: bool) -> void:
	if on == cardboard or paper:
		return
	cardboard = on
	draw_outline()

# One line around all of it, where it meets the background.
func draw_outline() -> void:
	if outline == null:
		outline = ShaderMaterial.new()
		outline.shader = preload("res://art/outline.gdshader")
	outline.set_shader_parameter("color", Color(1, 0.5, 0.05) if selected else Color(0.95, 0.95, 0.95))
	outline.set_shader_parameter("behind", 0.15 if cardboard else 1.0)
	overlay.next_pass = outline if selected or cardboard else null

# Colour the whole fighter right now, without waiting for the next pose.
func cover(color: Color) -> void:
	overlay.albedo_color = color
	if paper:
		for p in paper.paints:
			p.set_shader_parameter("flash", color)

# Between two poses, when not every frame gets one.
func fade() -> void:
	flash = move_toward(flash, 0.0, 0.08)
	cover(Color(overlay.albedo_color, flash))

func knows(id: String) -> bool:
	return (Paper.POSES if paper else POSES).has(id)

# How far to turn for a view from the front: a drawing has to be seen from the side.
func view(turn: float) -> float:
	return signf(turn) * 1.2 if paper else turn

# Lowest and highest skinned vertex, so every model can be sized and stood on the ground.
func measure() -> Vector2:
	var low := INF
	var high := -INF
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mats := []
		for i in m.skin.get_bind_count():
			var b: int = m.skin.get_bind_bone(i)
			if b < 0:
				b = skel.find_bone(m.skin.get_bind_name(i))
			mats.append(skel.get_bone_global_pose(b) * m.skin.get_bind_pose(i))
		for s in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			for i in range(0, v.size(), 2):
				var y := 0.0
				for k in 4:
					if bw[i * 4 + k] > 0.0:
						y += (mats[bi[i * 4 + k]] * v[i]).y * bw[i * 4 + k]
				low = minf(low, y)
				high = maxf(high, y)
	return Vector2(low, high)

func bone(bone_name: String) -> int:
	if not ids.has(bone_name):
		var i := skel.find_bone(bone_name)
		if i < 0:   # Godot renames duplicates and characters it does not allow
			i = skel.find_bone(bone_name.validate_node_name())
		assert(i >= 0, "missing bone " + bone_name)
		ids[bone_name] = i
	return ids[bone_name]

# Rotate a bone by `delta`, expressed in model axes, on top of its rest pose.
func turn(i: int, delta: Quaternion, size := 1.0) -> void:
	var p := skel.get_bone_parent(i)
	var pr := skel.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	skel.set_bone_pose_rotation(i, pr.inverse() * delta * pr * skel.get_bone_rest(i).basis.get_rotation_quaternion())
	skel.set_bone_pose_scale(i, Vector3.ONE * size)

# Aim each segment of a limb along one of the given directions.
func limb(chain: Array, dirs: Array, size: float) -> void:
	var turned := Quaternion.IDENTITY
	for n in chain.size():
		var i := bone(chain[n][0])
		var rest := (skel.get_bone_global_rest(bone(chain[n][1])).origin - skel.get_bone_global_rest(i).origin).normalized()
		var want: Vector3 = dirs[int(chain[n][2])].normalized()
		var d := Quaternion(rest, (turned.inverse() * want).normalized())
		turn(i, d, size if n == 0 else 1.0)
		turned = turned * d

func pose(id: String, speed: float, t: float, walk: float) -> void:
	if paper:
		flash = move_toward(flash, 0.0, 0.08)
		overlay.albedo_color.a = flash
		paper.pose(id, speed, t, walk, overlay.albedo_color)
		return
	var target: Dictionary = BASE.merged(POSES[id], true)
	for k in now:
		now[k] = lerp(now[k], target[k], speed)
	var breathe := sin(t * 3.0) * 0.03
	var stride := sin(t * 13.0) * walk
	turn(bone(info.body), Quaternion.from_euler(now.lean + Vector3(breathe + posture, 0, stride * 0.08)))
	turn(bone(info.head), Quaternion.from_euler(now.head - Vector3(breathe + posture * 0.6, 0, 0)))
	var up := Vector3(0, breathe, stride * 0.3)
	limb(info.arm_l, [now.ul + Vector3(0, breathe, -stride * 0.4), now.fl], now.sl)
	limb(info.arm_r, [now.ur + up, now.fr], now.sr)
	var sole := Vector3(0, -0.15, 1)
	if not info.leg_l.is_empty():
		limb(info.leg_l, [now.tl + Vector3(0, 0, stride * 0.8), now.cl + Vector3(0, 0, stride * 0.5 - absf(stride) * 0.3), sole], 1.0)
		var kicking: float = clampf((now.kick - 1.0) * 2.5, 0, 1)
		limb(info.leg_r, [now.tr - Vector3(0, 0, stride * 0.8), now.cr - Vector3(0, 0, stride * 0.5 + absf(stride) * 0.3), sole.lerp(Vector3(0, 1, 0.3), kicking)], now.kick)
	for i in info.sway.size():
		turn(bone(info.sway[i]), Quaternion(Vector3.UP, sin(t * 2.5 - i * 0.7) * 0.18))
	var lift: float = hover + (sin(t * 2.2) * 0.06 if hover > 0.0 else absf(stride) * 0.06) - now.drop
	model.position.y = -foot
	pivot.position.y = lift + absf(sin(now.tilt)) * 0.35
	pivot.rotation.x = now.tilt
	pivot.scale = Vector3.ONE * now.size
	flash = move_toward(flash, 0.0, 0.08)
	overlay.albedo_color.a = flash
