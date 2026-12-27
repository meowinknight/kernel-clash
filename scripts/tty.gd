class_name Tty
extends Control
# The background of the maps with a terminal: an endless log, made up as it goes, or a fixed
# screen of text when the map has one. Lines from the match appear at the height where the platform ends, then scroll up with the rest.

const ROW := 22.0
const SPEED := 20.0          # pixels per second
const HORIZON := 400.0       # where event lines come in
const DIM := Color(0.36, 0.38, 0.36)
const WORDS := ["alloc", "buffer", "cache", "core", "debug", "event", "file", "graph", "hash", "index", "input", "list", "main", "node",
	"output", "parse", "queue", "read", "socket", "string", "table", "thread", "token", "tree", "util", "write"]

var arena: Arena
var lines := []              # [text, colour]; lines[0] is the top row
var scroll := 0.0
var mono := SystemFont.new()
var rng := RandomNumberGenerator.new()
var flash := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mono.font_names = PackedStringArray(["monospace"])
	rng.randomize()

static func word(rng: RandomNumberGenerator) -> String:
	var w: String = WORDS[rng.randi() % WORDS.size()]
	return w if rng.randf() < 0.4 else w + "_" + WORDS[rng.randi() % WORDS.size()]

func filler() -> Array:
	var own := arena.filler(rng) if arena else []
	return own if not own.is_empty() else [compiling(), DIM]

func compiling() -> String:
	var w := word(rng)
	match rng.randi() % 9:
		0, 1: return "x86_64-pc-linux-gnu-gcc -O2 -pipe -march=native -fPIC -Iinclude -c src/%s.c -o src/%s.o" % [w, w]
		2: return "x86_64-pc-linux-gnu-g++ -O2 -pipe -march=native -std=c++20 -c lib/%s.cc -o lib/%s.o" % [w, w]
		3: return "  CC      lib/%s.o" % w
		4: return "  AR      lib/lib%s.a" % w
		5: return "checking for %s.h... %s" % [w, "yes" if rng.randf() < 0.8 else "no"]
		6: return "make[%d]: Entering directory 'work/src/%s'" % [rng.randi_range(1, 4), w]
		7: return "src/%s.c:%d: warning: unused variable '%s'" % [w, rng.randi_range(10, 2400), WORDS[rng.randi() % WORDS.size()]]
	return "  LD      %s" % w

func add_event(text: String, color: Color) -> void:
	lines[int((HORIZON + scroll) / ROW)] = [text, color]
	if color == Arena.RED:
		flash = 1.0

func advance(dt: float) -> void:
	while lines.size() < size.y / ROW + 2:
		lines.append(filler())
	scroll += SPEED * dt
	while scroll >= ROW:
		scroll -= ROW
		lines.pop_front()
		lines.append(filler())
		var row := int(HORIZON / ROW)
		var news := arena.busy_line(rng) if arena else []
		if not news.is_empty() and lines[row][1] == DIM:
			lines[row] = news
	flash = move_toward(flash, 0.0, dt * 1.6)
	queue_redraw()

func _draw() -> void:
	var font: Font = Fx.comic_font if arena and arena.paper else mono
	texture_filter = TEXTURE_FILTER_PARENT_NODE
	if arena and arena.paint(self):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.05).lerp(Color(0.5, 0.04, 0.03), flash))
	if arena and not arena.screen.is_empty():   # starts below the health bars
		for i in arena.screen.size():
			draw_string(font, Vector2(14, 140 + i * 24), arena.screen[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, arena.screen[i][1])
		return
	for i in lines.size():
		draw_string(font, Vector2(14, i * ROW - scroll + 16), lines[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, lines[i][1])
