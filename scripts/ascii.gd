class_name Ascii
extends Node
# How Gnu ends: as ASCII art, like the one of him that GNU is known for. A picture is taken of him, and every spot of it
# becomes the character that is about as bright. Then they lose their hold, fall, and stay in a heap. Only for show.

const WIDE := 0.045          # of a character, metres
const HIGH := 0.075
const VIEW := 2.8            # metres on the picture
const MIDDLE := 1.15
const DOTS := 420            # pixels of the picture
const RAMP := ":;+=xX$&#@"
const TURNED := 16.0         # degrees: he looks at the camera, so that his horns can be seen
const FROM := 14             # frames after the knock-out: the scan starts
const DONE := 62
const FALLS := 86
const GONE := 100
const FADES := 180           # if there is another round
const TOP := 2.35            # where the scan starts, over the floor
const G := 14.0

var view: SubViewport
var cells := []              # [character, colour, place, frame it falls, where it lands, frames for that, turned]
var asked := 0

static func make(f: Fighter) -> Ascii:
	var a := Ascii.new()
	f.add_child(a)
	var v := SubViewport.new()
	a.view = v
	v.size = Vector2i(DOTS, DOTS)
	v.own_world_3d = true
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	a.add_child(v)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = VIEW
	c.position = Vector3(0, MIDDLE, 6)
	v.add_child(c)
	c.current = true
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.75
	v.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	v.add_child(sun)
	var r := Rig.new()
	v.add_child(r)
	r.setup(f.id)
	r.rotation.y = f.facing * deg_to_rad(TURNED)
	r.pose("idle", 1.0, 0.0, 0.0)
	return a

# Once the picture is there. Without a screen there is none.
func read() -> void:
	asked += 1
	if view == null or asked < 3:
		return
	var image := view.get_texture().get_image()
	view.queue_free()
	view = null
	if image == null or image.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var found := []
	var dark := 1.0
	var light := 0.0
	var dots := DOTS / VIEW
	for j in int(VIEW / HIGH):
		for i in int(VIEW / WIDE):
			var sum := Color(0, 0, 0, 0)
			for q in 9:
				var at := Vector2((i + (q % 3 + 0.5) / 3.0) * WIDE, (j + (q / 3 + 0.5) / 3.0) * HIGH) * dots
				var p := image.get_pixelv(Vector2i(at).clampi(0, DOTS - 1))
				sum += Color(p.r * p.a, p.g * p.a, p.b * p.a, p.a)
			if sum.a < 2.0:   # thin things too, he has horns
				continue
			var c := Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a)
			var lum := c.get_luminance()
			dark = minf(dark, lum)
			light = maxf(light, lum)
			found.append([c, lum, Vector2((i + 0.5) * WIDE - VIEW / 2, MIDDLE + VIEW / 2 - (j + 0.5) * HIGH)])
	for q in found:
		var k: float = clampf((q[1] - dark) / maxf(light - dark, 0.01), 0.0, 1.0)
		var c: Color = q[0]
		c.v = clampf(0.62 + 0.5 * k, 0.0, 1.0)
		c.s *= 0.85   # a letter covers little, so it has to be brighter
		var at: Vector2 = q[2]
		cells.append([RAMP[mini(int(sqrt(k) * RAMP.length()), RAMP.length() - 1)], c, at, FALLS + at.y * 9.0 + rng.randf() * 12.0, Vector2(at.x * 0.9 + rng.randfn(0.0, 0.34), 0.0), 0.0, rng.randf_range(-1.5, 1.5)])
	cells.sort_custom(func(a, b): return a[3] < b[3])
	var heap := {}
	for q in cells:   # each one on top of those that are there
		var bin := roundi(q[4].x / WIDE)
		for way in [-1, 1]:   # and down the side, if that is lower
			while heap.get(bin + way, 0) < heap.get(bin, 0) - 1:
				bin += way
		q[4] = Vector2(bin * WIDE, 0.035 + heap.get(bin, 0) * 0.042)
		heap[bin] = heap.get(bin, 0) + 1
		q[5] = sqrt(2.0 * maxf(q[2].y - q[4].y, 0.01) / G) * 60.0

static var thick: SystemFont

static func bold() -> Font:
	if thick == null:
		thick = SystemFont.new()
		thick.font_names = PackedStringArray(["monospace"])
		thick.font_weight = 700
	return thick

# How high the line is, over the floor.
static func line(t: int) -> float:
	return lerpf(TOP, 0.0, clampf((t - FROM) / float(DONE - FROM), 0.0, 1.0))

func draw_on(on: Control, base: Vector2, metre: float, t: int, ends: bool) -> void:
	var font := bold()
	var points := maxi(roundi(HIGH * metre * 1.02), 6)
	var cut := line(t)
	var alpha := 1.0 if ends else 1.0 - clampf((t - FADES) / 30.0, 0.0, 1.0)
	if t < FROM or alpha <= 0.0:
		return
	var half := Vector2(-points * 0.3, points * 0.35)
	for q in cells:   # a terminal behind him, as long as he stands
		var there := 1.0 - clampf((t - q[3] + 6.0) / 6.0, 0.0, 1.0)
		if q[2].y >= cut and there > 0.0:
			on.draw_rect(Rect2(base + Vector2(q[2].x - WIDE / 2, -q[2].y - HIGH / 2) * metre, Vector2(WIDE, HIGH) * metre).grow(0.6), Color(0.04, 0.04, 0.06, there))
	for n in cells.size():
		var q: Array = cells[n]
		var at: Vector2 = q[2]
		if at.y < cut:
			continue
		var what: String = q[0]
		var color: Color = q[1]
		var turn := 0.0
		if at.y < cut + 0.22 and t < DONE + 8:   # not decided yet
			what = RAMP[(n * 7 + t / 2 * 5) % RAMP.length()]
			color = Color(0.4, 1, 0.5)
		var since: float = t - q[3]
		if since > 0.0:
			var k: float = since / q[5]
			if k < 1.0:
				at = Vector2(lerpf(at.x, q[4].x, k), lerpf(at.y, q[4].y, k * k))
				turn = q[6] * k
			else:
				var up: float = q[5] / 60.0 * G * 0.3   # one small bounce
				var s: float = minf((since - q[5]) / 60.0, 2.0 * up / G)
				at = q[4] + Vector2(0, up * s - G * s * s / 2.0)
				turn = q[6]
		on.draw_set_transform(base + Vector2(at.x, -at.y) * metre, turn)
		on.draw_string(font, half, what, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(color, alpha))
	on.draw_set_transform(Vector2.ZERO)
	if t < DONE:
		var y := base.y - cut * metre
		on.draw_line(Vector2(base.x - metre * 0.95, y), Vector2(base.x + metre * 0.95, y), Color(0.4, 1, 0.5, 0.85), 2.0)
