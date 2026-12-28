class_name KDialog
# Windows of KDE, drawn like the real ones: KDialog's question for the popups, and KWallet's password.
# Sizes are those of the real windows; the scale is up to whoever draws them.

const SIZE := Vector2(412, 153)
const WALLET := Vector2(400, 196)
const INK := Color(0.14, 0.15, 0.16)
const PAPER := Color(0.937, 0.941, 0.945)
const BLUE := Color(0.24, 0.68, 0.91)
const LINE := Color(0.73, 0.74, 0.75)
const ASKS := ["Are you sure you want to delete all that hard work?", "Are you sure you want to keep fighting?", "Do you really want to close this dialog?"]

static func say(on: Control, at: Vector2, text: String, z: float, color := INK, points := 13.0, middle := false) -> void:
	var font := ThemeDB.fallback_font
	var size := roundi(points * z)
	if middle:
		at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func lines(on: Control, points: Array, at: Vector2, z: float, color: Color, wide := 1.4) -> void:
	var out := PackedVector2Array()
	for p in points:
		out.append(at + p * z)
	on.draw_polyline(out, color, wide * z, true)

static func shell(on: Control, at: Vector2, size: Vector2, z: float, title: String, dark: bool) -> void:
	for n in 4:
		DrKonqi.box(on, Rect2(at + Vector2(0, 2 * z), size * z).grow((2 + n * 2) * z), Color(0, 0, 0, 0.09), Color.TRANSPARENT, 6)
	DrKonqi.box(on, Rect2(at, size * z), PAPER, Color(0.45, 0.47, 0.49), 3)
	var bar := Color(0.278, 0.314, 0.341) if dark else Color(0.87, 0.878, 0.886)
	var ink := Color(0.96, 0.97, 0.97) if dark else INK
	DrKonqi.box(on, Rect2(at, Vector2(size.x, 28) * z), bar, Color.TRANSPARENT, 3)
	on.draw_rect(Rect2(at + Vector2(0, 14) * z, Vector2(size.x, 14) * z), bar.darkened(0.12) if dark else bar)
	on.draw_rect(Rect2(at + Vector2(0, 27) * z, Vector2(size.x, 1) * z), bar.darkened(0.35) if dark else LINE)
	say(on, at + Vector2(size.x / 2, 19) * z, title, z, ink, 13, true)
	# The program's picture, the pin, and the buttons
	DrKonqi.box(on, Rect2(at + Vector2(7, 7) * z, Vector2(16, 14) * z), Color.WHITE, Color(0.3, 0.33, 0.35), 1)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(12, 10) * z, at + Vector2(19, 14) * z, at + Vector2(12, 18) * z]), Color(0.3, 0.72, 0.3))
	lines(on, [Vector2(-4, 4), Vector2(0, 0)], at + Vector2(39, 14) * z, z, ink)
	lines(on, [Vector2(-3, -2), Vector2(2, 3), Vector2(1, -1), Vector2(4, -3), Vector2(3, -4), Vector2(0, -2), Vector2(-3, -2)], at + Vector2(40, 13) * z, z, ink)
	var right := at + Vector2(size.x, 14) * z
	if dark:
		say(on, right + Vector2(-66, 5) * z, "?", z, ink, 15)
	lines(on, [Vector2(-5, -2.5), Vector2(0, 2.5), Vector2(5, -2.5)], right + Vector2(-37, 0) * z, z, ink)
	on.draw_circle(right + Vector2(-14, 0) * z, 8 * z, ink if dark else Color(0.85, 0.27, 0.32), true, -1, true)
	for s in [1, -1]:
		lines(on, [Vector2(-3, -3 * s), Vector2(3, 3 * s)], right + Vector2(-14, 0) * z, z, bar if dark else Color.WHITE)

static func button(on: Control, r: Rect2, at: Vector2, z: float, text: String, main: bool, stop: bool) -> void:
	r = Rect2(at + r.position * z, r.size * z)
	DrKonqi.box(on, Rect2(r.position + Vector2(0, z), r.size), Color(0, 0, 0, 0.15), Color.TRANSPARENT, 3)
	DrKonqi.box(on, r, BLUE if main else Color(0.95, 0.955, 0.96), BLUE.darkened(0.2) if main else LINE, 3)
	var ink := Color.WHITE if main else INK
	var c := r.position + Vector2(16 * z, r.size.y / 2)
	if stop:
		on.draw_arc(c, 5 * z, 0, TAU, 20, ink, 1.3 * z, true)
		lines(on, [Vector2(-3.4, -3.4), Vector2(3.4, 3.4)], c, z, ink)
	else:
		lines(on, [Vector2(-2, -4), Vector2(2, 0), Vector2(-2, 4)], c, z, ink)
	say(on, r.position + Vector2(28 * z, r.size.y / 2 + 5 * z), text, z, ink)

# One of Konqi's popups. key: what closes it, or "" while another one is on top.
static func ask(on: Control, at: Vector2, z: float, n: int, key: String) -> void:
	shell(on, at, SIZE, z, ["Example ContinueCancel dialog — KDialog", "Question — KDialog", "Warning — KDialog"][n % 3], true)
	# The speech bubble with the warning sign
	var o := at + Vector2(16, 45) * z
	on.draw_colored_polygon(PackedVector2Array([o, o + Vector2(52, 0) * z, o + Vector2(52, 38) * z, o + Vector2(24, 38) * z, o + Vector2(12, 52) * z, o + Vector2(12, 38) * z, o + Vector2(0, 38) * z]), Color(0.965, 0.69, 0.2))
	on.draw_colored_polygon(PackedVector2Array([o + Vector2(38, 8) * z, o + Vector2(52, 22) * z, o + Vector2(52, 38) * z, o + Vector2(24, 38) * z, o + Vector2(15, 29) * z]), Color(0.91, 0.62, 0.13))
	lines(on, [Vector2(26, 7), Vector2(37, 29), Vector2(15, 29), Vector2(26, 7)], o, z, Color(1, 0.95, 0.8), 1.6)
	lines(on, [Vector2(26, 14), Vector2(26, 21)], o, z, Color(1, 0.95, 0.8), 2.0)
	on.draw_circle(o + Vector2(26, 25) * z, 1.3 * z, Color(1, 0.95, 0.8), true, -1, true)
	say(on, at + Vector2(82, 76) * z, ASKS[n % 3], z, INK, 12.5)
	var wide := 92.0 + (0 if key == "" else 14 + key.length() * 9)
	button(on, Rect2(SIZE.x - 100 - wide, 111, wide, 31), at, z, "Continue" + ("" if key == "" else "  [%s]" % key), true, false)
	button(on, Rect2(SIZE.x - 92, 111, 82, 31), at, z, "Cancel", false, true)

# The empty window of KWallet, with its lock.
static func wallet_shell(on: Control, at: Vector2, z: float) -> void:
	shell(on, at, WALLET, z, "Unlock Wallet", false)
	var c := at + Vector2(41, 66) * z
	on.draw_circle(c, 25 * z, Color(0.3, 0.31, 0.32), true, -1, true)
	on.draw_arc(c + Vector2(0, -3) * z, 7 * z, PI, TAU, 16, Color.WHITE, 3 * z, true)
	DrKonqi.box(on, Rect2(c + Vector2(-10, -3) * z, Vector2(20, 14) * z), Color.WHITE, Color.TRANSPARENT, 2)
	button(on, Rect2(214, 151, 78, 32), at, z, "OK", true, false)
	button(on, Rect2(302, 151, 86, 32), at, z, "Cancel", false, true)

# KWallet as long as nobody wants anything from it: which buttons are locked, and for how long.
static func wallet_waits(on: Control, at: Vector2, z: float, locked: Array, seconds: int) -> void:
	wallet_shell(on, at, z)
	say(on, at + Vector2(78, 60) * z, "Locked for %d more second%s, or until unlocked:" % [seconds, "" if seconds == 1 else "s"], z)
	for i in locked.size():
		var r := Rect2(at + Vector2(78 + i * 76, 72) * z, Vector2(68, 24) * z)
		DrKonqi.box(on, r, locked[i][1].darkened(0.25), Color.TRANSPARENT, 4)
		say(on, r.get_center() + Vector2(0, 5) * z, locked[i][0], z, Color.WHITE, 15 if locked[i][0].length() < 6 else 11, true)
	say(on, at + Vector2(12, 128) * z, "Password:", z, Color(0.6, 0.61, 0.62))
	DrKonqi.box(on, Rect2(at + Vector2(78, 108) * z, Vector2(310, 30) * z), Color(0.96, 0.965, 0.97), LINE, 3)

# KWallet wants its password: keys = [name, color, done] for each.
static func wallet(on: Control, at: Vector2, z: float, what: String, keys: Array, wrong: bool) -> void:
	wallet_shell(on, at, z)
	say(on, at + Vector2(78, 60) * z, "Authentication is needed to unlock", z)
	say(on, at + Vector2(78, 79) * z, "the wallet \"%s\"." % what, z)
	say(on, at + Vector2(12, 122) * z, "Password:", z)
	var edge := Color(0.85, 0.27, 0.32) if wrong else BLUE
	DrKonqi.box(on, Rect2(at + Vector2(78, 100) * z, Vector2(310, 34) * z), Color.WHITE, edge, 3)
	var next := keys.find_custom(func(k): return not k[2])
	for i in keys.size():
		var p := at + Vector2(92 + i * 74, 117) * z
		if keys[i][2]:
			on.draw_circle(p + Vector2(14, 0) * z, 5 * z, INK, true, -1, true)
		else:
			var r := Rect2(p - Vector2(4, 13) * z, Vector2(66, 26) * z)
			DrKonqi.box(on, r, keys[i][1].darkened(0.25) if i == next else Color(0.86, 0.87, 0.88), Color.TRANSPARENT, 4)
			say(on, r.get_center() + Vector2(0, 6) * z, keys[i][0], z, Color.WHITE if i == next else Color(0.4, 0.42, 0.44), 16 if keys[i][0].length() < 6 else 11, true)
	on.draw_arc(at + Vector2(370, 117) * z, 6 * z, 0, TAU, 20, INK, 1.3 * z, true)   # the eye
	on.draw_circle(at + Vector2(370, 117) * z, 2.3 * z, INK, true, -1, true)

# Krita, after a crash. done: how far the pointer is on its way to Discard.
static func autosave(on: Control, at: Vector2, z: float, done: float) -> void:
	shell(on, at, SIZE, z, "Krita", false)
	on.draw_circle(at + Vector2(42, 72) * z, 24 * z, BLUE, true, -1, true)
	say(on, at + Vector2(42, 82) * z, "?", z, Color.WHITE, 28, true)
	say(on, at + Vector2(80, 66) * z, "An autosaved file exists for this document.", z, INK, 12.5)
	say(on, at + Vector2(80, 86) * z, "Do you want to open the autosaved file instead?", z, INK, 12.5)
	button(on, Rect2(SIZE.x - 196, 111, 88, 31), at, z, "Open", done < 0.8, false)
	button(on, Rect2(SIZE.x - 98, 111, 88, 31), at, z, "Discard", done >= 0.8, true)
	var way := smoothstep(0.1, 0.85, done)
	var tip := at + Vector2(lerpf(230, 360, way), lerpf(95, 130, way)) * z
	var arrow := PackedVector2Array()
	for p in [Vector2(0, 0), Vector2(0, 15), Vector2(3.6, 11.8), Vector2(6, 16.5), Vector2(8.4, 15.4), Vector2(6.2, 10.8), Vector2(11, 10.6)]:
		arrow.append(tip + p)
	on.draw_colored_polygon(arrow, Color(0.12, 0.13, 0.14))
	arrow.append(arrow[0])
	on.draw_polyline(arrow, Color.WHITE, 1.2, true)
