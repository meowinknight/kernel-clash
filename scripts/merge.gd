class_name Merge
extends Arena
# Git merge: the platform splits into two branches that drift apart, then merge again.
# Whoever is where the halves meet at that moment is a merge conflict.

const TOGETHER := 420
const SPLIT := 90
const APART := 600
const WARN := 110
const CLOSE := 40
const REACH := 1.0        # half the width of the seam that hurts
const OUT := 1.8          # how far each half moves away
const RISE := 1.1         # how much higher the feature branch ends up
const CONFLICT := {"damage": 14, "stun": 34, "push": Vector2(5, 10), "no_meter": true}
const TOPICS := ["dark-mode", "fix-typo", "faster-boot", "new-parser", "wip", "wip-2", "final", "final-final"]
const CODE := ["return cache[key];", "if (!ready) return;", "count += 1;", "log(\"here\");", "// TODO: remove this", "free(buffer);", "retry(3);", "const max = 64;", "sort(items);"]

var state := "together"   # together, split, apart, warn, close
var frame := 0
var amount := 0.0         # 0 merged, 1 fully apart
var main: Floor
var feature: Floor
var topic := "wip"

func has_log() -> bool: return true

func build() -> void:
	view = 8.0
	main = add_floor("land", -5.8, 0.0, 0.0, 1.6, 5.0, "main")
	feature = add_floor("land", 0.0, 5.8, 0.0, 1.6, 5.0, "feature/dark-mode")
	add_floor("thin", -1.2, 1.2, 2.7, 0.35, 3.0, "HEAD")

func reset() -> void:
	main.x0 = -5.8
	main.x1 = 0.0
	feature.x0 = 0.0
	feature.x1 = 5.8
	feature.top = 0.0
	amount = 0.0
	go("together")

func go(to: String) -> void:
	state = to
	frame = 0

func filler(r: RandomNumberGenerator) -> Array:
	var code: String = CODE[r.randi() % CODE.size()]
	match r.randi() % 8:
		0: return ["@@ -%d,7 +%d,9 @@" % [r.randi_range(1, 400), r.randi_range(1, 400)], Color(0.2, 0.4, 0.45)]
		1, 2: return ["+    " + code, Color(0.2, 0.42, 0.22)]
		3, 4: return ["-    " + code, Color(0.45, 0.2, 0.2)]
		5: return ["commit %08x%08x" % [r.randi(), r.randi()], Color(0.42, 0.38, 0.18)]
	return ["     " + code, DIM]

func spread(to: float, duel) -> void:
	var by := to - amount
	shift(main, -by * OUT, 0.0, duel)
	shift(feature, by * OUT, by * RISE, duel)
	amount = to

func tick(duel) -> void:
	frame += 1
	match state:
		"together":
			if frame >= TOGETHER:
				topic = TOPICS[rng.randi() % TOPICS.size()]
				feature.label.text = "feature/" + topic
				line.emit("$ git switch -c feature/" + topic, GREEN)
				go("split")
		"split":
			spread(smoothstep(0.0, 1.0, frame / float(SPLIT)), duel)
			if frame >= SPLIT:
				go("apart")
		"apart":
			if frame >= APART:
				line.emit("$ git merge feature/" + topic, GREEN)
				duel.sound.emit("bell")
				go("warn")
		"warn":
			if frame >= WARN:
				go("close")
		"close":
			spread(1.0 - Exact.power(frame / float(CLOSE), 2), duel)
			if frame >= CLOSE:
				meet(duel)
				go("together")

func meet(duel) -> void:
	# Exact again, so that the seam is level.
	shift(main, 0.0 - main.x1, 0.0, duel)
	shift(feature, 0.0 - feature.x0, 0.0 - feature.top, duel)
	amount = 0.0
	duel.shake = maxf(duel.shake, 0.3)
	duel.sound.emit("cube")
	var caught := false
	for f in duel.fighters:
		if f.depth == 0.0 and absf(f.pos.x) < REACH and f.pos.y < 0.9 and f.pos.y > -2.6:
			f.pos.y = maxf(f.pos.y, 0.0)
			if duel.strike(f, CONFLICT, 1 if f.pos.x >= 0.0 else -1, true) in ["hit", "break"]:
				caught = true
				line.emit("CONFLICT (content): Merge conflict in %s" % f.id, RED)
	if not caught:
		line.emit("Merge made by the 'ort' strategy.", GREEN)

func danger(_f: Fighter) -> Array:
	return [[0.0, REACH + 0.9]] if state in ["warn", "close"] else []

func draw() -> void:
	super.draw()
	var blink := state == "close" or (state == "warn" and (frame / 8) % 2 == 0)
	for s in [main, feature]:
		s.tint(Color(0.85, 0.65, 0.2) if blink else GRAY)
