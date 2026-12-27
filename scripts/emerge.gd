class_name Emerge
extends Arena
# The Portage map's gimmick. Packages are announced, build for a while, then either drop
# in as a block to stand on or, one time in FAIL_ONE_IN, blow up. Pure 60 Hz logic.

const FAIL_ONE_IN := 4
const FIRST_WAIT := 240
const WAIT := 300           # pause between packages
const STAY := 540           # how long an installed block stays
const FALL := 14
const BLINK := 75
const DROP := {"damage": 12, "stun": 30, "push": Vector2(6, 5)}
const BLAST := {"damage": 14, "stun": 34, "push": Vector2(5, 11)}
# name, width, height, frames to build
const PACKAGES := [
	["app-editors/nano", 1.5, 0.7, 180], ["sys-apps/sed", 1.4, 0.7, 170], ["app-misc/screen", 1.7, 0.8, 200],
	["dev-vcs/git", 2.3, 1.0, 280], ["dev-lang/python", 2.6, 1.0, 320], ["sys-libs/glibc", 2.8, 1.1, 350],
	["sys-devel/gcc", 4.0, 1.3, 460], ["dev-lang/rust", 4.1, 1.3, 470], ["www-client/chromium", 4.3, 1.4, 500],
]

var state := "wait"     # wait, build, fall, installed
var frame := 0
var wait := FIRST_WAIT
var package := []
var spot := 0.0
var count := 0
var force := ""         # tests only: "ok" or "fail"
var last := -1
var slab: Floor         # what can be stood on while a package is installed
var outline := Node3D.new()
var block := MeshInstance3D.new()
var label := Label3D.new()

func has_log() -> bool: return true

func build() -> void:
	super.build()
	slab = add_floor("block", 0, 0, 0, 1.0, 2.6, "", false)
	slab.on = false
	var mat := Fx.flat(Color(0.95, 0.95, 0.95))
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 4:
		outline.add_child(Fx.part(Fx.box(Vector3.ONE), mat))
	add_child(outline)
	block.mesh = Fx.box(Vector3.ONE)
	block.material_override = Fx.flat(Color(0.62, 0.62, 0.62))
	add_child(block)
	label.font_size = 64
	label.outline_size = 0
	label.modulate = Color(0.1, 0.1, 0.1)
	add_child(label)

func reset() -> void:
	state = "wait"
	frame = 0
	wait = FIRST_WAIT
	slab.on = false
	show_parts()

# How far the current build is, 0 to 1, or -1 when nothing is building.
func progress() -> float:
	return frame / float(package[3]) if state == "build" else -1.0

func solid() -> Rect2:
	return Rect2(spot - package[1] / 2, 0, package[1], package[2]) if state == "installed" else Rect2()

func tick(duel) -> void:
	frame += 1
	match state:
		"wait":
			if frame >= wait:
				announce(duel)
		"build":
			if frame >= package[3]:
				if force == "fail" or (force == "" and rng.randi() % FAIL_ONE_IN == 0):
					explode(duel)
				else:
					line.emit(">>> Installing (%d of 128) %s" % [count, package[0]], GREEN)
					go("fall")
		"fall":
			if frame >= FALL:
				go("installed")
				land(duel)
		"installed":
			if frame == STAY - BLINK:
				line.emit(">>> Unmerging %s" % package[0], GREEN)
			if frame >= STAY:
				wait = WAIT
				go("wait")
	slab.on = state == "installed"
	if state == "installed":
		slab.x0 = spot - package[1] / 2
		slab.x1 = spot + package[1] / 2
		slab.top = package[2]
		slab.thick = package[2]
	show_parts()

func busy_line(r: RandomNumberGenerator) -> Array:
	return ["[%3d%%] Building %s: %s.o" % [int(progress() * 100), package[0], Tty.word(r)], PLAIN] if progress() >= 0.0 else []

func danger(_f: Fighter) -> Array:
	return [[spot, package[1] / 2 + 1.1]] if state == "fall" or (state == "build" and package[3] - frame < 100) else []

func go(to: String) -> void:
	state = to
	frame = 0

func announce(duel) -> void:
	var n := rng.randi() % PACKAGES.size()
	if n == last:
		n = (n + 1) % PACKAGES.size()
	last = n
	package = PACKAGES[n]
	count = count % 128 + 1
	# Always leave room to stand on both sides.
	var room: float = Fighter.STAGE_HALF - package[1] / 2 - 1.4
	spot = rng.randf_range(-room, room)
	line.emit(">>> Emerging (%d of 128) %s" % [count, package[0]], GREEN)
	duel.sound.emit("bell")
	go("build")

func under(f: Fighter, margin: float, height: float) -> bool:
	return absf(f.pos.x - spot) < package[1] / 2 + margin and f.pos.y < height and f.pos.y > -0.5

func away(f: Fighter) -> int:
	if absf(f.pos.x - spot) < 0.05:
		return -f.facing
	return 1 if f.pos.x > spot else -1

func land(duel) -> void:
	duel.shake = maxf(duel.shake, 0.25)
	duel.sound.emit("cube")
	for f in duel.fighters:
		if under(f, Fighter.HALF_WIDTH * 0.8, package[2]):
			var dir := away(f)
			duel.strike(f, DROP, dir, true)
			f.pos.x = spot + dir * (package[1] / 2 + Fighter.HALF_WIDTH)   # squeezed out sideways

func explode(duel) -> void:
	line.emit(" * ERROR: %s failed (compile phase)" % package[0], RED)
	duel.shake = 0.5
	duel.sound.emit("explosion")
	var size := maxf(package[1] + 2.4, 4.0)
	Fx.explosion(duel, Vector3(spot, size * 0.48, 0.9), size)
	for f in duel.fighters:
		if under(f, 0.8, 2.2):
			duel.strike(f, BLAST, away(f), true)
	wait = WAIT
	go("wait")

func show_parts() -> void:
	outline.visible = state in ["build", "fall"]
	block.visible = state in ["fall", "installed"]
	label.visible = outline.visible or block.visible
	if package.is_empty() or not label.visible:
		return
	var w: float = package[1]
	var h: float = package[2]
	const DEPTH := 2.6
	if outline.visible:
		if state == "build" and package[3] - frame < 90:   # nearly done: blink
			outline.visible = (frame / 5) % 2 == 0
		for i in 4:
			var side: Node3D = outline.get_child(i)
			var s := 1 if i % 2 == 0 else -1
			side.scale = Vector3(w, 0.03, 0.07) if i < 2 else Vector3(0.07, 0.03, DEPTH)
			side.position = Vector3(spot, 0.02, s * DEPTH / 2) if i < 2 else Vector3(spot + s * w / 2, 0.02, 0)
	var y := 0.0
	if state == "fall":
		y = lerpf(10.0, 0.0, pow(frame / float(FALL), 2))
	elif state == "installed" and STAY - frame < BLINK:
		block.visible = (frame / 5) % 2 == 0
	var left := piece(spot - w / 2, spot + w / 2)
	var from := left.x
	var to := left.y
	block.visible = block.visible and to > from
	label.visible = label.visible and spot > from and spot < to
	block.scale = Vector3(maxf(to - from, 0.01), h, DEPTH)
	block.position = Vector3((from + to) / 2, y + h / 2, 0)
	label.text = package[0]
	label.pixel_size = minf(0.0045, w * 0.9 / (package[0].length() * 36.0))
	if state == "build":   # the name lies on the floor inside the outline
		label.rotation.x = -PI / 2
		label.position = Vector3(spot, 0.03, DEPTH / 2 - 0.3)
	else:
		label.rotation.x = 0
		label.position = Vector3(spot, y + h / 2, DEPTH / 2 + 0.01)
