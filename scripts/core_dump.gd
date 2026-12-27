class_name CoreDump
extends Node3D
# Whoever loses the match turns into a column of random characters: on the floor they lie on, or from below when
# they fell off. Only for show.

const COUNT := 90
const LASTS := 1.7        # seconds
const BOTTOM := -8.0

var parts := []           # [label, start, speed, sideways, how far from the middle, spin]
var age := 0.0

# floor_: the height it starts from, or Arena.NONE when there is only the void.
static func make(parent: Node, x: float, color: Color, floor_: float) -> void:
	if not Fx.enabled:
		return
	var c := CoreDump.new()
	parent.add_child(c)
	var low := floor_ == Arena.NONE
	c.position = Vector3(x, BOTTOM if low else floor_ + 0.3, 0.2)
	for i in COUNT:
		var l: Label3D = Fx.glyph("0", color.lerp(Color.WHITE, randf() * 0.5))
		c.add_child(l)
		l.visible = false
		var out := pow(randf(), 1.6)   # dense and fast in the middle
		c.parts.append([l, randf() * 0.45, lerpf(23.0, 17.0, out) * randf_range(0.75, 1.1) * (1.0 if low else 0.68), [-1, 1][randi() % 2] * out, randf_range(0.6, 1.5), randf_range(-4, 4)])

func _process(dt: float) -> void:
	age += dt
	if age > LASTS:
		queue_free()
		return
	for p in parts:
		var t: float = age - p[1]
		p[0].visible = t > 0.0
		if t <= 0.0:
			continue
		if randf() < 0.35:
			p[0].text = Ultimates.Garbage.sign_of_noise()
		var up: float = p[2] * t - 9.0 * t * t
		p[0].position = Vector3(p[3] * (0.9 + up * 0.13), up, 0)
		p[0].rotation.z = p[5] * t * 0.4
		p[0].scale = Vector3.ONE * p[4]
		p[0].modulate.a = clampf((LASTS - age) / 0.5, 0, 1)
		p[0].outline_modulate.a = p[0].modulate.a
