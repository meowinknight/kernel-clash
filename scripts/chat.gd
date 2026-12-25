class_name Chat
extends VBoxContainer
# Shows the last chat lines from the bottom up. They fade, unless someone is typing.

const SHOWN := 6
const STAY := 9000       # ms
const COLORS := [Color(0.45, 0.8, 1), Color(1, 0.6, 0.55), Color(0.75, 0.75, 0.75)]   # player 1, player 2, the game

var lines := []          # shared with Online: {"who": 0, 1 or 2, "text", "time"}
var drawn := -1
var awake := false

func setup(the_lines: Array, left: float, bottom: float, anchor: float) -> void:
	lines = the_lines
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_theme_constant_override("separation", 2)
	anchor_left = anchor
	anchor_right = anchor
	anchor_top = 1
	anchor_bottom = 1
	offset_left = left
	offset_right = left + Typing.WIDE
	raise(bottom)

func raise(bottom: float) -> void:
	offset_bottom = -bottom
	offset_top = -bottom

func refresh() -> void:
	var newest: int = lines.back().id if not lines.is_empty() else 0
	if newest != drawn:
		drawn = newest
		for c in get_children():
			remove_child(c)
			c.queue_free()
		for m in lines.slice(-SHOWN):
			var l := Label.new()
			l.text = m.text
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = Typing.WIDE
			l.add_theme_font_size_override("font_size", 19)
			l.add_theme_color_override("font_color", COLORS[m.who])
			var s := Ui.style(Color(Ui.INK, 0.65))
			s.content_margin_left = 8
			s.content_margin_right = 8
			l.add_theme_stylebox_override("normal", s)
			l.set_meta("time", m.time)
			add_child(l)
	for l in get_children():
		l.modulate.a = 1.0 if awake else clampf((STAY - (Time.get_ticks_msec() - l.get_meta("time"))) / 800.0, 0.0, 1.0)

# Text from someone else: no control or invisible characters, nothing that changes the
# direction of the text around it, and no piles of accents.
static func clean(s: String, most: int) -> String:
	var out := ""
	for i in mini(s.length(), most * 4):
		var c := s.unicode_at(i)
		if c < 32 or (c >= 0x7F and c < 0xA0) or c == 0xAD or (c >= 0x300 and c < 0x370) or c == 0x61C or (c >= 0x200B and c < 0x2010) or (c >= 0x2028 and c < 0x202F) \
				or (c >= 0x2060 and c < 0x2070) or (c >= 0xD800 and c < 0xF900) or c == 0xFEFF or (c >= 0xFFF0 and c <= 0xFFFF) or c >= 0xE0000:
			continue
		out += char(c)
		if out.length() == most:
			break
	return out.strip_edges()
