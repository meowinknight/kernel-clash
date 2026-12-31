class_name Made
# Fighters made with the fighter forge (tools/forge). Each is a folder with a fighter.json, and with a model.glb
# if it does not use the model of one of ours. They need no build: the game reads them when it starts.
# Those in characters/made come with the game. Those in the user's folder are only theirs, and are left out online.
#
# fighter.json: id, model ("" or the ID of ours whose model it is), rig (as in characters.json), data (as in
# Roster.DATA, with lists for vectors and colours), poses (own ones, over those of Rig) and from (whose parts these
# are, for what depends on that: skill, special, root, and ults as [ID, number]).

const HERE := "res://characters/made/"
const THEIRS := "user://fighters/"
const PAIRS := ["push"]
const WHOLE := ["tier", "startup", "active", "recovery", "damage", "stun", "cooldown", "charges", "link", "rehit", "guard"]
const MOVE := {"tier": 1, "pose": "punch", "startup": 6, "active": 3, "recovery": 12, "damage": 0, "stun": 0, "push": Vector2.ZERO}
const FLAT := ["larry", "yumi", "geeko"]   # drawings, not models
const NEEDS_OWN := ["converge"]   # specials that only work with one body
static var models := {}           # by ID: the root of a model, to be copied
static var problems := []         # what was wrong with those left out

static func load_all() -> void:
	if not Roster.mine.is_empty() or Roster.shipped != Roster.ORDER.size():
		return
	for from in [HERE, OS.get_environment("KC_FIGHTERS") + "/" if OS.has_environment("KC_FIGHTERS") else THEIRS]:
		var names := Array(DirAccess.get_directories_at(from)) if DirAccess.dir_exists_absolute(from) else []
		names.sort()
		for n in names:
			var wrong := add(from + n + "/", from == HERE)
			if wrong != "":
				problems.append("%s: %s" % [n, wrong])
				push_warning("Fighter left out, " + problems[-1])

# Returns what is wrong with it, or "".
static func add(folder: String, ours: bool) -> String:
	if not FileAccess.file_exists(folder + "fighter.json"):
		return "no fighter.json"
	var all = JSON.parse_string(FileAccess.get_file_as_string(folder + "fighter.json"))
	if not all is Dictionary:
		return "fighter.json is not valid"
	for k in ["id", "data", "rig", "from"]:
		if not all.has(k):
			return "\"%s\" is missing" % k
	var id: String = all.id
	if id != id.validate_filename() or id == "" or Roster.DATA.has(id):
		return "the ID \"%s\" is taken or not allowed" % id
	var d: Dictionary = typed(all.data)
	for k in ["name", "class", "height", "color", "speed", "jump", "ults", "special_name", "about", "light", "heavy", "special"]:
		if not d.has(k):
			return "\"%s\" is missing" % k
	if not d.color is Color or d.ults.is_empty():
		return "the color or the ultimate is missing"
	d.hover = d.get("hover", 0.0)
	for k in ["light", "heavy", "special", "skill", "slap", "flop"]:
		if d.has(k):
			d[k] = MOVE.merged(d[k], true)
	for list in [d.get("chain", []), d.get("extra", {}).values()]:
		for m in list:
			m.merge(MOVE)
	for k in ["light", "heavy"]:
		if not d[k].has("box") and not d[k].has("act"):
			return "the %s attack has no hitbox" % k
	d.special.cooldown = d.special.get("cooldown", 120)
	if d.special.get("act", "") in NEEDS_OWN:
		return "that special only works for the one it is from"
	for u in all.from.get("ults", []):
		if not u is Array or u.size() != 2 or not u[0] in Roster.DATA:
			return "unknown ultimate"
	if all.from.get("ults", []).size() != d.ults.size():
		return "the ultimates and their texts do not match"
	var rig: Dictionary = all.rig
	rig.merge({"arm_l": [], "arm_r": [], "leg_l": [], "leg_r": [], "sway": []})
	rig.poses = {}
	for p in all.get("poses", {}):
		rig.poses[p] = {}
		for k in all.poses[p]:
			var v = all.poses[p][k]
			rig.poses[p][k] = Vector3(v[0], v[1], v[2]) if v is Array else v
	var model: String = all.get("model", "")
	if model in FLAT:
		return "a drawing can't be used as a model"
	if model != "":
		if not Roster.DATA.has(model):
			return "there is no model " + model
		rig.model = model
	else:
		var root := read(folder)
		if root == null:
			return "model.glb is missing or can't be read"
		models[id] = root
	var wrong := bones(rig, id)
	if wrong != "":
		return wrong
	Roster.rig("tux")   # so that all of ours are there
	Roster.rigs[id] = rig
	d.from = all.from
	Roster.DATA[id] = d
	Roster.ORDER.append(id)
	if ours:
		Roster.shipped += 1
	else:
		Roster.mine.append(id)
	return ""

static func read(folder: String) -> Node:
	var bytes := PackedByteArray()
	for n in ["model.glb", "model.bin"]:   # .bin: one that comes with the game, so that Godot packs it as it is
		if FileAccess.file_exists(folder + n):
			bytes = FileAccess.get_file_as_bytes(folder + n)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, "", state) != OK:
		return null
	return doc.generate_scene(state)

# Not a part of any scene, so nobody else does it.
static func forget() -> void:
	for id in models:
		models[id].free()
	models.clear()

static func instance(info: Dictionary, id: String) -> Node3D:
	if models.has(id):
		return models[id].duplicate()
	return load("res://characters/%s.glb" % info.get("model", id)).instantiate()

# Whether the skeleton has every bone the rig talks about.
static func bones(rig: Dictionary, id: String) -> String:
	var root := instance(rig, id)
	var skel: Skeleton3D = root.find_child("Skeleton3D", true, false)
	var wrong := ""
	if skel == null:
		wrong = "the model has no skeleton"
	else:
		var names: Array = [rig.get("body", ""), rig.get("head", "")] + rig.sway + rig.get("claws", [])
		for k in ["arm_l", "arm_r", "leg_l", "leg_r"]:
			for part in rig[k]:
				names += [part[0], part[1]]
		for n in names:
			if n == "" or skel.find_bone(n) < 0 and skel.find_bone(n.validate_node_name()) < 0:
				wrong = "there is no bone \"%s\"" % n
		for m in root.find_children("*", "MeshInstance3D", true, false):
			if m.skin == null:
				wrong = "a part of the model is not attached to the skeleton: " + m.name
	root.free()
	return wrong

# JSON only knows lists and fractions.
static func typed(from: Variant, key := "") -> Variant:
	if from is Dictionary:
		var out := {}
		for k in from:
			out[k] = typed(from[k], k)
		return out
	if from is Array:
		if key == "color" and from.size() >= 3:
			return Color(from[0], from[1], from[2])
		if key == "box" and from.size() == 4:
			return Rect2(from[0], from[1], from[2], from[3])
		if key in PAIRS and from.size() == 2:
			return Vector2(from[0], from[1])
		return from.map(func(v): return typed(v))
	if from is float and key in WHOLE:
		return roundi(from)
	return from

# Whose part this is, for what depends on that.
static func whose(f: Fighter, part: String) -> String:
	return f.info.from.get(part, f.id) if f.info.has("from") else f.id
