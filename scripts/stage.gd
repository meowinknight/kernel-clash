class_name Stage
extends Node3D
# Prototype stage: a plain gray platform in front of a plain background, or of a log.

var env := Environment.new()
var back := CanvasLayer.new()
var tty := Tty.new()
var boot := BootLog.new()
var sun: DirectionalLight3D
var slab: MeshInstance3D     # stands in for the map in the menus
var island := Node3D.new()   # fighters are added here, so they move with the platform

func _ready() -> void:
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.27, 0.28, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.55
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	add_child(island)
	var size := Vector3(Fighter.STAGE_HALF * 2, Fighter.STAGE_THICK, 5)
	slab = Fx.part(Fx.box(size), Fx.flat(Color(0.5, 0.5, 0.5)), Vector3(0, -size.y / 2, 0))
	island.add_child(slab)
	back.layer = -1
	back.visible = false
	add_child(back)
	back.add_child(tty)
	back.add_child(boot)
	boot.visible = false
	env.background_canvas_max_layer = -1

# Switch to a match's map, or back to the plain platform when given null.
func show_arena(arena: Arena) -> void:
	slab.visible = arena == null
	Fx.cartoon(arena != null and arena.paper, get_tree().root)
	tty.arena = arena if arena and arena.has_log() else null
	tty.visible = tty.arena != null
	back.visible = tty.visible
	env.background_mode = Environment.BG_CANVAS if back.visible else Environment.BG_COLOR
	if tty.arena:
		tty.lines.clear()
		tty.flash = 0.0
		tty.advance(0.0)
		if not arena.line.is_connected(tty.add_event):   # a map can come back
			arena.line.connect(tty.add_event)

# Xue's Shadow: 0 is a normal day, 1 almost night.
func darken(k: float) -> void:
	sun.light_energy = lerpf(1.0, 0.1, k)
	env.ambient_light_energy = lerpf(0.55, 0.12, k)
	env.background_energy_multiplier = lerpf(1.0, 0.25, k)

# While Xue is away the background is TTY3; progress is -1 when nobody is.
func show_boot(progress: float) -> void:
	boot.visible = progress >= 0.0
	back.visible = boot.visible or tty.arena != null
	env.background_mode = Environment.BG_CANVAS if back.visible else Environment.BG_COLOR
	boot.progress = progress
	boot.queue_redraw()
