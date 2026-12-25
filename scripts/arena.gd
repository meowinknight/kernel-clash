class_name Arena
extends Node3D
# A map: its floors, its gimmick and what its background says. This base class is the plain
# gray map. Maps override build, reset, tick, draw, danger, jump_now and filler. Pure 60 Hz logic.
#
# Kinds of floor: "land" has solid sides, "block" stands on something else and is solid all
# round, "thin" can be jumped through from below and dropped through with down + jump.

signal line(text, color)

const NONE := -100.0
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
	var on := true
	var node: MeshInstance3D
	var label: Label3D

	func over(x: float, margin := 0.0) -> bool: return x >= x0 - margin and x <= x1 + margin
	func mid() -> float: return (x0 + x1) / 2
	func wide() -> float: return x1 - x0
	func tint(c: Color) -> void: node.material_override.albedo_color = c

var floors := []
var starts := [-2.6, 2.6]
var view := 7.0             # closest the camera comes
var screen := []            # when not empty, the background shows these [text, color] lines instead of the log
var rng := RandomNumberGenerator.new()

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
func danger(_f: Fighter) -> Array: return []                    # for the CPU: [x, how far to stay away]
func jump_now(_f: Fighter) -> bool: return false                # for the CPU: be in the air right now
func struck(_victim: Fighter, _damage: int) -> void: pass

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
		var x := clampf(p.x, s.x0 + m, s.x1 - m)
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
		var d: float = (s.x0 - p.x) if side > 0 else (p.x - s.x1)
		if s.on and d > 0.0 and s.top < p.y + 2.4:
			least = minf(least, d)
	return least

# Is there something solid to hop onto right ahead?
func wall(p: Vector2, side: float) -> bool:
	for s in floors:
		var d: float = (s.x0 - p.x) if side > 0 else (p.x - s.x1)
		if s.on and s.kind != "thin" and d > -0.1 and d < 0.9 and s.top > p.y + 0.05 and s.top < p.y + 3.0:
			return true
	return false
