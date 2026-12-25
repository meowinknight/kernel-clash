class_name Saver
extends Arena
# Screensaver: a logo bounces around the arena and hurts whoever it touches. If it ever
# goes exactly into a corner, both ultimates are ready.

const SIZE := Vector2(2.4, 1.0)
const AREA := Rect2(-6.8, 1.25, 13.6, 4.4)   # its lowest point is head height in the middle, chest height on the steps
const CORNER := 0.09                         # how close to a corner still counts
const TOUCH := {"damage": 10, "stun": 24, "push": Vector2(6, 4), "no_meter": true}
const COLORS := [Color(0.95, 0.35, 0.35), Color(0.4, 0.75, 1), Color(0.45, 0.9, 0.45), Color(1, 0.8, 0.3), Color(0.85, 0.5, 1)]

var at := Vector2.ZERO    # the middle of the logo
var vel := Vector2.ZERO
var rest := [0, 0]        # frames until it can hurt each fighter again
var color := 0
var logo := Node3D.new()
var plate: MeshInstance3D
var flash := 0

func has_log() -> bool: return true

func build() -> void:
	view = 8.6
	add_floor("land", -5.8, 5.8, 0.0)
	add_floor("block", -5.8, -3.8, 1.2, 1.2)
	add_floor("block", 3.8, 5.8, 1.2, 1.2)
	screen = [["", DIM]]
	plate = Fx.part(Fx.box(Vector3(SIZE.x, SIZE.y, 0.3)), Fx.flat(COLORS[0]))
	logo.add_child(plate)
	var l := Label3D.new()
	l.text = "KERNEL\nCLASH"
	l.font_size = 80
	l.outline_size = 0
	l.line_spacing = -18
	l.pixel_size = 0.0052
	l.modulate = Color(0.08, 0.08, 0.08)
	l.position.z = 0.16
	logo.add_child(l)
	add_child(logo)

func reset() -> void:
	at = Vector2(rng.randf_range(-2, 2), 4.6)
	vel = Vector2(3.3 * (1 if rng.randf() < 0.5 else -1), -2.1)
	rest = [90, 90]
	flash = 0

func box() -> Rect2: return Rect2(at - SIZE / 2, SIZE)

func tick(duel) -> void:
	flash = maxi(flash - 1, 0)
	at += vel * Fighter.DT
	var room := AREA.grow_individual(-SIZE.x / 2, -SIZE.y / 2, -SIZE.x / 2, -SIZE.y / 2)
	var side := at.x < room.position.x or at.x > room.end.x
	var level := at.y < room.position.y or at.y > room.end.y
	if side or level:
		var dx := minf(absf(at.x - room.position.x), absf(at.x - room.end.x))
		var dy := minf(absf(at.y - room.position.y), absf(at.y - room.end.y))
		var corner := dx < CORNER and dy < CORNER
		if side or corner:
			vel.x = absf(vel.x) * (1 if at.x < 0 else -1)
		if level or corner:
			vel.y = absf(vel.y) * (1 if at.y < room.get_center().y else -1)
		at = at.clamp(room.position, room.end)
		color = (color + 1) % COLORS.size()
		if corner:
			flash = 60
			duel.shake = maxf(duel.shake, 0.3)
			duel.sound.emit("corner")
			for f in duel.fighters:
				f.meter = Fighter.MAX_METER
				duel.say(f, "CORNER!")
	for i in 2:
		rest[i] = maxi(rest[i] - 1, 0)
		var f: Fighter = duel.fighters[i]
		if rest[i] == 0 and f.depth == 0.0 and not f.hidden and box().intersects(f.hurtbox()):
			var dir := 1 if f.pos.x >= at.x else -1
			var result: String = duel.strike(f, TOUCH, dir)
			if result != "miss":
				rest[i] = 60
			if result == "parry":   # a parry knocks it away
				vel.x = -dir * absf(vel.x)

func danger(f: Fighter) -> Array:
	var ahead := at + vel * 0.35
	return [[ahead.x, 1.9]] if ahead.y - SIZE.y / 2 < f.pos.y + 1.9 and ahead.y + SIZE.y / 2 > f.pos.y else []

func draw() -> void:
	super.draw()
	logo.position = Vector3(at.x, at.y, 0)
	plate.material_override.albedo_color = Color.WHITE if (flash / 4) % 2 == 1 else COLORS[color]
