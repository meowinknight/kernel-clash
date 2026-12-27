class_name Overlay
extends Control
# Things drawn over the fight: popup windows and paint in a player's view.
# Someone playing alone gets them across the whole screen. Two players share the screen, so
# there (and for the CPU) they cover the victim and the space around them.

var duel: Duel
var alone := [false, false]
var blobs := []
var splat: Texture2D = load("res://art/splat.png")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Splats on a loose 4 by 3 grid: [place, size, angle, how far it runs down]. Together they cover the view.
	for i in 12:
		var cell := Vector2((i % 4 + 0.5) / 4.0 - 0.5, (i / 4 + 0.5) / 3.0 - 0.5)
		blobs.append([cell + Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.05, 0.05)), rng.randf_range(0.72, 0.92), rng.randf() * TAU, rng.randf_range(0.03, 0.12)])

func over(f: Fighter, height: float) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	return cam.unproject_position(f.get_parent().to_global(Vector3(f.pos.x, f.pos.y + height, 0))) if cam else Vector2.ZERO

# Wilber's selection: dashes that march around the part of the map that will go.
func draw_selection() -> void:
	var arena := duel.arena
	var cam := get_viewport().get_camera_3d()
	if arena.going < 0 or cam == null:
		return
	var t := arena.third(arena.going)
	t = Vector2(maxf(t.x, arena.span.x), minf(t.y, arena.span.y))
	var open := smoothstep(0.0, 1.0, clampf((arena.crop_in - 60) / 35.0, 0, 1)) * 5.0   # closes in
	var at := []
	for p in [Vector2(t.x - open, 5.2 + open), Vector2(t.y + open, 5.2 + open), Vector2(t.y + open, -1.7 - open), Vector2(t.x - open, -1.7 - open)]:
		at.append(cam.unproject_position(arena.to_global(Vector3(p.x, p.y, 2.5))))
	const DASH := 12.0
	for i in 4:
		var from: Vector2 = at[i]
		var to: Vector2 = at[(i + 1) % 4]
		var long := from.distance_to(to)
		var way := (to - from).normalized()
		draw_line(from, to, Color.BLACK, 4.0)
		var x := fmod(duel.clock * 40.0, DASH * 2) - DASH * 2
		while x < long:
			if x + DASH > 0.0:
				draw_line(from + way * maxf(x, 0.0), from + way * minf(x + DASH, long), Color.WHITE, 4.0)
			x += DASH * 2

func _draw() -> void:
	draw_selection()
	for i in 2:
		var f: Fighter = duel.fighters[i]
		if f.paint > 0:
			draw_paint(f, alone[i])
		if f.crashed > 0:
			draw_crash(f)
		for n in f.locks:
			draw_window(f, n, alone[i], duel.glyphs[i].call("light"), n == f.locks - 1)

func text(s: String, at: Vector2, points: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)

func draw_window(f: Fighter, n: int, whole: bool, button: String, top: bool) -> void:
	var s := Vector2(size.x * 0.5, size.y * 0.52) if whole else Vector2(290, 190)
	var at := Vector2(size.x * (0.02 + n * 0.23), size.y * (0.17 + n * 0.13)) if whole else over(f, 0.9) - s / 2 + Vector2((n - 1) * 46, (n - 1) * 40)
	draw_rect(Rect2(at - Vector2(2, 2), s + Vector2(4, 4)), Ui.INK)
	draw_rect(Rect2(at, s), Ui.LIGHT)
	draw_rect(Rect2(at, Vector2(s.x, 30)), Ui.GRAY)
	text("Window %d" % (n + 1), at + Vector2(10, 22), 18, Color.WHITE)
	text("×", at + Vector2(s.x - 24, 23), 24, Color.WHITE)
	text("Are you still fighting?", at + Vector2(20, 76), 20, Ui.INK)
	if top:
		draw_rect(Rect2(at + Vector2(20, s.y - 60), Vector2(140 + button.length() * 10, 40)), Ui.GRAY)
		text("%s  Close" % button, at + Vector2(38, s.y - 33), 20, Color.WHITE)

# KDE's crash handler, above whoever crashed.
func draw_crash(f: Fighter) -> void:
	var s := DrKonqi.SIZE * DrKonqi.K
	var at := over(f, f.info.height + f.info.hover + 0.1) - Vector2(s.x / 2, s.y)
	at = at.clamp(Vector2(10, 112), size - s - Vector2(10, 10))
	DrKonqi.draw(self, at.round(), f.info.name.capitalize(), 1.0 - f.crashed / float(Ultimates.CRASH_TIME))

func draw_paint(f: Fighter, whole: bool) -> void:
	var c := Color(f.paint_color, clampf(f.paint / 30.0, 0, 1))
	var mid := size / 2 if whole else over(f, 0.9)
	var area := size * Vector2(1.05, 1.05) if whole else Vector2(400, 330)
	var run := 1.0 - f.paint / float(Ultimates.PAINT_TIME)
	for b in blobs:
		var wide: float = b[1] * area.y
		draw_set_transform(mid + b[0] * area + Vector2(0, b[3] * area.y * run), b[2])
		draw_texture_rect(splat, Rect2(-wide / 2, -wide / 2, wide, wide), false, c)
	draw_set_transform(Vector2.ZERO)
