class_name Arena
extends Node3D
# A map: its floors, its gimmick and what its background says. This base class is the plain
# gray map. Maps override build, reset, tick, draw, danger, jump_now and filler. Pure 60 Hz logic.
#
# Kinds of floor: "land" has solid sides, "block" stands on something else and is solid all
# round, "thin" can be jumped through from below and dropped through with down + jump.

signal line(text, color)

const NONE := -100.0
const UNCUT := Vector2(-1000, 1000)
const NOTHING := Vector2(2000, -2000)
const FLAT := 0.04          # how deep a paper world is
const GREEN := Color(0.35, 0.95, 0.4)
const RED := Color(1, 0.3, 0.25)
const PLAIN := Color(0.72, 0.74, 0.72)
const DIM := Color(0.36, 0.38, 0.36)
const GRAY := Color(0.5, 0.5, 0.5)

class Floor:
	var kind := "land"
	var x0 := 0.0
	var x1 := 0.0
	var top := 0.0:         # stored as precisely as a position, so that feet can match it exactly
		set(v): top = Vector2(0, v).y
	var thick := 1.6
	var deep := 5.0
	var on := true:
		get: return on and right() > left()
	var cut := UNCUT        # what Wilber left of it: only what is between these is there
	var is_twin := false    # the other half of a floor with a hole
	var twin: Floor
	var node: MeshInstance3D
	var label: Label3D

	func left() -> float: return maxf(x0, cut.x)
	func right() -> float: return minf(x1, cut.y)
	func over(x: float, margin := 0.0) -> bool: return x >= left() - margin and x <= right() + margin
	func mid() -> float: return (left() + right()) / 2
	func wide() -> float: return right() - left()
	func tint(c: Color) -> void: node.material_override.albedo_color = c

var floors := []
var starts := [-2.6, 2.6]
var view := 7.0             # closest the camera comes
var screen := []            # when not empty, the background shows these [text, color] lines instead of the log
var rng := RandomNumberGenerator.new()
var gone := []              # the thirds of the map that Wilber cleared: 0 left, 1 middle, 2 right
var going := -1             # the one that is selected now
var span := Vector2.ZERO    # both ends of the map
var keep_middle := false    # for maps where the sides are not always there
var force_third := -1       # tests only
var crop_in := 0            # frames until that happens
var checks := []            # what is where the map was
var paper := false          # belongs to Larry's paper world

func _init() -> void:
	rng.randomize()

func prepare() -> void:
	build()
	reset()

func build() -> void:
	add_floor("land", -Fighter.STAGE_HALF, Fighter.STAGE_HALF, 0.0)

func reset() -> void: pass
func tick(_duel) -> void: pass
func has_log() -> bool: return false
func filler(_r: RandomNumberGenerator) -> Array: return []      # a background line, or [] for the build log
func busy_line(_r: RandomNumberGenerator) -> Array: return []   # a line about what is going on now, or []
func paint(_on: Control) -> bool: return false                  # draw the whole background, instead of the log
func danger(_f: Fighter) -> Array: return []                    # for the CPU: [x, how far to stay away]
func jump_now(_f: Fighter) -> bool: return false                # for the CPU: be in the air right now
func struck(_victim: Fighter, _damage: int) -> void: pass

# Wilber's selection: a random third of the map, which is cleared some frames later.
func select_third(frames: int) -> void:
	if going >= 0:
		clear_third()
	if gone.is_empty():
		span = Vector2(floors.map(func(s): return s.x0).min(), floors.map(func(s): return s.x1).max())
	var left := [0, 1, 2].filter(func(n): return n not in gone and not (n == 1 and keep_middle))
	going = force_third if force_third in left else left[rng.randi() % left.size()]
	crop_in = frames

func thirds_left() -> int:
	return 3 - gone.size() - int(going >= 0)

func third(n: int) -> Vector2:
	var wide := (span.y - span.x) / 3.0
	return [Vector2(UNCUT.x, span.x + wide), Vector2(span.x + wide, span.y - wide), Vector2(span.y - wide, UNCUT.y)][n]

# The parts of the map that are there, from left to right.
func kept(without: Array) -> Array:
	var out := []
	for n in 3:
		if n in without:
			continue
		var t := third(n)
		if not out.is_empty() and out[-1].y == t.x:
			out[-1].y = t.y
		else:
			out.append(t)
	return out

# What is left of something that goes from one x to another: its first piece, or its second.
func piece(from: float, to: float, which := 0) -> Vector2:
	if gone.is_empty():
		return Vector2(from, to) if which == 0 else NOTHING
	for k in kept(gone):
		var p := Vector2(maxf(from, k.x), minf(to, k.y))
		if p.y > p.x:
			if which == 0:
				return p
			which -= 1
	return NOTHING

# Which way to go to be on a part that stays, or 0 when already there.
func way_out(x: float) -> float:
	var best := 0.0
	var least := INF
	for k in kept(gone + [going]):
		var far := maxf(maxf(k.x + 0.6 - x, x - (k.y - 0.6)), 0.0)
		if far < least:
			least = far
			best = signf((k.x + k.y) / 2 - x) if far > 0.0 else 0.0
	return best

func clear_third() -> void:
	gone.append(going)
	var t := third(going).clamp(Vector2(-25, -25), Vector2(25, 25))
	going = -1
	crop_in = 0
	var q := Fx.checks(t.y - t.x)
	q.position = Vector3((t.x + t.y) / 2, 0, -2.7)
	add_child(q)
	checks.append(q)
	cut_floors()

# Returns true at the moment something is cleared.
func step_crop() -> bool:
	crop_in = maxi(crop_in - 1, 0)
	var now := crop_in == 0 and going >= 0
	if now:
		clear_third()
	elif not gone.is_empty():
		cut_floors()
	return now

func uncrop() -> void:
	gone.clear()
	going = -1
	crop_in = 0
	for q in checks:
		q.queue_free()
	checks.clear()
	for s in floors.duplicate():
		s.cut = UNCUT
		s.twin = null
		if s.is_twin:
			floors.erase(s)
			if s.node:
				s.node.queue_free()

# Maps move their floors, so this is done again every frame. A floor with a hole in it becomes two:
# itself and a twin.
func cut_floors() -> void:
	for s in floors.duplicate():
		if s.is_twin:
			continue
		s.cut = piece(s.x0, s.x1)
		var second := piece(s.x0, s.x1, 1)
		if second != NOTHING and s.twin == null:
			var made := Floor.new()
			made.is_twin = true
			if s.node:
				made.node = s.node.duplicate()
				add_child(made.node)
				if s.label:
					made.label = made.node.get_child(0)
			s.twin = made
			floors.append(made)
		if s.twin:
			for k in ["kind", "x0", "x1", "top", "thick", "deep", "on"]:
				s.twin.set(k, s.get(k))
			s.twin.cut = second

# ---- Larry's paper world: everything is flat ----

func to_paper() -> void:
	paper = true
	scale.z = FLAT
	for s in floors:
		if s.node:
			var sheet := ShaderMaterial.new()
			sheet.shader = preload("res://art/sheet.gdshader")
			sheet.set_shader_parameter("size", s.node.mesh.size)
			s.node.material_overlay = sheet

# The floors are different ones now: put everyone who would be inside of one, or above nothing, on the closest.
func move_in(duel) -> void:
	cut_floors()
	duel.freeze = 18
	duel.shake = maxf(duel.shake, 0.3)
	duel.sound.emit("cube")
	for f in duel.fighters:
		var stuck := floors.any(func(s): return s.on and s.kind != "thin" and s.over(f.pos.x, Fighter.HALF_WIDTH) and f.pos.y < s.top and f.pos.y > s.top - s.thick - 1.6)
		if stuck or f.grounded or top_at(f.pos.x, f.pos.y) == NONE:
			f.pos = nearest(f.pos)
			f.grounded = f.supported()
		f.floor = floor_under(f.pos.x, f.pos.y)
	for t in duel.things:
		if t.has("on"):   # puddles and cracks go with their floor
			t.life = mini(t.life, 10)

func add_floor(kind: String, x0: float, x1: float, top: float, thick := 1.6, deep := 5.0, text := "", shown := true) -> Floor:
	var s := Floor.new()
	s.kind = kind
	s.x0 = x0
	s.x1 = x1
	s.top = top
	s.thick = thick
	s.deep = deep
	floors.append(s)
	if shown:
		s.node = Fx.part(Fx.box(Vector3(x1 - x0, thick, deep)), Fx.flat(GRAY if kind == "land" else Color(0.6, 0.6, 0.6)))
		add_child(s.node)
		if text != "":
			s.label = Label3D.new()
			s.label.text = text
			s.label.font_size = 64
			s.label.outline_size = 0
			s.label.modulate = Color(0.1, 0.1, 0.1)
			s.label.pixel_size = minf(0.0042, minf(thick * 0.75 / 80.0, (x1 - x0) * 0.9 / (text.length() * 36.0)))
			s.label.position.z = deep / 2 + 0.01
			s.node.add_child(s.label)
	return s

func draw() -> void:
	for s in floors:
		if s.node:
			s.node.visible = s.on
			s.node.position = Vector3(s.mid(), s.top - s.thick / 2, 0)
			var part: float = s.wide() / (s.x1 - s.x0) if s.on else 1.0
			s.node.scale.x = part
			if s.label:
				s.label.scale.x = minf(1.0, part * 1.1) / part

# Move a floor together with everyone and everything on it.
func shift(s: Floor, dx: float, dy: float, duel) -> void:
	s.x0 += dx
	s.x1 += dx
	s.top += dy
	for f in duel.fighters:
		if f.floor == s and f.grounded and f.depth == 0.0:
			f.pos = Vector2(f.pos.x + dx, s.top)
	for t in duel.things:
		if t.get("on") == s:
			t.pos += Vector2(dx, dy)
			t.node.position += Vector3(dx, dy, 0)

# The highest floor at x that is not above y, or null.
func floor_under(x: float, y := INF) -> Floor:
	var best: Floor = null
	for s in floors:
		if s.on and s.over(x) and s.top <= y + 0.3 and (best == null or s.top > best.top):
			best = s
	return best

func top_at(x: float, y := INF) -> float:
	var s := floor_under(x, y)
	return s.top if s else NONE

# The floor a falling thing of the given radius has just reached, or null.
func landed(at: Vector2, radius: float, falling := true) -> Floor:
	for s in floors:
		if s.on and s.over(at.x) and at.y <= s.top + radius and at.y > s.top - (s.thick if s.kind == "block" else 0.7) and (falling or s.kind == "block"):
			return s
	return null

# The best place to stand near a point, at least margin away from the edges.
func nearest(p: Vector2, margin := 0.4) -> Vector2:
	var best := Vector2(0, 5)
	var least := INF
	for s in floors:
		if not s.on:
			continue
		var m := minf(margin, s.wide() / 2)
		var x := clampf(p.x, s.left() + m, s.right() - m)
		var cost: float = absf(x - p.x) * 4.0 + absf(s.top - p.y) * (1.5 if s.top > p.y + 0.3 else 1.0)
		if cost < least:
			least = cost
			best = Vector2(x, s.top)
	for s in floors:   # not inside a block
		if s.on and s.kind == "block" and s.over(best.x) and s.top > best.y and s.top - s.thick <= best.y:
			best.y = s.top
	return best

# Straight down from the sky at x, or the closest place if there is only air.
func drop_spot(x: float) -> Vector2:
	var y := top_at(x)
	return Vector2(x, y) if y != NONE else nearest(Vector2(x, 0))

# Distance to the next floor in a direction, INF if there is none.
func gap(p: Vector2, side: float) -> float:
	var least := INF
	for s in floors:
		var d: float = (s.left() - p.x) if side > 0 else (p.x - s.right())
		if s.on and d > 0.0 and s.top < p.y + 2.4:
			least = minf(least, d)
	return least

# Is there something solid to hop onto right ahead?
func wall(p: Vector2, side: float) -> bool:
	for s in floors:
		var d: float = (s.left() - p.x) if side > 0 else (p.x - s.right())
		if s.on and s.kind != "thin" and d > -0.1 and d < 0.9 and s.top > p.y + 0.05 and s.top < p.y + 3.0:
			return true
	return false
