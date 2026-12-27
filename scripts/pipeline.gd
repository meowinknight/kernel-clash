class_name Pipeline
extends Arena
# cat | grep | sort > /dev/null: three belts, each lower than the last, carry everyone towards
# the drop at the end. Now and then the pipe runs backwards for a while.

const SPEED := 1.5
const FORWARD := 780
const BACKWARD := 420
const TURN := 90          # warning before the direction changes
const NAMES := ["cat", "grep", "sort"]
const LOGS := ["GET /index.html 200", "GET /favicon.ico 404", "POST /login 302", "GET /robots.txt 200", "GET /cat.gif 200", "GET /admin 403"]

var side := 1             # 1 towards /dev/null, -1 backwards
var frame := 0
var rolled := 0.0
var stripes := []         # [belt, node, place along it]

func has_log() -> bool: return true

func build() -> void:
	view = 8.4
	starts = [-1.7, 1.7]
	var mat := Fx.flat(Color(0.36, 0.36, 0.36))
	for i in 3:
		var left := -6.6 + i * 4.4
		var s := add_floor("land", left, left + 4.4, 2.0 - i, 1.6 if i == 2 else 1.2, 5.0, NAMES[i])
		for n in 4:
			var line_node := Fx.part(Fx.box(Vector3(0.12, 0.02, 4.9)), mat)
			add_child(line_node)
			stripes.append([s, line_node, n * 1.1])
	var sign_label := Label3D.new()
	sign_label.text = "> /dev/null"
	sign_label.font_size = 64
	sign_label.outline_size = 0
	sign_label.pixel_size = 0.0055
	sign_label.position = Vector3(8.0, 0.5, 0)
	add_child(sign_label)

func reset() -> void:
	side = 1
	frame = 0

func filler(r: RandomNumberGenerator) -> Array:
	return ["10.0.%d.%d  %s" % [r.randi() % 256, r.randi() % 256, LOGS[r.randi() % LOGS.size()]], DIM]

func left_over() -> int:
	return (FORWARD if side > 0 else BACKWARD) - frame

func tick(duel) -> void:
	frame += 1
	if left_over() == TURN:
		line.emit("$ cat access.log | grep 200 | sort > /dev/null" if side < 0 else "grep: write error: Broken pipe", GREEN if side < 0 else RED)
		duel.sound.emit("bell")
	if left_over() <= 0:
		side = -side
		frame = 0
	var by := side * SPEED * Fighter.DT
	rolled += by
	for f in duel.fighters:
		if f.grounded and f.depth == 0.0 and f.floor in floors:
			f.pos.x += by
	for t in duel.things:
		if t.has("on"):
			t.pos.x += by
			t.node.position.x += by
			if not t.on.over(t.pos.x):
				t.life = mini(t.life, 10)

func draw() -> void:
	super.draw()
	var blink := left_over() < TURN and (frame / 8) % 2 == 0
	for s in stripes:
		s[1].position = Vector3(s[0].x0 + fposmod(s[2] + rolled, 4.4), s[0].top + 0.005, 0)
		s[1].visible = s[0].over(s[1].position.x)
	for f in floors:
		f.tint(Color(0.85, 0.65, 0.2) if blink else GRAY)
