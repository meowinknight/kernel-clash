class_name Ui
# Shared look for menus and HUD.

const INK := Color(0.12, 0.12, 0.12)
const GRAY := Color(0.36, 0.36, 0.36)
const LIGHT := Color(0.8, 0.8, 0.8)

# Position is measured from the anchor point: (0.5, 0) is the top centre of the screen.
static func place(parent: Node, c: Control, at: Rect2, anchor := Vector2(0.5, 0)) -> Control:
	parent.add_child(c)
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = at.position.x
	c.offset_top = at.position.y
	c.offset_right = at.end.x
	c.offset_bottom = at.end.y
	return c

static func label(parent: Node, text: String, size: int, at: Rect2, anchor := Vector2(0.5, 0), align := HORIZONTAL_ALIGNMENT_CENTER, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(parent, l, at, anchor)
	return l

static func style(color: Color, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	return s

static func panel(parent: Node, at: Rect2, s: StyleBoxFlat, anchor := Vector2(0.5, 0)) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", s)
	place(parent, p, at, anchor)
	return p
