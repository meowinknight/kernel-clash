class_name DrKonqi
# KDE's crash handler, drawn like the real one. Sizes are those of the real window, times K, without most
# of the empty space in the middle: it has to fit between a head and the health bars.

const K := 0.37
const SIZE := Vector2(1290, 570)
const INK := Color(0.14, 0.15, 0.16)
const PAPER := Color(0.94, 0.945, 0.95)
const EDGE := Color(0.72, 0.73, 0.74)
const BLUE := Color(0.24, 0.68, 0.91)
const FONT := 11
const PATH := [Vector2(925, 370), Vector2(1022, 520)]   # the pointer, from where it waits to the button

static var boxes := {}

static func box(on: Control, r: Rect2, fill: Color, line := Color.TRANSPARENT, round_ := 2) -> void:
	var id := [fill, line, round_]
	if not boxes.has(id):
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = line
		s.set_border_width_all(1 if line.a > 0 else 0)
		s.set_corner_radius_all(round_)
		boxes[id] = s
	on.draw_style_box(boxes[id], r)

static func draw(on: Control, at: Vector2, who: String, done: float, ends := false) -> void:
	var p := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * K
	var r := func(x: float, y: float, w: float, h: float) -> Rect2: return Rect2(at + Vector2(x, y) * K, Vector2(w, h) * K)
	var say := func(x: float, y: float, text: String, color := INK, points := FONT):
		on.draw_string(ThemeDB.fallback_font, p.call(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
	box(on, Rect2(at + Vector2(2, 3), SIZE * K).grow(3), Color(0, 0, 0, 0.3), Color.TRANSPARENT, 5)
	box(on, Rect2(at, SIZE * K), PAPER, Color(0.5, 0.52, 0.54), 3)
	# Title bar
	box(on, r.call(0, 0, SIZE.x, 53), Color(0.31, 0.35, 0.38), Color.TRANSPARENT, 3)
	on.draw_circle(p.call(30, 27), 16 * K, Color.WHITE, true, -1, true)
	for s in [1, -1]:
		on.draw_line(p.call(23, 27 - 7 * s), p.call(37, 27 + 7 * s), INK, 1.2, true)
	for q in [[74, 24, -1], [74, 34, -1], [118, 30, 1]]:   # roll up, minimize
		on.draw_polyline([p.call(q[0] - 9, q[1] - 4 * q[2]), p.call(q[0], q[1] + 4 * q[2]), p.call(q[0] + 9, q[1] - 4 * q[2])], Color.WHITE, 1.2, true)
	say.call(145, 37, who, Color.WHITE, 12)
	# Tabs and the page
	box(on, r.call(26, 130, 1236, 334), Color(0.955, 0.96, 0.965), EDGE)
	box(on, r.call(188, 76, 352, 55), Color(0.79, 0.795, 0.8), EDGE)
	box(on, r.call(26, 74, 164, 60), Color(0.955, 0.96, 0.965), EDGE)
	on.draw_rect(r.call(29, 128, 158, 8), Color(0.955, 0.96, 0.965))
	say.call(50, 114, "General")
	say.call(204, 114, "Developer Information")
	say.call(44, 206, "We are sorry, %s closed unexpectedly." % who)
	say.call(44, 256, "You can help us improve KDE Software by reporting this error.")
	say.call(44, 296, "Learn more about bug reporting.", Color(0.16, 0.5, 0.73))
	var link := ThemeDB.fallback_font.get_string_size("Learn more about bug reporting.", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT).x
	on.draw_line(p.call(44, 303), p.call(44, 303) + Vector2(link, 0), Color(0.16, 0.5, 0.73), 1.0)
	say.call(44, 356, "Note: It is safe to close this dialog if you do not want to report this bug.")
	for shift in [0.0, 0.5]:   # bold
		on.draw_string(ThemeDB.fallback_font, p.call(44, 404) + Vector2(shift, 0), "Details:", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT, INK)
	var now := Time.get_datetime_dict_from_system()
	say.call(44, 444, "Executable: %s PID: 4230 Signal: Segmentation fault (11) Time: %02d/%02d/%02d %02d:%02d:%02d" % [who.to_lower(), now.month, now.day, now.year % 100, now.hour, now.minute, now.second])
	bug(on, p)
	# Buttons
	var over := done > 0.8 and not ends
	for b in [[270, 230, "Report Bug", Color(0.35, 0.36, 0.37)], [512, 180, "Debug", Color(0.25, 0.5, 0.85)], [704, 354, "Restart Application", Color(0.1, 0.6, 0.9)], [1070, 192, "Close", Color(0.85, 0.27, 0.32)]]:
		var restart: bool = b[2] == "Restart Application"
		var last: bool = b[2] == "Close"
		box(on, r.call(b[0], 480, b[1], 62), (BLUE.lightened(0.25) if ends and done > 0.8 else BLUE) if last else (Color(0.8, 0.9, 0.96) if restart and over else Color(0.91, 0.915, 0.92)), BLUE.darkened(0.15) if last or (restart and over) else EDGE)
		on.draw_circle(p.call(b[0] + 32, 511), 13 * K, b[3], true, -1, true)
		say.call(b[0] + 56, 522, b[2], Color.WHITE if last else INK)
	# The pointer
	var way := smoothstep(0.15, 0.85, done)
	var tip: Vector2 = p.call(lerpf(PATH[0].x, 1180.0 if ends else PATH[1].x, way), lerpf(PATH[0].y, PATH[1].y, way))
	var arrow := PackedVector2Array([Vector2(0, 0), Vector2(0, 15), Vector2(3.6, 11.8), Vector2(6, 16.5), Vector2(8.4, 15.4), Vector2(6.2, 10.8), Vector2(11, 10.6)])
	for n in arrow.size():
		arrow[n] += tip
	on.draw_colored_polygon(arrow, Color(0.22, 0.23, 0.24))
	arrow.append(arrow[0])
	on.draw_polyline(arrow, Color.WHITE, 1.2, true)

# The ladybug on a monitor with a heartbeat.
static func bug(on: Control, p: Callable) -> void:
	box(on, Rect2(p.call(1122, 200), Vector2(116, 98) * K), Color(0.86, 0.86, 0.87), Color(0.62, 0.62, 0.63), 3)
	on.draw_rect(Rect2(p.call(1131, 209), Vector2(98, 72) * K), Color(0.12, 0.13, 0.14))
	var beat := PackedVector2Array()
	for q in [[1131, 250], [1144, 250], [1149, 220], [1156, 275], [1161, 250], [1229, 250]]:
		beat.append(p.call(q[0], q[1]))
	on.draw_polyline(beat, Color(0.75, 0.9, 1), 1.2, true)
	for side in [-1, 1]:   # legs
		for n in 3:
			on.draw_line(p.call(1194, 246 + n * 9), p.call(1194 + side * 26, 238 + n * 14), Color(0.6, 0.75, 0.85), 1.0, true)
	on.draw_circle(p.call(1194, 229), 10 * K, Color(0.05, 0.05, 0.05), true, -1, true)
	on.draw_circle(p.call(1194, 253), 19 * K, Color(0.88, 0.1, 0.08), true, -1, true)
	on.draw_line(p.call(1194, 236), p.call(1194, 272), Color(0.05, 0.05, 0.05), 1.0)
	for q in [[1185, 247], [1203, 247], [1187, 261], [1201, 261]]:
		on.draw_circle(p.call(q[0], q[1]), 4 * K, Color(0.05, 0.05, 0.05))
	on.draw_rect(Rect2(p.call(1133, 286), Vector2(16, 5) * K), Color(0.8, 0.15, 0.15))
