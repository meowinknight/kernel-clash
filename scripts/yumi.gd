class_name Yumi
extends Paper
# Yumi, the robot of UBports (Ubuntu Touch): flat like Larry, but not paper. The official drawing as plain shapes
# (tools/yumi.py), so it is sharp at any size: smooth, no outline, and the face is a display that shows what Yumi does.
# The rules of the special and the ultimates are at the end.

const LAYER := 0.004       # between two shapes, metres
const WHITE := Color(0.95, 0.95, 0.95)
const DARK := Color(0.1, 0.1, 0.1)
const ORANGE := Color(0.945, 0.353, 0.141)
const SHOULDER := Vector2(775, 850)   # on the drawing, the front one
const ARM_REST := 51.4     # degrees from straight down
const ARM_LONG := 465.0
const NECK := Vector2(584, 690)
const FACE := Vector2(584, 338)
# Degrees and metres. lean, head: forward. af, ab: the front and the back arm, from down to forward to up.
# sf, sb: how long they are. turn: around, like a card. phone: how much of the giant phone is there. squash: wider and lower.
const REST := {"lean": 0.0, "head": 0.0, "nod": 0.0, "rise": 0.0, "go": 0.0, "up": 0.0, "turn": 0.0, "roll": 0.0, "squash": 0.0,
	"af": 48.0, "ab": -48.0, "sf": 1.0, "sb": 1.0, "phone": 0.0}
const MOVES := {
	"idle": {}, "menu": {},
	"air": {"af": 105.0, "ab": -105.0, "rise": 0.05, "squash": -0.06},
	"dash": {"lean": 24.0, "head": -8.0, "af": -55.0, "ab": -75.0, "go": 0.1, "squash": -0.08},
	"block": {"af": 95.0, "ab": 62.0, "sf": 0.75, "sb": 1.25, "lean": -8.0, "rise": -0.07},
	"hit": {"lean": -26.0, "head": -16.0, "af": 100.0, "ab": 30.0, "rise": 0.07},
	"dizzy": {"lean": 8.0, "head": 16.0, "rise": -0.06, "af": 14.0, "ab": -14.0, "up": -0.08},
	"ko": {"lean": -30.0, "head": -20.0, "af": 20.0, "ab": -20.0, "up": -0.15},
	"win": {"af": 160.0, "ab": -160.0, "up": 0.12, "rise": 0.05, "squash": -0.05},
	"tap_wind": {"lean": -7.0, "af": 20.0, "sf": 0.7, "ab": -60.0},
	"tap": {"lean": 13.0, "af": 88.0, "sf": 1.45, "ab": -75.0, "go": 0.08},
	"swipe_wind": {"lean": -10.0, "af": 165.0, "sf": 1.1, "ab": -80.0},
	"swipe": {"lean": 17.0, "af": 42.0, "sf": 1.55, "ab": -100.0, "go": 0.1},
	"press_wind": {"lean": -12.0, "af": 62.0, "sf": 0.6, "ab": -35.0, "squash": 0.09, "rise": -0.05},
	"press": {"lean": 20.0, "af": 90.0, "sf": 1.7, "ab": -110.0, "go": 0.16, "squash": -0.08},
	# the giant phone, over the head and down
	"slab_wind": {"lean": -20.0, "head": -8.0, "af": 205.0, "ab": 160.0, "sf": 1.0, "phone": 1.0, "up": 0.12},
	"slab": {"lean": 26.0, "head": 8.0, "af": 68.0, "ab": 40.0, "sf": 1.1, "phone": 1.0, "go": 0.1, "squash": 0.08},
	"edge_wind": {"lean": -22.0, "af": -30.0, "ab": -60.0, "squash": 0.12, "go": -0.12},
	"edge": {"lean": 34.0, "head": -14.0, "af": 92.0, "sf": 1.5, "ab": 70.0, "sb": 1.4, "squash": -0.12},
	"kick_wind": {"af": -20.0, "ab": -70.0},
	"kick": {"lean": 10.0, "af": 75.0, "sf": 1.45, "ab": -100.0},
	"uppercut_wind": {"lean": 16.0, "af": 0.0, "sf": 0.8, "rise": -0.07, "squash": 0.12, "up": -0.08},
	"uppercut": {"lean": -8.0, "head": -14.0, "af": 158.0, "sf": 1.65, "ab": -20.0, "squash": -0.14, "up": 0.1},
	"sweep_wind": {"lean": -8.0, "af": -40.0, "up": -0.1},
	"sweep": {"lean": 22.0, "af": 52.0, "sf": 1.8, "ab": -60.0, "up": -0.15, "squash": 0.16},
	"dive_wind": {"lean": -14.0, "af": 170.0, "ab": 160.0, "squash": -0.08},
	"dive": {"lean": 38.0, "af": 40.0, "ab": 25.0, "sf": 1.5, "sb": 1.4, "squash": -0.1},
	"cast_wind": {"lean": -10.0, "af": 130.0, "ab": -120.0},
	"cast": {"lean": 10.0, "af": 90.0, "sf": 1.35, "ab": -70.0},
	"summon": {"af": 150.0, "ab": -150.0, "rise": 0.08, "up": 0.08},
	"converge_wind": {"squash": 0.28, "af": 20.0, "ab": -20.0, "rise": -0.1},
	"converge": {"squash": -0.2, "af": 130.0, "ab": -130.0, "rise": 0.1},
}
# What the display shows with a pose, if nobody wants anything else
const MOODS := {"idle": "smile", "menu": "smile", "air": "oh", "dash": "swipe", "block": "lock", "hit": "hurt", "dizzy": "dizzy", "ko": "dead", "win": "happy",
	"tap": "tap", "swipe": "swipe", "press_wind": "press", "press": "tap", "slab_wind": "angry", "slab": "angry", "edge": "swipe", "edge_wind": "swipe", "converge_wind": "boot", "converge": "happy",
	"cast": "usb", "summon": "happy"}

var parts := {}               # name: Node3D at its joint
var faces := {}
var rings := {}               # the pieces of a circle, by face
var edges := []               # Suzanne's outline
var hands := Node3D.new()     # the giant phone
var mood := ""                # set from outside, or ""
var amount := 0.0             # of the ring
var brick: Node3D
var doing := {}
var layer := 0
var blink := 0

func knows(id: String) -> bool:
	return MOVES.has(id)

func long() -> bool:
	return false

func build(info: Dictionary, height: float) -> void:
	data = info
	size = height / info.high
	add_child(body)
	body.add_child(skel)
	doing = REST.duplicate()
	for b in [["root", -1, Vector2(584, 1675)], ["body", 0, Vector2(584, 1200)], ["head", 1, FACE]]:
		var n := skel.add_bone(b[0])
		ids[b[0]] = n
		if b[1] >= 0:
			skel.set_bone_parent(n, b[1])
		var at := place(b[2].x, b[2].y)
		skel.set_bone_rest(n, Transform3D(Basis.IDENTITY, at - (skel.get_bone_global_rest(b[1]).origin if b[1] >= 0 else Vector3.ZERO)))
	skel.reset_bone_poses()
	var other := Vector2(2 * NECK.x - SHOULDER.x, SHOULDER.y)
	for p in [["arm_b", other], ["torso", Vector2(584, 1675)], ["arm_f", SHOULDER], ["head", NECK]]:
		var n := Node3D.new()
		body.add_child(n)
		n.position = place(p[1].x, p[1].y)
		parts[p[0]] = n
	shape("arm_b", "arm_back", other, -ARM_REST)
	shape("torso", "torso", Vector2(584, 1675))
	shape("torso", "torso_shade", Vector2(584, 1675))
	shape("torso", "badge", Vector2(584, 1675))
	shape("torso", "badge_rim", Vector2(584, 1675))
	var power := []   # in place of the logo
	stroke(power, arc(Vector2(445, 938), 32, 32, -0.72 * PI / 2, 1.5 * PI - 0.52), 9)
	stroke(power, [Vector2(445, 898), Vector2(445, 932)], 9)
	mesh(parts.torso, power, WHITE, Vector2(584, 1675))
	layer += 1
	shape("arm_f", "arm_front", SHOULDER, ARM_REST)
	arm_phone()
	for n in ["ear_back", "ear_front", "shell", "shell_shade", "screen", "screen_low", "screen_shade", "screen_rim"]:
		shape("head", n, NECK)
	make_faces()

# ---- shapes: triangles in pixels of the drawing ----

static func arc(c: Vector2, rx: float, ry: float, from := 0.0, to := TAU) -> Array:
	var out := []
	for i in 29:
		var a := lerpf(from, to, i / 28.0)
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out

static func fill(on: Array, points: Array) -> void:
	var p := PackedVector2Array(points)
	if p[0].distance_to(p[-1]) < 0.5:
		p.remove_at(p.size() - 1)
	for i in Geometry2D.triangulate_polygon(p):
		on.append(p[i])

static func stroke(on: Array, points: Array, wide: float) -> void:
	for i in points.size():
		if i > 0 and points[i].distance_to(points[i - 1]) > 0.1:
			var a: Vector2 = points[i - 1]
			var b: Vector2 = points[i]
			var s := (b - a).normalized().orthogonal() * wide / 2
			on.append_array([a - s, a + s, b + s, a - s, b + s, b - s])
		if i == 0 or i == points.size() - 1 or points.size() < 9:
			var c: Vector2 = points[i]
			for n in 12:
				on.append_array([c, c + Vector2.from_angle(TAU * n / 12) * wide / 2, c + Vector2.from_angle(TAU * (n + 1) / 12) * wide / 2])

static func rounded(r: Rect2, radius: float) -> Array:
	var out := []
	for q in [[r.end, 0.0], [Vector2(r.position.x, r.end.y), 0.5], [r.position, 1.0], [Vector2(r.end.x, r.position.y), 1.5]]:
		var c: Vector2 = q[0] + (r.get_center() - q[0]).sign() * radius
		for i in 7:
			out.append(c + Vector2.from_angle(PI * (q[1] + i / 12.0)) * radius)
	return out

func mesh(on: Node3D, spots: Array, color: Color, joint: Vector2, turned := 0.0, at := -1) -> MeshInstance3D:
	var v := PackedVector3Array()
	for p in spots:
		var q: Vector2 = (p - joint).rotated(deg_to_rad(turned))
		v.append(Vector3(0, -q.y * size, q.x * size))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var n := MeshInstance3D.new()
	n.mesh = m
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://art/app.gdshader")
	paint.set_shader_parameter("color", color)
	paints.append(paint)
	n.material_override = paint
	n.position.x = (layer if at < 0 else at) * LAYER
	on.add_child(n)
	return n

# One of the shapes of the drawing. turned: so that an arm hangs straight down.
func shape(on: String, id: String, joint: Vector2, turned := 0.0) -> void:
	var from: Array = data.shapes[id]
	var points := []
	for i in range(0, from[1].size(), 2):
		points.append(Vector2(from[1][i], from[1][i + 1]))
	var t := []
	fill(t, points)
	layer += 1
	mesh(parts[on], t, Color(from[0]), joint, turned)
	if id in ["arm_back", "torso", "arm_front", "ear_back", "ear_front", "shell"]:
		var fat := []
		for p in Geometry2D.offset_polygon(PackedVector2Array(points), 20.0, Geometry2D.JOIN_ROUND):
			fill(fat, Array(p))
		var e := mesh(parts[on], fat, Color(1, 0.5, 0.05), joint, turned, -2)
		e.visible = false
		edges.append(e)

# A phone as big as Yumi, in the front hand.
func arm_phone() -> void:
	parts.arm_f.add_child(hands)
	hands.position = Vector3(0, -ARM_LONG * size * 0.8, 0)
	var long := 1120.0
	layer += 1
	var t := []
	fill(t, rounded(Rect2(-290, -60, 580, long), 70))
	mesh(hands, t, DARK, Vector2.ZERO)
	layer += 1
	t = []
	fill(t, rounded(Rect2(-255, 10, 510, long - 140), 30))
	mesh(hands, t, Color(0.36, 0.12, 0.33), Vector2.ZERO)
	layer += 1
	var colors := [ORANGE, Color(0.3, 0.75, 0.45), Color(0.25, 0.6, 0.95), Color(0.95, 0.75, 0.2), Color(0.9, 0.3, 0.45), Color(0.6, 0.5, 0.95)]
	for i in 12:
		t = []
		fill(t, rounded(Rect2(-205 + (i % 3) * 145, 90 + (i / 3) * 200, 118, 118), 34))
		mesh(hands, t, colors[(i * 5 + i / 3) % 6], Vector2.ZERO)
	hands.visible = false

# ---- the display ----

func face(id: String, spots: Array, color := WHITE) -> void:
	if not faces.has(id):
		faces[id] = Node3D.new()
		parts.head.add_child(faces[id])
		faces[id].position = place(FACE.x, FACE.y) - place(NECK.x, NECK.y)
	mesh(faces[id], spots, color, Vector2.ZERO)

func ring(id: String, wide: float) -> void:
	rings[id] = []
	for i in 24:
		var t := []
		stroke(t, arc(Vector2.ZERO, 128, 128, -PI / 2 + TAU * i / 24 + 0.03, -PI / 2 + TAU * (i + 1) / 24 - 0.03), wide)
		face(id, t)
		rings[id].append(faces[id].get_child(-1))

func make_faces() -> void:
	layer += 1
	var l := Vector2(-194, 0)
	var r := Vector2(196, 0)
	for id in ["smile", "oh", "angry", "happy", "hurt", "dizzy", "dead", "lock", "tap", "swipe", "usb"]:
		var t := []
		match id:
			"smile", "oh", "angry":
				for e in [l, r]:
					if id == "angry":   # half closed, towards the middle
						var s := signf(e.x)
						fill(t, arc(e, 62, 62, 0.0 if s < 0 else 0.45, PI - 0.45 if s < 0 else PI))
						fill(t, [e + Vector2(62, 0), e + Vector2(s * 58, -40), e + Vector2(-62, 0)])
					else:
						fill(t, arc(e, 62, 62))
				if id == "smile":
					fill(t, arc(Vector2(0, 73), 77, 68, 0.0, PI))
				elif id == "oh":
					fill(t, arc(Vector2(0, 100), 36, 44))
				else:
					stroke(t, [Vector2(-60, 110), Vector2(60, 110)], 24)
			"happy":
				for e in [l, r]:
					stroke(t, arc(e + Vector2(0, 30), 62, 62, PI, TAU), 26)
				fill(t, arc(Vector2(0, 66), 90, 88, 0.0, PI))
			"hurt":
				for s in [-1, 1]:
					stroke(t, [Vector2(s * 245, -55), Vector2(s * 145, 0), Vector2(s * 245, 55)], 28)
				stroke(t, [Vector2(-70, 118), Vector2(-24, 90), Vector2(24, 118), Vector2(70, 90)], 24)
			"dizzy":
				for e in [l, r]:
					var p := []
					for i in 40:
						p.append(e + Vector2.from_angle(i * 0.36) * (6.0 + i * 1.7))
					stroke(t, p, 16)
				stroke(t, [Vector2(-60, 110), Vector2(-20, 95), Vector2(20, 122), Vector2(60, 105)], 22)
			"dead":
				for e in [l, r]:
					for s in [-1, 1]:
						stroke(t, [e + Vector2(-46, -46 * s), e + Vector2(46, 46 * s)], 26)
				stroke(t, [Vector2(-60, 112), Vector2(60, 112)], 22)
			"lock":
				fill(t, rounded(Rect2(-85, -20, 170, 135), 24))
				stroke(t, arc(Vector2(0, -24), 54, 66, PI, TAU), 26)
			"tap":
				fill(t, arc(Vector2.ZERO, 46, 46))
				for q in [84, 128]:
					stroke(t, arc(Vector2.ZERO, q, q), 14)
			"swipe":
				for n in 3:
					stroke(t, [Vector2(-150 + n * 115, -85), Vector2(-65 + n * 115, 0), Vector2(-150 + n * 115, 85)], 32)
			"usb":
				stroke(t, [Vector2(-210, 0), Vector2(180, 0)], 22)
				fill(t, arc(Vector2(-210, 0), 44, 44))
				fill(t, [Vector2(170, -44), Vector2(250, 0), Vector2(170, 44)])
				stroke(t, [Vector2(-120, 0), Vector2(-50, -82), Vector2(30, -82)], 20)
				fill(t, arc(Vector2(40, -82), 30, 30))
				stroke(t, [Vector2(-50, 0), Vector2(20, 82), Vector2(90, 82)], 20)
				fill(t, rounded(Rect2(80, 54, 56, 56), 6))
		face(id, t)
	for id in ["press", "load", "boot"]:
		ring(id, 26 if id != "boot" else 32)
	var t := []
	fill(t, arc(Vector2.ZERO, 58, 58))
	face("press", t)
	t = []   # the arrow of a download
	stroke(t, [Vector2(0, -62), Vector2(0, 50)], 24)
	stroke(t, [Vector2(-46, 10), Vector2(0, 56), Vector2(46, 10)], 24)
	face("load", t)
	for id in faces:
		faces[id].visible = id == "smile"

func show_face(id: String, t: float) -> void:
	for k in faces:
		faces[k].visible = k == id
	var f: Node3D = faces[id]
	blink = 1 if id == "smile" and fposmod(t * 60.0, 210.0) > 204.0 else 0
	f.scale = Vector3(1, 0.12 if blink else 1.0, 1)
	if rings.has(id):
		for i in 24:
			rings[id][i].visible = posmod(i - int(t * 26.0), 24) < 9 if id == "boot" else i < amount * 24.0
	elif id == "tap" or id == "swipe":
		f.scale *= Vector3(1, 1, 1) * (1.0 + sin(t * 24.0) * 0.08)

# ---- moving ----

func pick(on: bool) -> void:
	for e in edges:
		e.visible = on

func pose(id: String, speed: float, t: float, walk: float, color: Color) -> void:
	var want: Dictionary = REST.merged(MOVES.get(id, {}), true)
	for k in doing:
		doing[k] = lerpf(doing[k], want[k], speed)
	var way := signf(aim.x) * side() * walk
	var bob := sin(t * 2.4)
	# The arms trail behind when Yumi glides, and the head a bit
	var lag := way * 22.0
	parts.torso.scale = Vector3(1, 1.0 - doing.squash, 1.0 + doing.squash * 0.8)
	parts.head.scale = Vector3(1, 1.0 - doing.squash * 0.5, 1.0 + doing.squash * 0.4)
	var neck: float = (data.foot - NECK.y) * size
	parts.head.position = Vector3(0, neck * (1.0 - doing.squash) + doing.rise + sin(t * 2.4 - 0.7) * 0.014, doing.nod)
	parts.head.rotation.x = deg_to_rad(doing.head - way * 5.0 + sin(t * 1.7) * 1.2 + (sin(t * 5.0) * 9.0 if id == "dizzy" else 0.0))
	for a in [["arm_f", doing.af, doing.sf, 1.0], ["arm_b", doing.ab, doing.sb, -1.0]]:
		var n: Node3D = parts[a[0]]
		n.position.y = (data.foot - SHOULDER.y) * size * (1.0 - doing.squash)
		n.rotation.x = -deg_to_rad(a[1] + bob * 4.0 * a[3] - lag)
		n.scale = Vector3(1, a[2], lerpf(1.0, 1.0 / a[2], 0.35))
	hands.visible = doing.phone > 0.15
	hands.scale = Vector3(1, 1.0 / doing.sf, 1.0) * maxf(doing.phone * 1.25, 0.01)
	# The face looks where Yumi looks: a bit to the front
	var ahead := 34.0 * size
	var show := mood if mood != "" else MOODS.get(id, "smile") as String
	show_face(show, t)
	faces[show].position.z = ahead * (1.3 if show in ["smile", "oh", "angry", "happy", "hurt", "dizzy", "dead"] else 0.4)
	skel.set_bone_pose_position(ids.head, skel.get_bone_rest(ids.head).origin + Vector3(0, doing.rise, doing.nod))
	skel.set_bone_pose_rotation(ids.body, Quaternion(Vector3.RIGHT, deg_to_rad(doing.lean)))
	var lean := Basis(Vector3.RIGHT, deg_to_rad(doing.lean + way * 11.0))
	body.basis = Basis(Vector3.UP, deg_to_rad(doing.turn) * -side()) * Basis(Vector3.BACK, deg_to_rad(doing.roll) * side()) * lean
	var middle := Vector3(0, 0.55, 0)   # leans around the middle, there are no feet
	body.position = Vector3(0, HOVER + doing.up + bob * 0.035, doing.go) + middle - body.basis * middle
	# Whatever is drawn in front has to be nearer to the camera, from both sides
	var near := 1.0
	if is_inside_tree():
		var eye := get_viewport().get_camera_3d()
		near = signf(body.global_basis.x.dot(eye.global_position - global_position if eye else Vector3(0, 0.3, 1)))
	body.scale = Vector3(near if near != 0.0 else 1.0, 1, 1)
	for p in paints:
		p.set_shader_parameter("flash", color)

# Knocked out: nothing but a brick. rise: metres above the floor.
func bricked(on: bool, rise := 0.0, tilt := 0.0) -> void:
	if on and brick == null:
		brick = Node3D.new()
		add_child(brick)
		var was := layer
		layer = 1
		for q in [[Rect2(-440, -480, 880, 480), Color(0.71, 0.27, 0.16)], [Rect2(0, -480, 440, 480), Color(0.6, 0.2, 0.11)], [Rect2(-440, -480, 880, 62), Color(0.82, 0.37, 0.24)]]:
			var t := []
			fill(t, [q[0].position, Vector2(q[0].end.x, q[0].position.y), q[0].end, Vector2(q[0].position.x, q[0].end.y)])
			mesh(brick, t, q[1], Vector2.ZERO)
			layer += 1
		var t := []
		fill(t, rounded(Rect2(-300, -365, 600, 260), 90))   # what is left of the display
		mesh(brick, t, DARK, Vector2.ZERO)
		layer += 1
		t = []
		for x in [-150, 150]:
			for s in [-1, 1]:
				stroke(t, [Vector2(x - 42, -235 - 42 * s), Vector2(x + 42, -235 + 42 * s)], 24)
		stroke(t, [Vector2(-48, -165), Vector2(48, -165)], 18)
		mesh(brick, t, Color(0.55, 0.55, 0.55), Vector2.ZERO)
		layer = was
	body.visible = not on
	if brick:
		brick.visible = on
		var mid := Vector3(0, 300.0 * size, 0)
		brick.basis = Basis(Vector3.RIGHT, tilt).scaled_local(Vector3(body.scale.x, 1.25, 1.25))
		brick.position = Vector3(0, rise, 0) + mid - Basis(Vector3.RIGHT, tilt) * mid

# ---- the rules ----

const HOVER := 0.16
const DESK := 1.35               # how much bigger on a monitor
const DESK_HITS := 1.3
const DESK_TAKES := 0.85
const DESK_PUSH := 0.7
const DESK_WALK := 0.76
const DESK_LATE := 3             # frames
const PLUG := {"damage": 6, "stun": 26, "push": Vector2(8, 5)}
const OTA_FROM := 90             # how much of it is there at once, in frames
const OTA_NEED := 450
const OTA_BACK := 50             # a hit costs that much, a strong one twice that
const OTA_AHEAD := 30            # and an own hit gives this
const OTA_HEAL := 15
const NEW_TIME := 480
const NEW_HITS := 1.25
const NEW_WALK := 1.2
const REBOOT := {"damage": 12, "stun": 34, "push": Vector2(8, 9), "no_meter": true}
const LOOP := 150                # three times booting
const LOOP_EVERY := 50
const LOOP_DOWN := 34
const BRICK_GONE := 74

# Convergence: the same system as a phone or as a desktop.
static func converge(d: Duel, f: Fighter) -> void:
	f.desk = not f.desk
	var at := Vector3(f.pos.x, f.pos.y + 0.95, 0.4)
	Fx.pop(d, at + Vector3(0, 1.25 if f.desk else 1.0, 0.2), "desktop mode" if f.desk else "phone mode", f.info.color)
	if not f.desk:   # out of whatever was about to hit
		f.invuln = maxi(f.invuln, 16)
		ripple(d, at, 0.9, f.info.color, false)
		d.sound.emit("back")
		return
	ripple(d, at, 2.0, f.info.color)
	d.sound.emit("bell")
	d.shake = maxf(d.shake, 0.15)
	var foe := d.foe_of(f)
	if foe.hurtbox().intersects(Rect2(f.pos - Vector2(1.7, 0.2), Vector2(3.4, 2.6))):
		d.strike(foe, PLUG, 1 if foe.pos.x >= f.pos.x else -1)

# Every hit costs a part of the download.
static func disturbed(d: Duel, f: Fighter, m: Dictionary) -> void:
	if f.ota == 0 or f.hp == 0:
		return
	f.ota = maxi(f.ota - OTA_BACK * (2 if m.damage >= 9 else 1), 0)
	if f.ota == 0:
		Fx.pop(d, Vector3(f.pos.x, f.pos.y + 2.3, 0.6), "Update failed", Color(1, 0.35, 0.3))
		d.sound.emit("error")

static func updated(d: Duel, f: Fighter) -> void:
	f.ota = 0
	f.renewed = NEW_TIME
	f.hp = mini(f.hp + OTA_HEAL, Fighter.MAX_HP)
	f.guard = Fighter.MAX_GUARD
	f.invuln = maxi(f.invuln, 20)
	if f.state in ["hit", "dizzy", "blockstun"]:
		f.enter("free")
	var at := Vector3(f.pos.x, f.pos.y + 0.95, 0.4)
	ripple(d, at, 2.6, f.info.color)
	ripple(d, at, 1.7, Color.WHITE)
	Fx.pop(d, at + Vector3(0, 1.5, 0.2), "System updated", f.info.color)
	d.sound.emit("bell")
	d.shake = maxf(d.shake, 0.3)
	var foe := d.foe_of(f)
	if foe.hurtbox().intersects(Rect2(f.pos - Vector2(2.3, 0.6), Vector2(4.6, 3.6))):
		d.strike(foe, REBOOT, 1 if foe.pos.x >= f.pos.x else -1)

# Edge swipe: whoever is hit goes along, and is thrown at the end.
static func drag(f: Fighter, foe: Fighter) -> void:
	if f.state != "attack" or not f.move.has("drags") or not f.connected or foe.state != "hit" or foe.root > 0:
		return
	if f.is_active():
		var to := f.pos.x + f.facing * 0.85 * f.bulk()
		foe.vel = Vector2(clampf((to - foe.pos.x) / Fighter.DT, -20.0, 20.0), 0.0)
		foe.stun = foe.frame + 14
	elif f.frame == f.move.startup + f.move.active + 1:
		foe.vel = Vector2(f.facing * 8.0, 6.5) * (foe.info.get("weight", 1.0) as float) * (DESK_PUSH if foe.desk else 1.0)
		foe.grounded = false
		foe.stun = foe.frame + 26

# ---- effects ----

# Circles as under a finger.
static func ripple(parent: Node, at: Vector3, wide: float, color: Color, out := true) -> void:
	if not Fx.enabled:
		return
	for n in 2:
		var r := MeshInstance3D.new()
		var m := TorusMesh.new()
		m.inner_radius = 0.86
		m.outer_radius = 1.0
		m.rings = 40
		m.ring_segments = 4
		r.mesh = m
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = Color(color, 0.95) if n == 0 else Color(1, 1, 1, 0.8)
		r.material_override = paint
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(r)
		r.position = at
		r.rotation.x = PI / 2
		var small := Vector3.ONE * wide * 0.15
		var large := Vector3(wide, 0.05, wide) * (1.0 if n == 0 else 0.62)
		r.scale = small if out else large
		var t := r.create_tween().set_parallel()
		t.tween_property(r, "scale", large if out else small, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(paint, "albedo_color:a", 0.0, 0.16).set_delay(0.16)
		t.chain().tween_callback(r.queue_free)

# A swing: one smooth curve, thin where it starts. bow: as for Fx.swipe, from and to in degrees, wide, high, middle, thick.
static func bow(parent: Node, at: Vector2, facing: int, how: Array, color: Color) -> void:
	if not Fx.enabled:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 33:
		var k := i / 32.0
		var a := deg_to_rad(lerpf(how[0], how[1], k))
		var thick: float = how[5] * pow(k, 0.8) * minf((1.0 - k) * 9.0, 1.0)
		for side in [0.0, -1.0]:
			st.add_vertex(Vector3(facing * cos(a) * (how[2] + side * thick), how[4] + sin(a) * (how[3] + side * thick), 0))
	var n := MeshInstance3D.new()
	n.mesh = st.commit()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = color
	n.material_override = paint
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	n.position = Vector3(at.x, at.y, 0.47)
	var t := n.create_tween()
	t.tween_interval(0.12)
	t.tween_property(paint, "albedo_color:a", 0.0, 0.18)
	t.tween_callback(n.queue_free)

# A card that stays behind for a moment, like an app that is swiped away.
static func card(parent: Node, at: Vector3, tall: float, color: Color) -> void:
	if not Fx.enabled:
		return
	var n := Fx.part(Fx.box(Vector3(0.5, 1.0, 0.02)), StandardMaterial3D.new(), at)
	var paint: StandardMaterial3D = n.material_override
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(color, 0.55)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.scale = Vector3.ONE * tall
	parent.add_child(n)
	var t := n.create_tween().set_parallel()
	t.tween_property(n, "scale", Vector3(tall * 0.3, tall * 0.8, 1), 0.28)
	t.tween_property(paint, "albedo_color:a", 0.0, 0.28)
	t.chain().tween_callback(n.queue_free)

# The plug of the USB cable, and the cable behind it. Pointing to the right.
static func cable() -> Node3D:
	var root := Node3D.new()
	root.add_child(Fx.part(Fx.box(Vector3(1, 0.07, 0.07)), Fx.flat(Color(0.12, 0.12, 0.13))))
	var plug := Node3D.new()
	root.add_child(plug)
	plug.add_child(Fx.part(Fx.box(Vector3(0.34, 0.24, 0.18)), Fx.flat(Color(0.12, 0.12, 0.13))))
	plug.add_child(Fx.part(Fx.box(Vector3(0.24, 0.16, 0.12)), Fx.flat(Color(0.8, 0.82, 0.85), 0.4), Vector3(0.27, 0, 0)))
	plug.add_child(Fx.part(Fx.box(Vector3(0.05, 0.1, 0.02)), Fx.glow(ORANGE, 1.0), Vector3(0, 0, 0.1)))
	return root

static func pose_cable(root: Node3D, long: float, facing: int) -> void:
	root.scale.x = facing
	var line: Node3D = root.get_child(0)
	line.scale.x = maxf(long, 0.01)
	line.position.x = long / 2
	root.get_child(1).position.x = long

# ---- over the fight ----

# How far the update is, above Yumi.
static func progress(on: Control, top: Vector2, ota: int) -> void:
	var k := clampf(ota / float(OTA_NEED), 0.0, 1.0)
	const SIZE := Vector2(196, 50)
	var at := (top - Vector2(SIZE.x / 2, SIZE.y + 4)).clamp(Vector2(8, 118), on.size - SIZE - Vector2(8, 8)).round()
	DrKonqi.box(on, Rect2(at + Vector2(2, 3), SIZE), Color(0, 0, 0, 0.3), Color.TRANSPARENT, 9)
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.98, 0.98, 0.98), Color(0.8, 0.8, 0.8), 9)
	KDialog.say(on, at + Vector2(12, 21), "Installing" if k > 0.75 else "Downloading", 1.0, Color(0.2, 0.2, 0.2), 14)
	var text := "%d %%" % int(k * 100)
	KDialog.say(on, at + Vector2(SIZE.x - 12 - ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, 21), text, 1.0, Color(0.2, 0.2, 0.2), 14)
	DrKonqi.box(on, Rect2(at + Vector2(12, 31), Vector2(SIZE.x - 24, 8)), Color(0.85, 0.85, 0.85), Color.TRANSPARENT, 4)
	DrKonqi.box(on, Rect2(at + Vector2(12, 31), Vector2(maxf((SIZE.x - 24) * k, 8), 8)), ORANGE, Color.TRANSPARENT, 4)

# Whoever got the wrong system: a phone that boots, and boots, and boots.
static func bootloop(on: Control, top: Vector2, left: int) -> void:
	const SIZE := Vector2(104, 178)
	var since := LOOP - left
	var k := since % LOOP_EVERY
	var at := (top - Vector2(SIZE.x / 2, SIZE.y - 30)).clamp(Vector2(8, 118), on.size - SIZE - Vector2(8, 8)).round()
	if k < LOOP_DOWN:
		at.x += sin(since * 2.0) * maxf(6.0 - k, 0.0)
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.07, 0.07, 0.08), Color(0.35, 0.35, 0.38), 14)
	DrKonqi.box(on, Rect2(at + Vector2(6, 14), SIZE - Vector2(12, 28)), Color.BLACK if k < LOOP_DOWN else Color(0.36, 0.12, 0.33), Color.TRANSPARENT, 4)
	var mid := at + Vector2(SIZE.x / 2, 78)
	if k < LOOP_DOWN:
		for i in 10:
			var a := TAU * i / 10.0
			on.draw_circle(mid + Vector2(cos(a), sin(a)) * 20, 3.2, Color(ORANGE, 0.15 + 0.85 * fposmod(i / 10.0 - since / 20.0, 1.0)), true, -1, true)
		KDialog.say(on, at + Vector2(SIZE.x / 2, 128), "Booting", 1.0, Color(0.85, 0.85, 0.85), 13, true)
		KDialog.say(on, at + Vector2(SIZE.x / 2, 146), "try %d" % (since / LOOP_EVERY + 1), 1.0, Color(0.55, 0.55, 0.55), 12, true)
	else:
		KDialog.say(on, mid + Vector2(0, 4), "Welcome", 1.0, Color.WHITE, 15, true)
