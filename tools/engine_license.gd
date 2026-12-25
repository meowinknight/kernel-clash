extends SceneTree
# Prints the license of the Godot engine, which has to travel with a build.
func _init() -> void:
	print(Engine.get_license_text())
	quit()
