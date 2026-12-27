class_name Rubble
extends Node3D
# What is left of a package: it falls apart into blocks that bounce, lie there and shrink. Only for show.

const LASTS := 1.5

var blocks := []        # [node, speed, spin]
var age := 0.0
var arena: Arena
var side := 0.2

static func make(d: Duel, at: Vector2, tall: float, turn: float, vel: Vector2, color: Color) -> void:
	if not Fx.enabled:
		return
	var r := Rubble.new()
	r.arena = d.arena
	d.add_child(r)
	var high := clampi(roundi(tall / 0.3), 2, 4)
	r.side = tall / high
	var wide := roundi(tall * 1.5 / r.side)
	var mesh := Fx.box(Vector3.ONE * r.side * 0.94)
	for j in high:
		for i in wide:
			var q := Vector2((i - (wide - 1) / 2.0) * r.side, (j - (high - 1) / 2.0) * r.side)
			var b := Fx.part(mesh, Fx.flat(Color(0.93, 0.93, 0.96) if j in [0, high - 1] and (i + j) % 3 == 0 else color.lerp(Color.WHITE, randf() * 0.25)))
			r.add_child(b)
			b.rotation.z = turn
			var place := at + q.rotated(turn)
			b.position = Vector3(place.x, place.y, 0.1)
			var out := (place - at) * 3.2 + vel * 0.22 + Vector2(randf_range(-1, 1), randf_range(0.5, 3.2))
			r.blocks.append([b, Vector3(out.x, out.y, 0.0 if d.home else randf_range(-1.4, 1.8)), Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-9, 9)) * (Vector3(0, 0, 1) if d.home else Vector3.ONE)])

func _process(dt: float) -> void:
	age += dt
	if age > LASTS or not is_instance_valid(arena):
		queue_free()
		return
	for b in blocks:
		var n: Node3D = b[0]
		b[1].y -= 16.0 * dt
		n.position += b[1] * dt
		n.rotation += b[2] * dt
		var low := arena.top_at(n.position.x, n.position.y + 0.3)
		if low != Arena.NONE and b[1].y < 0.0 and n.position.y < low + side / 2 and n.position.y > low - 0.8:
			n.position.y = low + side / 2
			b[1] = Vector3(b[1].x * 0.55, -b[1].y * 0.38 if b[1].y < -1.0 else 0.0, b[1].z * 0.55)
			b[2] *= 0.4
		n.scale = Vector3.ONE * clampf((LASTS - age) / 0.35, 0.01, 1.0)
