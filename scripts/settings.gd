class_name Settings
# What is chosen in the options, kept between runs: volumes, keys and gamepad buttons.

static var path := "user://options.cfg"   # empty: neither read nor written, for tests and videos

static func save(sfx: Sfx) -> void:
	if path == "":
		return
	var file := ConfigFile.new()
	file.set_value("sound", "music", sfx.music_volume)
	file.set_value("sound", "effects", sfx.effects_volume)
	for i in 2:
		for a in Controls.ACTIONS:
			file.set_value("player %d" % (i + 1), a, int(Controls.keys[i][a]))
	for a in Controls.pads:
		file.set_value("gamepad", a, Controls.pads[a])
	file.save(path)

# Anything missing or odd in the file keeps its default.
static func read(sfx: Sfx) -> void:
	Controls.reset()
	var file := ConfigFile.new()
	if path == "" or file.load(path) != OK:
		return
	sfx.set_music(number(file.get_value("sound", "music", 8), 8))
	sfx.set_effects(number(file.get_value("sound", "effects", 8), 8))
	for i in 2:
		for a in Controls.ACTIONS:
			Controls.keys[i][a] = number(file.get_value("player %d" % (i + 1), a, 0), Controls.KEYS[i][a]) if file.has_section_key("player %d" % (i + 1), a) else int(Controls.KEYS[i][a])
	for a in Controls.pads:
		var got = file.get_value("gamepad", a, 0)
		if got is Array and got.all(func(b): return b is int and b >= 0):
			Controls.pads[a] = got

static func number(v, otherwise: int) -> int:
	return v if v is int and v >= 0 else otherwise
