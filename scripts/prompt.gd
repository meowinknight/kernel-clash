class_name Prompt
# The small boxes over the fighters: a terminal with one command, and a bar made of text.
#   $ &mut tux.pogo
#   [#######---]

const SIZE := 17
const PAD := 9.0
const LINE := 21.0
const HIGH := LINE * 2 + 8.0    # of the whole box
const CELLS := 10
const LONGEST := 26             # characters, more are cut off
const DARK := Color(0.05, 0.05, 0.07, 0.92)
const GRAY := Color(0.45, 0.46, 0.5)
const WHITE := Color(0.95, 0.95, 0.95)
const RED := Color(1, 0.36, 0.32)
static var font: SystemFont

static func bold() -> Font:
	if font == null:
		font = SystemFont.new()
		font.font_names = PackedStringArray(["monospace"])
		font.font_weight = 700
	return font

static func wide(text: String) -> float:
	return bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x

static func cells(full: float) -> String:
	var n := clampi(ceili(full * CELLS - 0.01), 0, CELLS)
	return "#".repeat(n) + "-".repeat(CELLS - n)

# top: where the middle of its lower edge is. bar: what is between the brackets. words: the colour of the command.
static func draw(on: Control, top: Vector2, text: String, bar: String, color: Color, words := WHITE, shake := 0.0) -> void:
	if text.length() > LONGEST:
		text = text.left(LONGEST - 1) + "~"
	var s := Vector2(maxf(wide("$ " + text), wide("[" + bar + "]")) + PAD * 2, HIGH)
	var at := (top - Vector2(s.x / 2, s.y)).clamp(Vector2(8, 118), on.size - s - Vector2(8, 8)).round()
	at.x += shake
	on.draw_rect(Rect2(at, s), DARK)
	var put := func(x: float, row: int, what: String, c: Color): on.draw_string(bold(), at + Vector2(PAD + x, LINE * row - 2), what, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, c)
	put.call(0.0, 1, "$", GRAY)
	put.call(wide("$ "), 1, text, words)
	put.call(0.0, 2, "[" + bar + "]", color.lightened(0.2))

# For what runs out: blinks when it is nearly over.
static func timer(on: Control, top: Vector2, text: String, left: float, color: Color, blink: float, words := WHITE, shake := 0.0) -> void:
	draw(on, top, text, cells(left), GRAY if left < 0.2 and int(blink * 8) % 2 == 0 else color, words, shake)

# A bigger one: a command and what it says, row by row, [text, colour]. top: the middle of its upper edge.
static func log(on: Control, top: Vector2, rows: Array, shown: int, cursor: bool) -> void:
	var long := 0.0
	for r in rows:
		long = maxf(long, wide(r[0]))
	var s := Vector2(long + PAD * 2 + wide("$ "), LINE * (rows.size() + 1) + 8)
	var at := (top - Vector2(s.x / 2, 0)).clamp(Vector2(10, 330), on.size - s - Vector2(10, 10)).round()
	on.draw_rect(Rect2(at, s), DARK)
	var put := func(x: float, row: int, what: String, c: Color): on.draw_string(bold(), at + Vector2(PAD + x, LINE * (row + 1) - 2), what, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, c)
	put.call(0.0, 0, "$", GRAY)
	for n in mini(shown, rows.size()):
		put.call(wide("$ ") if n == 0 else 0.0, n, rows[n][0], rows[n][1])
	if shown > rows.size():
		put.call(0.0, rows.size(), "$", GRAY)
		if cursor:
			put.call(wide("$ "), rows.size(), "_", WHITE)
