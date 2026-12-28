class_name Ddb
# OpenBSD's kernel debugger, which is what is left of Puffy: white on blue, and somebody types.

const BLUE := Color8(0, 0, 170)
const TEXT := ["panic: puffy: out of air", "Stopped at      db_enter+0x14:  popq    %rbp",
	"    TID    PID    UID     PRFLAGS     PFLAGS  CPU  COMMAND", "* 31337  13370      0     0x14000      0x200    0  puffy",
	"db_enter() at db_enter+0x14", "panic(ffffffff8206e8a5) at panic+0xc3", "puffy_deflate(0,ffff8000000d1000) at puffy_deflate+0x1f2", "end trace frame: 0x0, count: 11",
	"https://www.openbsd.org/ddb.html describes the minimum info required in bug", "reports.  Insufficient info makes it difficult to find and fix bugs."]
const TYPES := "boot reboot"
static var font: SystemFont

# And Linux: what the console says when init dies. He is process 1.
const PANIC := ["Kernel panic - not syncing: Attempted to kill init! exitcode=0x0000000b", "CPU: 0 PID: 1 Comm: tux Not tainted 6.18.0 #1", "Call Trace:", " <TASK>",
	" dump_stack_lvl+0x5d/0x80", " panic+0x118/0x2ec", " do_exit.cold+0x14/0x14", " get_signal+0x8a1/0x8c0", " entry_SYSCALL_64_after_hwframe+0x76/0x7e", " </TASK>",
	"---[ end Kernel panic - not syncing: Attempted to kill init! ]---"]

static func mono() -> Font:
	if font == null:
		font = SystemFont.new()
		font.font_names = PackedStringArray(["monospace"])
	return font

# age, ends: as below. The penguins on top are one for each processor, like when it boots.
static func panic(on: Control, size: Vector2, age: int, blink: int, ends: bool, face: Texture2D) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var tall := roundi(size.y / 34.0)
	var y := 6.0 if ends else size.y * 0.17   # below the bars, if they are there
	if face:
		for n in 4:
			on.draw_texture_rect(face, Rect2(tall * 0.6 + n * tall * 3.3, y, tall * 3.2, tall * 3.2), false)
	y += tall * 4.5
	for n in mini(age / 2, PANIC.size()):
		var stamp := "[%5d.%06d] " % [142, 133700 + n * 37]
		on.draw_string(mono(), Vector2(tall * 0.6, y), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(0.35, 0.8, 0.35))
		var x: float = tall * 0.6 + mono().get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
		on.draw_string(mono(), Vector2(x, y), PANIC[n], HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(1, 0.4, 0.35) if n in [0, PANIC.size() - 1] else Color(0.85, 0.85, 0.85))
		y += tall * 1.25
	var since := age - PANIC.size() * 2 - 4
	if since >= 0 and not ends:
		on.draw_string(mono(), Vector2(tall * 0.6, y), "Rebooting in 3 seconds.." + ".".repeat(clampi(since / 14, 0, 5)), HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color.WHITE)
	# The lights of the keyboard blink in a panic
	var lit := (blink / 20) % 2 == 0
	for n in 3:
		var at := size - Vector2(tall * (3.0 + (2 - n) * 5.2), tall * 1.6)
		on.draw_circle(at - Vector2(0, tall * 1.3), tall * 0.32, Color(0.3, 1, 0.4) if lit and n > 0 else Color(0.12, 0.25, 0.14), true, -1, true)
		KDialog.say(on, at, ["Num", "Caps Lock", "Scroll"][n], 1.0, Color(0.6, 0.6, 0.6), 13, true)

# age: frames since it came up. ends: nobody reboots any more, so it stays, with room for the menu below.
static func draw(on: Control, size: Vector2, age: int, blink: int, ends: bool) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, size), BLUE)
	var tall := roundi(size.y / 27.0)
	mono()
	var at := Vector2(tall * 0.8, tall * (1.6 if ends else 7.0))   # below the bars, if they are there
	for n in mini(age / 2, TEXT.size()):
		on.draw_string(font, at, TEXT[n], HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color.WHITE)
		at.y += tall * 1.3
	var since := age - TEXT.size() * 2 - 6
	if since < 0:
		return
	var done := clampi((since - 26) / 4, 0, TYPES.length()) if not ends else 0
	var line := "ddb{0}> " + TYPES.left(done)
	on.draw_string(font, at, line + ("█" if (blink / 14) % 2 == 0 or done > 0 and done < TYPES.length() else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color.WHITE)
	if not ends and since > 26 + TYPES.length() * 4 + 14:
		on.draw_string(font, at + Vector2(0, tall * 1.3), "rebooting...", HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color.WHITE)

# What a foe under the pledge may still do.
static func pledge(on: Control, to: Vector2, left: float, broke: String, hot: bool) -> void:
	const ROWS := [["walk", true], ["block", true], ["light", true], ["jump", false], ["dash", false], ["heavy", false], ["special", false]]
	const SIZE := Vector2(206, 74)
	const Z := 1.35
	var at := Vector2.ZERO
	on.draw_set_transform((to - Vector2(SIZE.x / 2, SIZE.y) * Z).round(), 0.0, Vector2(Z, Z))
	DrKonqi.box(on, Rect2(at, SIZE), Color(0.05, 0.05, 0.07, 0.86), Color(1, 0.3, 0.25) if hot else Color(1, 0.9, 0.2), 4)
	KDialog.say(on, at + Vector2(10, 19), "pledge(\"stdio\", NULL)", 1.0, Color(1, 0.9, 0.2), 13)
	var x := 10.0
	var y := 38.0
	for n in ROWS.size():
		if n == 3:
			x = 10.0
			y = 56.0
		var ok: bool = ROWS[n][1]
		var word: String = ("+" if ok else "−") + ROWS[n][0]
		var c := Color(0.5, 1, 0.5) if ok else Color(1, 0.45, 0.4)
		if hot and (broke == word.substr(1) or broke == "normal" and word.substr(1) == "special"):
			c = Color.WHITE
		KDialog.say(on, at + Vector2(x, y), word, 1.0, c, 12)
		x += ThemeDB.fallback_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 9
	on.draw_rect(Rect2(at + Vector2(10, 64), Vector2((SIZE.x - 20) * left, 3)), Color(1, 0.9, 0.2))
	on.draw_set_transform(Vector2.ZERO)
