class_name Panic
extends Arena
# Kernel panic: every 15 to 25 seconds the kernel dies. Two seconds of warnings, then
# everyone who is touching any floor is hurt, so be in the air.

const WARN := 120
const PULSE := 8          # frames in which touching the floor hurts
const SHOWN := 100        # how long the panic text stays
const SHOCK := {"damage": 14, "stun": 30, "push": Vector2(1.5, 9), "no_meter": true}
const DEVICES := ["usb 1-2", "eth0", "nvme0n1", "ACPI", "pci 0000:00:1f.3", "input8", "cpu3", "EXT4-fs (sda2)", "random", "audit"]
const NEWS := ["registered new interface", "link is up, 1000 Mbps", "mounted filesystem", "using default settings", "initialized", "enabling bus mastering", "clock source changed"]

var state := "calm"       # calm, warn, panic
var frame := 0
var wait := 900
var hurt := []
var uptime := 12.0

func has_log() -> bool: return true

func build() -> void:
	starts = [-1.8, 1.8]
	view = 8.6
	add_floor("land", -5.6, 5.6, 0.0)
	add_floor("thin", -4.6, -2.2, 1.9, 0.3, 3.0)
	add_floor("thin", 2.2, 4.6, 1.9, 0.3, 3.0)
	add_floor("thin", -1.3, 1.3, 3.6, 0.3, 3.0)

func reset() -> void:
	go("calm")
	screen = []

func go(to: String) -> void:
	state = to
	frame = 0
	if to == "calm":
		wait = rng.randi_range(900, 1500)

func stamp(text: String) -> String:
	uptime += randf_range(0.01, 0.6)   # not from rng: the background must not change the fight
	return "[%12.6f] %s" % [uptime, text]

func filler(r: RandomNumberGenerator) -> Array:
	return [stamp("%s: %s" % [DEVICES[r.randi() % DEVICES.size()], NEWS[r.randi() % NEWS.size()]]), DIM]

func tick(duel) -> void:
	frame += 1
	match state:
		"calm":
			if frame >= wait:
				line.emit(stamp("BUG: unable to handle page fault"), RED)
				duel.sound.emit("bell")
				go("warn")
		"warn":
			if frame == 45:
				line.emit(stamp("Oops: 0002 [#1] SMP"), RED)
			elif frame == 85:
				line.emit(stamp("Fixing recursive fault but reboot is needed!"), RED)
			if frame >= WARN:
				go("panic")
				hurt = []
				screen = [["", PLAIN], [stamp("Kernel panic - not syncing: Attempted to kill the fight!"), Color.WHITE],
					[stamp("CPU: 0 PID: 1 Comm: init Tainted: G"), PLAIN], [stamp("Call Trace:"), PLAIN], ["                <TASK>", PLAIN],
					["                dump_stack+0x5d/0x80", PLAIN], ["                panic+0x118/0x2f0", PLAIN], ["                do_punch+0x9f/0xb0", PLAIN],
					["                </TASK>", PLAIN], [stamp("---[ end Kernel panic - not syncing ]---"), Color.WHITE]]
				duel.sound.emit("panic")
				shock(duel)
				duel.shake = 0.4
				duel.freeze = 26   # everything hangs for a moment
		"panic":
			if frame <= PULSE:
				shock(duel)
			if frame >= SHOWN:
				screen = []
				line.emit("Rebooting...", GREEN)
				go("calm")

func shock(duel) -> void:
	for f in duel.fighters:
		if f.grounded and f.depth == 0.0 and f not in hurt and duel.strike(f, SHOCK, -f.facing, true) != "miss":
			hurt.append(f)

func jump_now(_f: Fighter) -> bool:
	return state == "warn" and WARN - frame < 20 and WARN - frame > 3

func draw() -> void:
	super.draw()
	var heat := 0.0
	if state == "warn":   # blinks faster and faster
		heat = 0.75 if fmod(pow(frame / float(WARN), 2.0) * 7.0, 1.0) > 0.45 else 0.15
	elif state == "panic" and frame <= PULSE + 6:
		heat = 1.0
	for s in floors:
		s.tint((GRAY if s.kind == "land" else Color(0.6, 0.6, 0.6)).lerp(Color(0.95, 0.12, 0.08), heat))
