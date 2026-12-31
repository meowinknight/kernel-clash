class_name Geeko
extends Paper
# Geeko, the chameleon of openSUSE, as a glossy sticker: the logo (tools/geeko.py) on one sheet that bends at a few bones.
# The print is scraped off as the health goes down, see art/sticker.gdshader. The rules of his moves are at the end.

const JOINTS := {"body": Vector2(660, 400), "head": Vector2(930, 270), "tail": Vector2(430, 400), "hind": Vector2(510, 400), "front": Vector2(830, 400)}   # on the picture
const EYE := Vector2(1137, 253)
const MOUTH := Vector2(1225, 345)
const GRID := 16.0
const PINK := Color(0.91, 0.26, 0.44)
const FALLS := 0.6         # how long a scrap is in the air
# Degrees and metres. lean: nose down. hn, fn: the hind and the front legs, to the front. roll: around, onto the back.
# turn: around, like a card. big: the tail. tongue: how long, and aim: how far up it points.
const STANCE := {"lean": 0.0, "head": 0.0, "nod": 0.0, "go": 0.0, "up": 0.0, "roll": 0.0, "squash": 0.0, "tail": 0.0, "hn": 0.0, "fn": 0.0,
	"turn": 0.0, "big": 1.0, "tongue": 0.0, "aim": 0.0}
const STANCES := {
	"idle": {}, "menu": {},
	"air": {"lean": -8.0, "hn": -38.0, "fn": 40.0, "tail": 14.0},
	"dash": {"lean": 6.0, "head": -6.0, "hn": -46.0, "fn": 48.0, "go": 0.1, "squash": 0.08, "tail": -12.0},
	"block": {"head": 24.0, "nod": -0.1, "squash": 0.14, "tail": 16.0, "go": -0.08},
	"hit": {"lean": -16.0, "head": -20.0, "fn": 34.0, "go": -0.12, "tail": 20.0},
	"dizzy": {"head": 18.0, "squash": 0.12, "tail": -14.0},
	"ko": {"roll": 180.0, "head": -14.0, "hn": 24.0, "fn": -22.0},
	"win": {"lean": -26.0, "head": -10.0, "fn": 62.0, "tail": 18.0, "up": 0.06},
	"punch_wind": {"lean": -5.0, "head": -10.0, "nod": -0.1, "go": -0.1},
	"punch": {"lean": 5.0, "head": 8.0, "nod": 0.16, "go": 0.22, "hn": -22.0},
	"kick_wind": {"head": -14.0, "nod": -0.08},
	"kick": {"lean": -20.0, "go": 0.2, "fn": 82.0, "hn": -18.0, "tail": 14.0},
	"lick_wind": {"head": -12.0, "nod": -0.1, "go": -0.08},
	"lick": {"head": 4.0, "nod": 0.1, "go": 0.14, "tongue": 0.62},
	"lick2_wind": {"head": 22.0, "nod": -0.05, "tongue": 0.2, "aim": -50.0},
	"lick2": {"head": -10.0, "nod": 0.12, "go": 0.16, "tongue": 0.8, "aim": 22.0},
	"lick3_wind": {"lean": 10.0, "head": 26.0, "squash": 0.14, "tongue": 0.25, "aim": -40.0},
	"lick3": {"lean": -24.0, "head": -24.0, "go": 0.16, "tongue": 1.15, "aim": 58.0, "fn": 40.0},
	"whip_wind": {"turn": 40.0, "lean": -8.0, "tail": -30.0, "big": 1.15, "go": -0.1},
	"whip": {"turn": 180.0, "lean": 8.0, "tail": 34.0, "big": 1.75, "go": 0.3, "up": 0.1},
	"tongue_wind": {"head": -16.0, "nod": -0.16, "go": -0.14, "squash": 0.1},
	"tongue": {"head": 2.0, "nod": 0.12, "go": 0.12, "fn": 14.0},
	"leap_wind": {"squash": 0.3, "head": -10.0, "hn": 20.0, "fn": -10.0},
	"leap": {"lean": -14.0, "hn": -50.0, "fn": 60.0, "tail": 20.0},
	"stick": {"hn": -26.0, "fn": 34.0, "tail": 10.0},
	"uppercut_wind": {"lean": 12.0, "head": 24.0, "squash": 0.16},
	"uppercut": {"lean": -34.0, "head": -26.0, "nod": 0.06, "fn": 50.0, "up": 0.1},
	"sweep_wind": {"squash": 0.12, "go": -0.1, "head": 10.0},
	"sweep": {"squash": 0.3, "head": 16.0, "nod": 0.12, "go": 0.26, "fn": 40.0},
	"dive_wind": {"lean": -20.0, "fn": 50.0},
	"dive": {"lean": 36.0, "fn": 44.0, "hn": -40.0, "tail": -16.0},
	"cast_wind": {"lean": -8.0, "head": -10.0},
	"cast": {"head": 6.0, "nod": 0.1, "go": 0.1},
	"summon": {"lean": -22.0, "head": -14.0, "fn": 54.0, "tail": 14.0},
}

static var sheet_of: ArrayMesh
var doing := STANCE.duplicate()
var paint := ShaderMaterial.new()
var tongue := MeshInstance3D.new()
var licks := []            # the materials of the tongue, from the back to the front
var reach := -1.0          # its length, if it is not that of the pose, and where it points
var reach_up := 0.0
var peeled := 0.0
var worn := 0.0            # 0 as new, 1 when knocked out

func knows(id: String) -> bool:
	return STANCES.has(id)

func build(info: Dictionary, height: float) -> void:
	data = info
	size = height / info.high
	add_child(body)
	add_child(plane)   # not used, but freed with the rest
	body.add_child(skel)
	for id in JOINTS:
		ids[id] = skel.add_bone(id)
		var at := place(JOINTS[id].x, JOINTS[id].y)
		if id != "body":
			skel.set_bone_parent(ids[id], ids.body)
			at -= place(JOINTS.body.x, JOINTS.body.y)
		skel.set_bone_rest(ids[id], Transform3D(Basis.IDENTITY, at))
	skel.reset_bone_poses()
	var art: Texture2D = preload("res://characters/geeko.png")
	if sheet_of == null:
		sheet_of = grid(art.get_size())
	var m := MeshInstance3D.new()
	m.mesh = sheet_of
	m.skin = skel.create_skin_from_rest_transforms()
	paint.shader = preload("res://art/sticker.gdshader")
	paint.set_shader_parameter("art", art)
	paints.append(paint)
	m.material_override = paint
	m.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 5, 4))
	skel.add_child(m)
	m.skeleton = NodePath("..")
	tongue.mesh = ArrayMesh.new()
	body.add_child(tongue)
	for c in [Color.WHITE, PINK, PINK.lerp(Color.WHITE, 0.5)]:
		var lick := ShaderMaterial.new()
		lick.shader = preload("res://art/tongue.gdshader")
		lick.render_priority = licks.size() + 1
		lick.set_shader_parameter("color", c)
		licks.append(lick)

# How much a point of the picture hangs on each bone besides the body.
static func hold(p: Vector2) -> Dictionary:
	var low := smoothstep(385.0, 500.0, p.y)
	return {"head": smoothstep(850.0, 1000.0, p.x), "tail": (1.0 - smoothstep(330.0, 480.0, p.x)) * smoothstep(170.0, 420.0, p.y),
		"hind": low * smoothstep(430.0, 490.0, p.x) * (1.0 - smoothstep(590.0, 680.0, p.x)),
		"front": low * smoothstep(690.0, 760.0, p.x) * (1.0 - smoothstep(910.0, 960.0, p.x))}

func grid(pixels: Vector2) -> ArrayMesh:
	var n := Vector2i((pixels / GRID).ceil())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n.y + 1:
		for i in n.x + 1:
			var uv := Vector2(i, j) / Vector2(n)
			var bones := PackedInt32Array([ids.body])
			var weights := PackedFloat32Array([1.0])
			var on := hold(uv * pixels)
			for id in on.keys().filter(func(k): return on[k] > 0.0):   # never more than three
				bones.append(ids[id])
				weights.append(on[id])
				weights[0] -= on[id]
			weights[0] = maxf(weights[0], 0.0)
			bones.resize(4)
			weights.resize(4)
			st.set_uv(uv)
			st.set_bones(bones)
			st.set_weights(weights)
			st.add_vertex(place(uv.x * pixels.x, uv.y * pixels.y))
	for j in n.y:
		for i in n.x:
			var at := j * (n.x + 1) + i
			for q in [0, 1, n.x + 1, 1, n.x + 2, n.x + 1]:
				st.add_index(at + q)
	return st.commit()

func pick(on: bool) -> void:
	paint.set_shader_parameter("picked", on)

# The tongue, in metres: a white edge, pink, and a line of light.
func stick_out(long: float, t: float) -> void:
	var m: ArrayMesh = tongue.mesh
	tongue.visible = long > 0.06
	if not tongue.visible:
		return
	m.clear_surfaces()
	var line := []
	for i in 8:   # in centimetres: stroke() leaves out what is shorter than 0.1
		var k := i / 7.0
		line.append(Vector2(k * long, sin(k * 9.0 - t * 30.0) * 0.035 * k * (1.0 - k) * 3.0) * 100.0)
	for q in [[15.0, 24.0, 0.0], [7.5, 16.5, 0.0], [1.6, 3.0, 2.0]]:
		var spots := []
		var n := m.get_surface_count()
		Yumi.stroke(spots, line.map(func(p): return p + Vector2(0, q[2])), q[0])
		Yumi.stroke(spots, [line[-1] + Vector2(0, q[2])], q[1])   # the sticky end
		var v := PackedVector3Array(spots.map(func(p): return Vector3(0.004 * (n + 1), p.y * 0.01, p.x * 0.01)))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(n, licks[n])

# 0: flat, 1: all of it is rolled up on the floor. From the top down, first a corner.
func peel_off(how: float) -> void:
	peeled = how
	paint.set_shader_parameter("peel_radius", RADIUS * global_basis.get_scale().y if how > 0.01 else 0.0)
	if how > 0.01:
		var way := Vector3(side() * 0.45 * (1.0 - how), 1, 0).normalized()
		paint.set_shader_parameter("peel_way", way)
		paint.set_shader_parameter("peel_from", global_position + way * lerpf(1.25, RADIUS, how) * global_basis.get_scale().y)

func wear(how: float) -> void:
	worn = how
	paint.set_shader_parameter("worn", how)

func pose(id: String, speed: float, t: float, walk: float, color: Color) -> void:
	var want: Dictionary = STANCE.merged(STANCES.get(id, {}), true)
	for k in doing:
		doing[k] = lerpf(doing[k], want[k], speed)
	var stride := sin(t * 13.0) * walk
	swing("hind", doing.hn + stride * 26.0)
	swing("front", doing.fn - stride * 26.0)
	swing("tail", -doing.tail - sin(t * 2.2) * 4.0)
	swing("head", -doing.head - sin(t * 2.2 + 0.8) * 1.5 - (sin(t * 5.0) * 7.0 if id == "dizzy" else 0.0))
	skel.set_bone_pose_scale(ids.tail, Vector3(1, doing.big, doing.big))
	skel.set_bone_pose_position(ids.head, skel.get_bone_rest(ids.head).origin + Vector3(0, 0, doing.nod))
	# Leans on the feet that stay down, and rolls around the middle
	var lean := Basis(Vector3.RIGHT, deg_to_rad(doing.lean + stride * 2.5))
	var rolls := Basis(Vector3.RIGHT, deg_to_rad(doing.roll))
	var feet := place(250.0 if doing.lean < 0.0 else 890.0, data.foot)
	var middle := Vector3(0, 0.5 * data.high * size, 0)
	body.basis = Basis(Vector3.UP, deg_to_rad(doing.turn)) * rolls * lean
	body.position = Vector3(0, doing.up + absf(stride) * 0.035, doing.go) + Basis(Vector3.UP, deg_to_rad(doing.turn)) * rolls * (feet - lean * feet - middle) + middle
	body.scale = Vector3(1, 1.0 - doing.squash, 1.0 + doing.squash * 0.4)
	paint.set_shader_parameter("flash", color)
	var mouth := skel.get_bone_global_pose(ids.head) * (place(MOUTH.x, MOUTH.y) - place(JOINTS.head.x, JOINTS.head.y))
	var up: float = doing.aim if reach < 0.0 else reach_up
	tongue.transform = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(up)).scaled_local(Vector3(-side(), 1, 1)), mouth)
	stick_out(doing.tongue if reach < 0.0 else reach, t)
	for p in licks:
		p.set_shader_parameter("flash", color)

# Every hit scrapes off more, and what comes off flies away.
static func draw(f: Fighter) -> void:
	var sticker: Geeko = f.rig.paper
	var goal := 1.0 - f.hp / float(Fighter.MAX_HP)
	if goal > sticker.worn + 0.005 and f.state in ["hit", "ko", "blockstun", "dizzy"]:
		scraps(f.get_parent(), Vector3(f.pos.x, f.pos.y + 0.6, 0.15), 4 + int((goal - sticker.worn) * 130.0), signf(f.vel.x))
	if goal != sticker.worn:
		sticker.wear(goal)
	draw_moves(f, sticker)

# Bits of green print with a white back.
static func scraps(parent: Node, at: Vector3, count: int, way: float) -> void:
	if not Fx.enabled:
		return
	for i in mini(count, 26):
		var n := MeshInstance3D.new()
		var m: PrimitiveMesh = PrismMesh.new() if i % 2 else BoxMesh.new()
		m.set("size", Vector3(randf_range(0.05, 0.15), randf_range(0.04, 0.1), 0.006))
		n.mesh = m
		n.material_override = Fx.flat(Color("73ba25") if i % 3 else Color(0.95, 0.95, 0.95))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(n)
		n.position = at + Vector3(randf_range(-0.7, 0.7), randf_range(-0.35, 0.35), randf_range(0.0, 0.2))
		var time := randf_range(FALLS, FALLS * 2.0)
		var t := n.create_tween().set_parallel()
		t.tween_property(n, "position:x", n.position.x + way * randf_range(0.2, 1.2) + randf_range(-0.4, 0.4), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(n, "position:y", n.position.y + randf_range(0.2, 0.7), time * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_property(n, "position:y", at.y - 0.55, time * 0.7).set_delay(time * 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(n, "rotation", Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), time)
		t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.25).set_delay(time)
		t.chain().tween_callback(n.queue_free)

static func draw_moves(f: Fighter, sticker: Geeko) -> void:
	var d: Duel = f.get_parent()
	sticker.reach = -1.0
	if f.state == "attack" and f.move.has("reels") and f.frame >= f.move.startup:
		var foe := d.foe_of(f)
		var most: float = maxf(licked(f, Rect2(0, 0, f.move.box.size.x, 1)).size.x + 0.3 - MOUTH_AT, 0.05)
		if f.frame > f.move.startup + f.move.active:
			most *= maxf(1.0 - (f.frame - f.move.startup - f.move.active) / 6.0, 0.0)
		sticker.reach = minf(most, maxf(absf(foe.pos.x - f.pos.x) - MOUTH_AT, 0.05)) if f.built > 0 and f.connected else most
		sticker.reach_up = 3.0
	if f.stuck > 0:
		sticker.reach = 0.45 if f.lick_wait > LICK_EVERY - 8 else 0.0
		sticker.reach_up = 25.0
	if f.state == "attack" and f.frame >= f.move.startup and f.swiped != f.swings:
		f.swiped = f.swings
		var pink := Color(PINK, 0.65)
		match f.move.pose:
			"lick2": Yumi.bow(d, f.pos, f.facing, [-60, 45, 1.6, 0.9, 0.6, 0.22], pink)
			"lick3": Yumi.bow(d, f.pos, f.facing, [-50, 85, 1.65, 1.5, 0.6, 0.3], pink)
			"whip": Yumi.bow(d, f.pos, f.facing, [130, -35, 1.75, 1.3, 0.6, 0.5], Color(0.55, 0.85, 0.25, 0.8))
			"uppercut": Yumi.bow(d, f.pos, f.facing, [-50, 95, 1.1, 1.4, 0.7, 0.3], Color(0.55, 0.85, 0.25, 0.8))
			"sweep": Yumi.bow(d, f.pos, f.facing, [-120, -10, 1.5, 0.4, 0.4, 0.26], Color(0.55, 0.85, 0.25, 0.8))
			"dive": Yumi.bow(d, f.pos, f.facing, [110, -60, 1.1, 1.0, 0.4, 0.34], Color(0.55, 0.85, 0.25, 0.8))
	if f.snap_left > 0:   # as if behind a glass: a picture of him as he was
		f.rig.cover(Color(1, 1, 1, maxf(f.rig.flash, 0.16 + 0.12 * sin(f.clock * 9.0))))
	if f.cropped:
		var t := d.since_ko()
		sticker.reach = 0.0
		f.position.x += sin(t * 2.6) * 0.03 if t < PULLS else 0.0
		sticker.peel_off(smoothstep(0.0, 1.0, clampf((t - PULLS) / float(PEELING), 0.0, 1.0)))
		if t == PULLS + PEELING:
			f.cue.emit("land")
		return
	var goal := 0.18 + 0.4 * f.peel / PEELS if f.stuck > 0 and f.peel > 0 else 0.24 if f.state == "dizzy" else 0.2 if f.state == "hit" else 0.0
	sticker.peel_off(lerpf(sticker.peeled, goal, 0.25))

# Knocked out he is uninstalled, in the terminal that everybody has.
static func removal(on: Control, at: Vector2, age: int, blink: int, ends: bool) -> void:
	if age < 6:
		return
	var rows := [["sudo zypper rm geeko", Prompt.WHITE], ["The following package is going to be REMOVED:", Prompt.WHITE], ["  geeko", Prompt.RED],
		["1 package to remove.", Prompt.WHITE], ["Continue? [y/n/v/...? shows all options] (y): y", Prompt.WHITE], ["(1/1) Removing: geeko ....................[done]", Color(0.5, 1, 0.5)]]
	Prompt.log(on, at, rows, 1 + (age - 6) / 7 if age < PULLS + PEELING else 7, ends or (blink / 25) % 2 == 0)

# ---- the rules ----

const RADIUS := 0.12             # of the roll
const PULLS := 16                # frames until he comes off
const PEELING := 56
const GONE := 92
const MOUTH_AT := 0.95           # metres in front of him
const LONGEST := 34              # frames of pulling
const STICK := 210
const PEELS := 8                 # presses to get him off
const LICK_EVERY := 16
const LICK := 2
const RIDE := {"pose": "stick", "startup": 1, "active": 999, "recovery": 1}
const KICK_OFF := {"damage": 8, "stun": 28, "push": Vector2(7, 6), "says": "zypper rm"}
const SNAP := 360
const WEED_SPEED := 8.5
const WEED_END := 11.0           # metres from the middle, where it turns around
const WEEDS := [{"big": 0.62, "damage": 9, "stun": 26, "push": Vector2(5, 6), "no_meter": true}, {"big": 0.9, "damage": 12, "stun": 30, "push": Vector2(6, 7), "no_meter": true},
	{"big": 1.25, "damage": 16, "stun": 36, "push": Vector2(8, 9), "no_meter": true}]

# The box of the tongue grows while it comes out.
static func licked(f: Fighter, box: Rect2) -> Rect2:
	var long: float = box.size.x * clampf((f.frame - f.move.startup) / 8.0, 0.1, 1.0)
	return Rect2(box.position.x if f.facing > 0 else box.end.x - long, box.position.y, long, box.size.y)

static func caught(d: Duel, f: Fighter, foe: Fighter) -> void:
	f.built = 1
	Fx.pop(d, Vector3(foe.pos.x, foe.pos.y + 1.6, 0.6), "zypper in " + foe.id, f.info.color)

# Pulls them in, and leaves a moment to follow up.
static func reel(f: Fighter, foe: Fighter) -> void:
	if f.state != "attack" or not f.move.has("reels") or not f.connected or f.built == 0 or foe.state != "hit":
		return
	var gap := (foe.pos.x - f.pos.x) * f.facing
	if gap > 1.05 and f.built < LONGEST:
		f.built += 1
		f.frame = f.move.startup + 9
		foe.vel = Vector2(-f.facing * minf(15.0, (gap - 0.95) / Fighter.DT), clampf((f.pos.y - foe.pos.y) * 8.0, -10.0, 10.0))
		foe.stun = foe.frame + 14
		return
	f.built = 0
	f.frame = f.move.startup + f.move.active + f.move.recovery - 9
	foe.vel = Vector2(0, 3.5)
	foe.grounded = false
	foe.stun = foe.frame + 26

static func stick(d: Duel, f: Fighter, foe: Fighter) -> void:
	if foe.hp == 0 or f.state != "attack":
		return
	f.stuck = STICK
	f.peel = 0
	f.lick_wait = 0
	f.buffered = ""
	f.move = RIDE
	f.enter("attack")
	d.sound.emit("land")

static func step(d: Duel, f: Fighter) -> void:
	if f.snap_left > 0 and d.phase == "fight" and f.held == 0:
		f.snap_left -= 1
		if f.snap_left == 0 or f.hp <= 1:
			roll_back(d, f)
	if f.stuck > 0:
		ride(d, f, d.foe_of(f))

# On the foe: nothing hits him there, but every button they press peels him off a bit.
static func ride(d: Duel, f: Fighter, foe: Fighter) -> void:
	f.stuck -= 1
	f.lick_wait = maxi(f.lick_wait - 1, 0)
	if f.state != "attack" or not f.move.has("pose") or f.move.pose != "stick":
		f.stuck = 0
		return
	f.pos = foe.pos + Vector2(0, 0.45)
	f.vel = Vector2.ZERO
	f.facing = foe.facing
	f.grounded = false
	f.invuln = 2
	foe.slowed = maxi(foe.slowed, 3)
	var theirs: Dictionary = d.cmds[d.fighters.find(foe)]
	f.peel += int(Controls.PRESSED.any(func(k): return theirs.get(k, false)))
	var button := f.buffered
	f.buffered = ""
	if f.peel >= PEELS or foe.state == "ult":
		Fx.pop(d, Vector3(f.pos.x, f.pos.y + 1.4, 0.7), "peeled off", foe.info.color)
		let_go(f, Vector2(-foe.facing * 6.0, 6.0))
		f.stun = 34
		f.enter("hit")
		d.sound.emit("break")
	elif f.stuck == 0 or d.phase != "fight" or foe.state == "ko" or foe.depth != 0.0 or foe.hidden or foe.held > 0 or foe.pos.y < -1.5 or button == "jump":
		let_go(f, Vector2(-foe.facing * 3.5, 9.5))
	elif button in ["heavy", "special", "normal"]:
		let_go(f, Vector2(foe.facing * 4.5, 8.0))
		d.strike(foe, KICK_OFF, -foe.facing, true)
	elif button == "light" and f.lick_wait == 0:   # hurts, but never knocks out, and they can go on
		f.lick_wait = LICK_EVERY
		foe.hp = maxi(foe.hp - LICK, 1)
		foe.rig.flash = 0.45
		f.meter = minf(f.meter + LICK, Fighter.MAX_METER)
		d.burst(Vector3(f.pos.x + f.facing * 0.5, f.pos.y + 0.6, 0.8), PINK, 5, 0.6)
		d.sound.emit("hit")

static func let_go(f: Fighter, way: Vector2) -> void:
	f.stuck = 0
	f.peel = 0
	f.cooldown = f.special().cooldown
	f.air_jump = true
	f.vel = way
	f.enter("free")

static func roll_back(d: Duel, f: Fighter) -> void:
	f.snap_left = 0
	f.stuck = 0
	d.burst(Vector3(f.pos.x, f.pos.y + 0.7, 0.4), Color.WHITE, 24, 1.6)
	f.pos = f.snap_pos if d.arena.top_at(f.snap_pos.x, f.snap_pos.y) != Arena.NONE else d.arena.nearest(f.snap_pos)
	f.vel = Vector2.ZERO
	f.grounded = f.supported()
	f.air_jump = true
	f.buffered = ""
	f.enter("free")
	d.burst(Vector3(f.pos.x, f.pos.y + 0.7, 0.4), f.info.color, 30, 1.8)
	Fx.pop(d, Vector3(f.pos.x, f.pos.y + 1.7, 0.6), "snapper rollback", f.info.color)
	d.arena.line.emit("# snapper rollback", Arena.GREEN)
	d.sound.emit("undo")

# Every one is a snapshot of that day, as on Tumbleweed.
static func version(d: Duel, f: Fighter, n: int) -> void:
	var day := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - (WEEDS.size() - 1 - n) * 86400).replace("-", "")
	Fx.pop(d, Vector3(f.pos.x, f.pos.y + 1.7, 0.6), "Tumbleweed " + day, f.info.color)
	d.arena.line.emit("openSUSE Tumbleweed %s" % day, Arena.GREEN)
	d.sound.emit("whoosh")

# Rolls to the end of the map and comes back bigger. Can be jumped over, blocked and parried.
static func tumble(d: Duel, t: Dictionary) -> void:
	var foe := d.foe_of(t.owner)
	t.pos.x += t.dir * WEED_SPEED * Fighter.DT
	var under := d.arena.top_at(t.pos.x, t.pos.y + 0.5)
	if under != Arena.NONE:
		t.ground = under   # over a gap the wind carries it
	t.up -= 20.0 * Fighter.DT
	t.pos.y += t.up * Fighter.DT
	if t.pos.y <= t.ground:
		t.pos.y = t.ground
		t.up = 3.6
	var big: float = t.big
	t.node.position = Vector3(t.pos.x, t.pos.y + big, 0)
	t.node.rotation.z -= t.dir * WEED_SPEED * Fighter.DT / big
	t.node.scale = t.node.scale.lerp(Vector3.ONE * big, 0.12)
	if not t.done and d.phase == "fight" and foe.depth == 0.0 and not foe.hidden and Rect2(t.pos + Vector2(-big, 0) * 0.8, Vector2(big, big) * 1.6).intersects(foe.hurtbox()):
		if d.strike(foe, WEEDS[t["pass"]], t.dir) != "miss":
			t.done = true
	if t.pos.x * t.dir > WEED_END:
		t["pass"] += 1
		if t["pass"] >= WEEDS.size():
			t.life = 0
			return
		t.dir = -t.dir
		t.done = false
		t.big = WEEDS[t["pass"]].big
		if d.phase == "fight":
			version(d, t.owner, t["pass"])

# A ball of dry twigs, one metre in radius.
static func weed() -> Node3D:
	var root := Node3D.new()
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	for i in 26:
		var m := TorusMesh.new()
		m.outer_radius = dice.randf_range(0.55, 1.0)
		m.inner_radius = m.outer_radius - dice.randf_range(0.035, 0.07)
		m.rings = 20
		m.ring_segments = 4
		var n := Fx.part(m, Fx.flat(Color(0.62, 0.45, 0.22).lerp(Color(0.86, 0.72, 0.42), dice.randf())))
		root.add_child(n)
		n.rotation = Vector3(dice.randf_range(0, TAU), dice.randf_range(0, TAU), 0)
		n.position = Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * (1.0 - m.outer_radius) * 0.6
	root.scale = Vector3.ONE * 0.1
	return root
