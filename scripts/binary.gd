class_name Binary
extends Node3D
# What Konqi is made of. When he is knocked out he crashes: small strips of green zeros and ones leave him
# and fly up. Only for show.

const COUNT := 46
const LASTS := 2.6        # seconds
const GREEN := Color(0.25, 1, 0.4)

var strips := []          # [label, start, speed]
var age := 0.0

static func digits(n: int) -> String:
	var out := []
	for i in n:
		out.append(str(randi() % 2))
	return "\n".join(out)

static func make(parent: Node, at: Vector2, tall: float) -> void:
	if not Fx.enabled:
		return
	var b := Binary.new()
	parent.add_child(b)
	b.position = Vector3(at.x, at.y, 0.15)
	for i in COUNT:
		var l := Label3D.new()
		l.text = digits(randi_range(3, 8))
		l.font_size = 48
		l.outline_size = 10
		l.pixel_size = randf_range(0.0024, 0.0042)
		l.line_spacing = -14
		l.shaded = false
		l.modulate = GREEN.lerp(Color.WHITE, 0.55 if randf() < 0.15 else randf() * 0.2)
		l.outline_modulate = GREEN.darkened(0.8)
		var y := randf() * tall
		l.position = Vector3(randf_range(-0.55, 0.55) * (1.0 - 0.3 * y / tall), y, randf_range(-0.3, 0.3))
		l.visible = false
		b.add_child(l)
		b.strips.append([l, 0.05 + randf() * 0.35 + (1.0 - y / tall) * 0.55, randf_range(1.2, 3.2)])   # from the head down

func _process(dt: float) -> void:
	age += dt
	if age > LASTS:
		queue_free()
		return
	for s in strips:
		var t: float = age - s[1]
		s[0].visible = t > 0.0
		if t <= 0.0:
			continue
		if randf() < 0.2:
			s[0].text = digits(s[0].text.length() / 2 + 1)
		s[0].position.y += (s[2] + t * 5.0) * dt
		s[0].modulate.a = clampf(t * 8.0, 0, 1) * clampf((1.5 - t) / 0.6, 0, 1)
		s[0].outline_modulate.a = s[0].modulate.a
