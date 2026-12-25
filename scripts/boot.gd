class_name BootLog
extends Control
# The background while Xue is on TTY3: services starting, then a login prompt.

const UNITS := ["Mounted Root File System", "Started Device Manager", "Started Entropy Collector", "Reached target Local File Systems", "Started Journal",
	"Started Clock Sync", "Started Message Bus", "Started Network Setup", "Reached target Network", "Started Cheese Monitor", "Started Tail Balancer",
	"Reached target Multi-User System", "Started Console on tty3"]
var progress := 0.0
var font := SystemFont.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font.font_names = PackedStringArray(["monospace"])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.03))
	var shown := int(progress * UNITS.size())
	for i in shown:
		var y := 138.0 + i * 21
		row("[", 14, y, Color(0.75, 0.75, 0.75))
		row("  OK  ", 24, y, Color(0.35, 0.95, 0.4))
		row("] " + UNITS[i] + ".", 85, y, Color(0.75, 0.75, 0.75))
	if progress >= 1.0:
		row("tty3 login: xue_", 14, 138.0 + (UNITS.size() + 1) * 21, Color.WHITE)

func row(s: String, x: float, y: float, c: Color) -> void:
	draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, c)
