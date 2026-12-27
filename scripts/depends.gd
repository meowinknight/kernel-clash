class_name Depends
extends Arena
# Dependency hell: packages hold each other up. Damage dealt to someone standing on a package
# wears it down, and now and then one is yanked. When it breaks, everything on top of it falls too.

const TOUGH := 30         # damage a package can take
const SHAKE := 55         # warning before it falls
const CASCADE := 25       # extra delay for whatever depended on it
const GONE := 480         # frames until it is installed again

class Pkg:
	var title := ""
	var floor: Floor
	var needs := []       # titles of the packages it stands on
	var state := "ok"     # ok, shake, gone
	var timer := 0
	var wear := 0
	var fall := 0.0

var pkgs := []
var yank := 900

func has_log() -> bool: return true

func build() -> void:
	starts = [-1.5, 1.5]
	view = 9.2
	keep_middle = true
	pkg("glibc", "land", -2.4, 2.4, 0.0, 1.6, [])
	pkg("openssl", "land", -6.6, -3.6, 0.0, 0.8, ["glibc"])
	pkg("zlib", "land", 3.6, 6.6, 0.0, 0.8, ["glibc"])
	pkg("curl", "thin", -5.8, -3.0, 2.1, 0.4, ["openssl"])
	pkg("libpng", "thin", 3.0, 5.8, 2.1, 0.4, ["zlib"])
	pkg("my-app", "thin", -1.4, 1.4, 3.7, 0.4, ["curl", "libpng"])

func pkg(title: String, kind: String, x0: float, x1: float, top: float, thick: float, needs: Array) -> void:
	var p := Pkg.new()
	p.title = title
	p.needs = needs
	p.floor = add_floor(kind, x0, x1, top, thick, 5.0 if kind == "land" else 3.0, title)
	pkgs.append(p)

func reset() -> void:
	for p in pkgs:
		p.state = "ok"
		p.wear = 0
		p.floor.on = true
	yank = rng.randi_range(840, 1200)
	list()

func find(title: String) -> Pkg:
	for p in pkgs:
		if p.title == title:
			return p
	return null

func tick(duel) -> void:
	yank -= 1
	if yank <= 0:
		yank = rng.randi_range(840, 1200)
		var p := find(["openssl", "zlib"][rng.randi() % 2])
		if p.state == "ok":
			snap(p, SHAKE + 30, duel)
	for p in pkgs:
		p.timer -= 1
		match p.state:
			"shake":
				if p.timer <= 0:
					p.state = "gone"
					p.timer = GONE
					p.fall = 0.0
					p.floor.on = false
					duel.shake = maxf(duel.shake, 0.15)
					duel.sound.emit("break")
					list()
			"gone":
				if p.timer <= 0 and p.needs.all(func(n): return find(n).state == "ok"):
					p.state = "ok"
					p.wear = 0
					p.floor.on = true
					list()

# Break a package, and after it everything that needs it.
func snap(p: Pkg, delay: int, duel) -> void:
	if p.state != "ok" or p.needs.is_empty():
		return
	p.state = "shake"
	p.timer = delay
	duel.sound.emit("bell")
	for q in pkgs:
		if p.title in q.needs:
			snap(q, delay + CASCADE, duel)
	list()

func struck(victim: Fighter, damage: int) -> void:
	var duel := get_parent()
	if duel is Arena:   # GRUB booted this map
		duel = duel.get_parent()
	for p in pkgs:
		if p.floor == victim.floor and p.state == "ok" and not p.needs.is_empty() and absf(victim.pos.y - p.floor.top) < 0.3:
			p.wear = mini(p.wear + damage, TOUGH)
			if p.wear >= TOUGH:
				snap(p, SHAKE, duel)
			list()

# The background is the dependency tree with the state of every package.
func list() -> void:
	screen = [["$ ldd my-app", Color.WHITE]]
	for row in [["my-app", ""], ["curl", "├── "], ["openssl", "│   └── "], ["glibc", "│       └── "], ["libpng", "└── "], ["zlib", "    └── "], ["glibc", "        └── "]]:
		var p := find(row[0])
		var left := ceili(5.0 * (TOUGH - p.wear) / TOUGH)
		var note: String = {"ok": "[%s%s]" % ["#".repeat(left), ".".repeat(5 - left)], "shake": "BREAKING", "gone": "not found"}[p.state]
		if p.needs.is_empty():
			note = "[pinned]"
		screen.append([row[1] + p.title + "  " + note, {"ok": PLAIN if left > 2 else Color(0.95, 0.75, 0.3), "shake": RED, "gone": Color(0.6, 0.25, 0.22)}[p.state]])

func danger(f: Fighter) -> Array:
	var out := []
	for p in pkgs:
		if p.state == "shake" and p.floor == f.floor:
			out.append([p.floor.mid(), p.floor.wide() / 2 + 0.8])
	return out

func draw() -> void:
	super.draw()
	for p in pkgs:
		var n: MeshInstance3D = p.floor.node
		var c := GRAY if p.floor.kind == "land" else Color(0.6, 0.6, 0.6)
		c = c.lerp(Color(0.75, 0.5, 0.25), 0.7 * p.wear / float(TOUGH))
		if p.state == "shake":
			n.position += Vector3(randf_range(-0.05, 0.05), randf_range(-0.03, 0.03), 0)
			c = Color(0.85, 0.25, 0.2)
		elif p.state == "gone":   # the broken piece drops out of view, and blinks before it returns
			p.fall += 0.012
			n.visible = p.fall < 0.5 or (p.timer < 60 and p.timer > 0 and (p.timer / 5) % 2 == 0)
			n.visible = n.visible and p.floor.right() > p.floor.left()
			if p.fall < 0.5:
				n.position.y -= p.fall * p.fall * 60.0
		p.floor.tint(c)
