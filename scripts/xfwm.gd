class_name Xfwm
# The warning of Xfce's window manager about a program that does not answer, and a small Xfce panel.

const SIZE := Vector2(462, 164)
const PAPER := Color8(53, 53, 53)
const LINE := Color8(26, 26, 26)
const INK := Color(0.93, 0.93, 0.93)

# over: 0 the pointer is on its way, 1 it is on Yes, 2 it clicks.
static func warning(on: Control, at: Vector2, z: float, who: String, way: float, clicks: bool) -> void:
	for n in 4:
		DrKonqi.box(on, Rect2(at + Vector2(0, 2 * z), SIZE * z).grow((2 + n * 2) * z), Color(0, 0, 0, 0.12), Color.TRANSPARENT, 5)
	DrKonqi.box(on, Rect2(at, SIZE * z), PAPER, LINE, 4)
	DrKonqi.box(on, Rect2(at + Vector2(1, 1) * z, Vector2(SIZE.x - 2, 27) * z), Color8(57, 57, 57), Color.TRANSPARENT, 4)
	on.draw_rect(Rect2(at + Vector2(1, 28) * z, Vector2(SIZE.x - 2, 1) * z), LINE)
	# The program's picture and the buttons
	on.draw_rect(Rect2(at + Vector2(6, 7) * z, Vector2(19, 15) * z), Color(0.92, 0.93, 0.95))
	on.draw_rect(Rect2(at + Vector2(6, 7) * z, Vector2(19, 4) * z), Color(0.4, 0.6, 0.85))
	KDialog.say(on, at + Vector2(SIZE.x / 2, 19) * z, "Warning", z, INK, 12.5, true)
	KDialog.lines(on, [Vector2(-4, 2), Vector2(0, -2), Vector2(4, 2)], at + Vector2(424, 15) * z, z, INK, 2.0)
	KDialog.lines(on, [Vector2(-4, -4), Vector2(4, 4)], at + Vector2(446, 15) * z, z, INK, 2.0)
	KDialog.lines(on, [Vector2(-4, 4), Vector2(4, -4)], at + Vector2(446, 15) * z, z, INK, 2.0)
	for n in 2:   # bold: twice, a bit apart
		KDialog.say(on, at + Vector2(40 + n * 0.7, 49) * z, "This window might be busy and is not responding.", z, INK, 15.5)
		KDialog.say(on, at + Vector2(40 + n * 0.7, 68) * z, "Do you want to terminate the application?", z, INK, 15.5)
	KDialog.say(on, at + Vector2(SIZE.x / 2, 96) * z, who, z, INK, 13, true)
	var yes := Rect2(at + Vector2(232, 125) * z, Vector2(225, 34) * z)
	DrKonqi.box(on, Rect2(at + Vector2(5, 125) * z, Vector2(227, 34) * z), PAPER, LINE, 3)
	DrKonqi.box(on, yes, Color8(30, 30, 30) if clicks else Color8(68, 68, 68) if way >= 1.0 else PAPER, LINE, 3)
	KDialog.say(on, at + Vector2(118, 147) * z, "No", z, INK, 13, true)
	KDialog.say(on, at + Vector2(344, 147) * z, "Yes", z, INK, 13, true)
	pointer(on, at + Vector2(lerpf(150, 350, way), lerpf(60, 146, way)) * z, 1.3)

const ARROW := [Vector2(0, 0), Vector2(0, 15), Vector2(3.6, 11.8), Vector2(6, 16.5), Vector2(8.4, 15.4), Vector2(6.2, 10.8), Vector2(11, 10.6)]

static func pointer(on: Control, tip: Vector2, z: float) -> void:
	var arrow := PackedVector2Array()
	for p in ARROW:
		arrow.append(tip + p * z)
	on.draw_colored_polygon(arrow, Color(0.1, 0.1, 0.11))
	arrow.append(arrow[0])
	on.draw_polyline(arrow, Color.WHITE, 1.3 * z, true)

# A panel in the middle of the bottom of the screen. Returns where the window button in it is.
static func panel(on: Control, size: Vector2, up: float, who: String, there: bool) -> Rect2:
	const WIDE := 520.0
	const TALL := 34.0
	var at := Vector2(size.x / 2 - WIDE / 2, size.y - TALL * up)
	on.draw_rect(Rect2(at, Vector2(WIDE, TALL)), Color(0.16, 0.16, 0.17))
	on.draw_rect(Rect2(at, Vector2(WIDE, 1)), Color(0.32, 0.32, 0.34))
	DrKonqi.box(on, Rect2(at + Vector2(5, 5), Vector2(92, 24)), Color(0.24, 0.24, 0.26), Color.TRANSPARENT, 3)
	on.draw_circle(at + Vector2(18, 17), 7, Color(0.15, 0.65, 0.85), true, -1, true)
	KDialog.say(on, at + Vector2(30, 22), "Applications", 1.0, INK, 11)
	var button := Rect2(at + Vector2(106, 5), Vector2(130, 24))
	if there:
		DrKonqi.box(on, button, Color(0.27, 0.27, 0.29), Color(0.4, 0.4, 0.43), 3)
		KDialog.say(on, button.position + Vector2(10, 17), who + " (busy)", 1.0, INK, 11.5)
	KDialog.say(on, at + Vector2(WIDE - 48, 22), Time.get_time_string_from_system().substr(0, 5), 1.0, INK, 12)
	return button
