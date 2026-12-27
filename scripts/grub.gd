class_name Grub
extends Arena
# GRUB: the platforms are boot entries, each one a real map. Every hit moves the highlight, and when the
# countdown ends the highlighted map boots under everyone's feet. After a while it reboots into the menu.
# The background is the screen of a real GRUB 2: its texts, colours and font.

signal song(id)

const TIMEOUT := 480      # countdown in the menu
const BOOT := 150         # from there until the map is there
const KERNEL := 66        # when GRUB is done and the kernel starts to talk
const STAY := 1320        # how long the map runs
const DOWN := 120         # warning before it reboots
const HELLO := 26         # "Welcome to GRUB!"
const WIDE := 5.8
const LIGHT := Color(0.667, 0.667, 0.667)   # light-gray on black, the default
const UNITS := ["Network Manager", "Login Service", "D-Bus System Message Bus", "Journal Service", "Penguin Feeder", "User Manager for UID 1000", "Session 1 of User root", "Time Synchronization"]
const LOG := ["Linux version 6.18.68-clash (root@kernel-clash) #1 SMP PREEMPT_DYNAMIC", "Command line: BOOT_IMAGE=/boot/vmlinuz-6.18.68-clash root=LABEL=%s ro",
	"BIOS-provided physical RAM map:", "BIOS-e820: [mem 0x0000000000000000-0x000000000009fbff] usable", "BIOS-e820: [mem 0x0000000000100000-0x000000007ffdffff] usable",
	"NX (Execute Disable) protection: active", "DMI: Kernel Clash/Stage, BIOS 0.4", "tsc: Detected 3600.000 MHz processor", "Zone ranges:", "Kernel command line: root=LABEL=%s ro",
	"Dentry cache hash table entries: 1048576", "Calibrating delay loop (skipped)... 7200.00 BogoMIPS", "smp: Bringing up secondary CPUs ...", "smp: Brought up 1 node, 2 fighters",
	"PCI: Using configuration type 1 for base access", "clocksource: Switched to clocksource tsc", "Unpacking initramfs...", "Freeing initrd memory: 24576K",
	"input: Fists as /devices/platform/i8042/serio0/input/input0", "EXT4-fs (sda2): mounted filesystem, label %s", "Run /init as init process"]

var state := "menu"       # menu, boot, inside
var frame := 0
var menu := []            # its own floors: the island, then the entries
var names := ["", "", ""]
var chosen := 0
var last := ""
var inner: Arena          # the map that is running
var font: Font = load("res://art/grub.fnt")

func has_log() -> bool: return true

func build() -> void:
	keep_middle = true   # it can boot Dependency hell
	add_floor("land", -WIDE, WIDE, 0.0)
	for at in [[-5.3, 1.9], [-1.6, 3.5], [2.1, 1.9]]:
		add_floor("thin", at[0], at[0] + 3.2, at[1], 0.4, 3.0, "* Dependency hell  10")
	menu = floors

func reset() -> void:
	unload()
	last = ""
	open_menu()

func unload() -> void:
	if inner:
		inner.queue_free()
		inner = null
	floors = menu
	view = 10.0

func open_menu() -> void:
	state = "menu"
	frame = 0
	chosen = 0
	var all := Maps.NAMES.filter(func(m): return m != "GRUB" and m != last)
	for i in 3:
		names[i] = all.pop_at(rng.randi() % all.size())
	song.emit(Maps.SONGS["GRUB"])

func tick(duel) -> void:
	frame += 1
	match state:
		"menu":
			if frame >= TIMEOUT:
				state = "boot"
				frame = 0
				duel.sound.emit("bell")
		"boot":
			if frame >= BOOT and calm(duel):
				load_map(names[chosen])
				move_in(duel)
		"inside":
			if frame < STAY + DOWN or not calm(duel):
				inner.tick(duel)
				if frame == STAY:
					duel.sound.emit("bell")
			else:
				last = names[chosen]
				unload()
				open_menu()
				move_in(duel)
	screen = inner.screen if inner else []

# Nobody is in the middle of an ultimate that remembers places.
func calm(duel) -> bool:
	return duel.fighters.all(func(f): return f.state != "ult" and f.depth == 0.0)

func load_map(map: String) -> void:
	state = "inside"
	frame = 0
	inner = Maps.make(map)
	inner.rng.seed = rng.randi()
	inner.line.connect(func(text, color): line.emit(text, color))
	add_child(inner)
	inner.prepare()
	inner.gone = gone   # the same list
	inner.span = span
	if inner is Panic:   # there is not much time
		inner.wait = 480
	elif inner is Depends:
		inner.yank = 420
	floors = inner.floors
	view = inner.view
	screen = inner.screen
	song.emit(Maps.SONGS[map])

func struck(victim: Fighter, damage: int) -> void:
	if inner:
		inner.struck(victim, damage)
	elif state == "menu":
		chosen = (chosen + 1) % 3   # down, like the arrow key

# The background: a screen of 80 columns or more, below the health bars.
func paint(on: Control) -> bool:
	if state == "inside" and frame < STAY:
		return false
	on.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	on.draw_rect(Rect2(Vector2.ZERO, on.size), Color.BLACK)
	if state == "inside":
		var rows := ["Broadcast message from root@kernel-clash on tty1:", "", "The system will reboot in %ds!" % maxi(ceili((STAY + DOWN - frame) / 60.0), 0)]
		if frame > STAY + 50:
			rows += ["", "[  OK  ] Stopped target Multi-User System.", "[  OK  ] Reached target System Reboot."]
		if frame > STAY + 90:
			rows.append("[   %.6f] reboot: Restarting system" % (frame / 60.0))
		write(on, rows, 0)
	elif state == "boot" and frame < KERNEL:
		var rows := ["  Booting `%s'" % names[chosen], ""]
		if frame > 14:
			rows.append("Loading Linux 6.18.68-clash ...")
		if frame > 40:
			rows.append("Loading initial ramdisk ...")
		write(on, rows, 0)
	elif state == "boot":
		var rows := []
		for n in mini((frame - KERNEL) / 4 + 1, LOG.size()):
			var text: String = LOG[n]
			rows.append("[    %.6f] %s" % [maxf(n - 7, 0) * 0.137204, text % names[chosen].replace(" ", "_") if "%s" in text else text])
		var fit := int((on.size.y - 124) / 32)
		write(on, rows.slice(maxi(rows.size() - fit, 0)), 0)
	elif frame < HELLO:
		write(on, ["Welcome to GRUB!"], 0)
	else:
		var title := "GNU GRUB  version 2.12"
		var wide := int(on.size.x / 16) - 2
		line_at(on, title, (on.size.x - title.length() * 16) / 2, 108)
		line_at(on, "┌" + "─".repeat(wide - 2) + "┐", 16, 140)
		for i in 3:
			var y := 172 + i * 32
			line_at(on, "│" + " ".repeat(wide - 2) + "│", 16, y)
			if i == chosen:
				on.draw_rect(Rect2(32, y, (wide - 2) * 16, 32), LIGHT)
			line_at(on, ("*" if i == chosen else " ") + names[i], 32, y, Color.BLACK if i == chosen else LIGHT)
		line_at(on, "└" + "─".repeat(wide - 2) + "┘", 16, 268)
		var help := ["Use the ↑ and ↓ keys to select which entry is highlighted.", "Press enter to boot the selected OS, `e' to edit the commands", "before booting or `c' for a command-line.",
			"The highlighted entry will be executed automatically in %ds." % ceili((TIMEOUT - frame) / 60.0)]
		for n in 4:
			line_at(on, help[n], 80, 304 + n * 32)
	return true

func write(on: Control, rows: Array, from: int) -> void:
	for n in rows.size():
		line_at(on, rows[n], 16, 124 + (from + n) * 32)

func line_at(on: Control, text: String, x: float, y: float, color := LIGHT) -> void:
	on.draw_string(font, Vector2(roundf(x), roundf(y) + 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, color)

func filler(r: RandomNumberGenerator) -> Array:
	var own := inner.filler(r) if inner else []
	if own.is_empty() and not inner is Emerge:   # Portage builds, the others at least start something
		return ["[  OK  ] Started %s." % UNITS[r.randi() % UNITS.size()], DIM]
	return own

func busy_line(r: RandomNumberGenerator) -> Array: return inner.busy_line(r) if inner else []
func danger(f: Fighter) -> Array: return inner.danger(f) if inner else []
func jump_now(f: Fighter) -> bool: return inner.jump_now(f) if inner else false

func draw() -> void:
	for s in menu:
		s.node.visible = inner == null
	if inner:
		inner.draw()
		return
	super.draw()
	for i in 3:
		var on := i == chosen
		var lit := on and (state == "menu" or (frame / 6) % 2 == 0)
		menu[i + 1].label.text = "* %s  %d" % [names[i], ceili((TIMEOUT - frame) / 60.0)] if on and state == "menu" else names[i]
		menu[i + 1].tint(Color(0.9, 0.9, 0.9) if lit else Color(0.24, 0.24, 0.24))
		menu[i + 1].label.modulate = Color(0.08, 0.08, 0.08) if lit else Color(0.75, 0.75, 0.75)
