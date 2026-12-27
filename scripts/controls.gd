class_name Controls
# Turns a gamepad, the keyboard or the CPU into commands, and reads menu input.

const KEYS := [
	{"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_W, "light": KEY_J, "heavy": KEY_K, "special": KEY_L, "normal": KEY_I, "dash": KEY_SPACE, "block": KEY_SHIFT},
	{"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "jump": KEY_UP, "light": KEY_KP_1, "heavy": KEY_KP_2, "special": KEY_KP_3, "normal": KEY_KP_5, "dash": KEY_KP_ENTER, "block": KEY_KP_0},
]
const PAD := {"jump": JOY_BUTTON_A, "light": JOY_BUTTON_X, "heavy": JOY_BUTTON_Y, "special": JOY_BUTTON_B, "dash": JOY_BUTTON_LEFT_SHOULDER}
const DPAD := {"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN}
# per level: [fewest frames between decisions, most, chance to block, chance per frame to close a window, chance that a block can parry]
const LEVELS := [[22, 45, 0.12, 0.04, 0.05], [11, 24, 0.42, 0.07, 0.15], [5, 13, 0.75, 0.11, 0.3]]

const GLYPH_SEEN := 65   # frames before a character missile arrives in which the CPU starts nothing long

var slot := 0
var held := {}
var menu_held := {}
var rng := RandomNumberGenerator.new()
var plan := {}
var plan_left := 0
var follow := ""
var guess := Fighter.NO_TELL
var dodge := 0         # for a coming kernel panic: 1 will jump, -1 will not
var swing := 0         # for a coming character missile: 1 will parry it, 2 only block, -1 neither
var glyph_was := Fighter.NO_GLYPH
var stay := 0          # while the foe has one coming: 1 keeps away, ready for the return, -1 does not
var sent_was := Fighter.NO_GLYPH
var level := 1
var forced_pad := -1   # tests only: read this device instead of the real ones

func _init(player_slot: int) -> void:
	slot = player_slot
	rng.randomize()

func key(k: Key) -> bool:
	return not deaf and Input.is_physical_key_pressed(k)

# Whatever is down right now does not count as newly pressed.
func swallow() -> void:
	for k in PAD.keys() + ["normal"]:
		held[k] = true
	for k in DPAD.keys() + ["ok", "back", "start"]:
		menu_held[k] = true

func pad() -> int:
	if forced_pad >= 0:
		return forced_pad
	if not DisplayServer.window_is_focused():   # gamepads reach every window, also a second copy of the game
		return -1
	var pads := Input.get_connected_joypads()
	return pads[slot] if slot < pads.size() else -1

# What to call an attack button in on-screen prompts.
func glyph(action: String) -> String:
	if pad() >= 0:
		return {"jump": "A", "light": "X", "heavy": "Y"}[action]
	return [{"jump": "W", "light": "J", "heavy": "K"}, {"jump": "↑", "light": "1", "heavy": "2"}][slot][action]

func human() -> Dictionary:
	var keys: Dictionary = KEYS[slot]
	var x := float(key(keys.right)) - float(key(keys.left))
	var block := key(keys.block)
	var p := pad()
	if p >= 0:
		var stick := Input.get_joy_axis(p, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.25:
			x = stick
		x += float(Input.is_joy_button_pressed(p, DPAD.right)) - float(Input.is_joy_button_pressed(p, DPAD.left))
		block = block or Input.is_joy_button_pressed(p, JOY_BUTTON_RIGHT_SHOULDER) \
			or Input.get_joy_axis(p, JOY_AXIS_TRIGGER_RIGHT) > 0.4
	# aim steers Kiki's line: the right stick, or the movement keys.
	var y := float(key(keys.up)) - float(key(keys.down))
	var aim := Vector2(x, y) if p < 0 else Vector2(Input.get_joy_axis(p, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(p, JOY_AXIS_RIGHT_Y))
	if p >= 0:
		y -= Input.get_joy_axis(p, JOY_AXIS_LEFT_Y)
		y += float(Input.is_joy_button_pressed(p, DPAD.up)) - float(Input.is_joy_button_pressed(p, DPAD.down))
	var cmd := {"x": clampf(x, -1, 1), "y": clampf(y, -1, 1), "aim": aim, "block": block}
	for k in PAD:
		var down := key(keys[k]) or (p >= 0 and Input.is_joy_button_pressed(p, PAD[k]))
		cmd[k] = down and not held.get(k, false)
		held[k] = down
	# The left trigger always does the normal special, even when the ultimate is ready.
	var lt := key(keys.normal) or (p >= 0 and Input.get_joy_axis(p, JOY_AXIS_TRIGGER_LEFT) > 0.4)
	cmd.normal = lt and not held.get("normal", false)
	held.normal = lt
	return cmd

# Newly pressed menu directions and buttons: left, right, up, down, ok, back, start.
func menu() -> Dictionary:
	var keys: Dictionary = KEYS[slot]
	var p := pad()
	var now := {}
	for d in DPAD:
		now[d] = key(keys[d]) or (slot == 0 and key(KEYS[1][d]) and Input.get_connected_joypads().is_empty() and not split)
		if p >= 0:
			var axis := JOY_AXIS_LEFT_X if d in ["left", "right"] else JOY_AXIS_LEFT_Y
			var push := Input.get_joy_axis(p, axis) * (1.0 if d in ["right", "down"] else -1.0)
			now[d] = now[d] or push > 0.55 or Input.is_joy_button_pressed(p, DPAD[d])
	now.ok = key(keys.light) or (slot == 0 and key(KEY_ENTER)) or (p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_A))
	now.back = key(keys.heavy) or (slot == 0 and key(KEY_BACKSPACE)) or (p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_B))
	now.start = (slot == 0 and key(KEY_ESCAPE)) or (p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_START))
	var fresh := {}
	for k in now:
		fresh[k] = now[k] and not menu_held.get(k, false)
	menu_held = now
	return fresh

var deaf := false    # someone is typing: ignore the keyboard
var split := false   # true while two people share the keyboard in a menu

func cpu(me: Fighter, foe: Fighter, danger := []) -> Dictionary:
	var cmd := walk(me, foe, think(me, foe, danger))
	if me.pledge > 0 and me.grounded and rng.randf() > [0.2, 0.08, 0.03][level]:   # mostly remembers the pledge
		for k in ["jump", "heavy", "special", "normal", "dash"]:
			cmd.erase(k)
	return cmd

# Fit a command to the map: stop at edges, hop gaps and walls, follow the foe up and down.
func walk(me: Fighter, foe: Fighter, cmd: Dictionary) -> Dictionary:
	if me.state != "free" or me.depth != 0.0 or me.locks > 0:
		return cmd
	var map := me.arena
	var up := foe.pos.y - me.pos.y
	var near := absf(foe.pos.x - me.pos.x)
	if not me.grounded:
		if foe.grounded and up > 0.3 and up < 2.6 and near < 3.0 and me.air_jump and me.vel.y < 1.0:
			cmd.jump = true
		elif me.id == "pidgin":
			return {"light": true, "x": cmd.get("x", 0.0)} if near > 1.0 and absf(up) < 0.8 and rng.randf() < 0.1 else cmd
		elif me.id == "tux" and foe.state == "hit" and me.charges > 0 and near < 2.2 and me.vel.y < 6.0 and rng.randf() < 0.1 + level * 0.1:   # keep bouncing
			return {"heavy": true}
		elif near < 1.4 and absf(up) < 1.5 and rng.randf() < 0.05 + level * 0.03:
			return {"heavy" if up < -0.3 else "light": true}
		return cmd
	if not map.jump_now(me):
		dodge = 0
	elif dodge == 0:   # decide once whether this one is noticed in time
		dodge = 1 if rng.randf() < [0.35, 0.65, 0.9][level] else -1
	if dodge == 1:
		return {"jump": true}
	var x: float = cmd.get("x", 0.0)
	if absf(x) > 0.1:
		var side := signf(x)
		if cmd.get("dash", false) and map.top_at(me.pos.x + side * 3.0, me.pos.y) == Arena.NONE:
			cmd.dash = false
		if map.top_at(me.pos.x + side * 0.7, me.pos.y) == Arena.NONE:
			if map.gap(me.pos, side) < 4.6:
				cmd.x = side
				cmd.jump = true
			else:
				cmd.x = 0.0
		elif map.wall(me.pos, side):
			cmd.jump = true
	if cmd.get("heavy", false) and not cmd.has("y"):   # vary the heavies, sweep those who block
		var r := rng.randf()
		cmd.y = -1.0 if r < (0.55 if foe.blocking else 0.2) else (1.0 if r > 0.8 else 0.0)
	if foe.grounded and not cmd.get("block", false) and rng.randf() < 0.08:
		if up > 0.9 and near < 2.6:
			cmd.jump = true
		elif up < -0.9 and near < 2.0:
			if me.floor and me.floor.kind == "thin":
				return {"y": -1.0, "jump": true}
	return cmd

func think(me: Fighter, foe: Fighter, danger: Array) -> Dictionary:
	var blind := me.paint > 0
	var lv: Array = LEVELS[0 if blind else level]
	if me.locks > 0:
		return {"light": rng.randf() < lv[3]}
	if me.can_evade() and (me.combo >= 2 or me.state == "dizzy") and rng.randf() < [0.01, 0.03, 0.06][level]:
		return {"dash": true, "x": -signf(me.pos.x) if absf(me.pos.x) > 3.0 else 0.0}
	# Getting back to a floor beats everything else.
	if me.depth == 0.0 and not me.grounded and me.arena.top_at(me.pos.x, me.pos.y) == Arena.NONE:
		var goal := me.arena.nearest(me.pos + Vector2(me.vel.x * 0.3, 0))
		if me.vel.y < -1.0 and not me.air_jump and me.charges > 0 and me.info.skill.has("fly"):
			return {"x": signf(goal.x - me.pos.x), "y": 1.0, "heavy": true}
		return {"x": signf(goal.x - me.pos.x), "jump": me.vel.y < -1.0 and me.air_jump}
	if me.state == "ult":
		return me.ult.bot(rng, level) if me.ult else {}
	# Xue is about to strike: guess right as often as this level blocks.
	if me.tell != Fighter.NO_TELL:
		if guess == Fighter.NO_TELL:
			guess = me.tell if rng.randf() < lv[2] else rng.randi_range(-1, 1)
		return {"block": true, "x": float(guess)}
	guess = Fighter.NO_TELL
	var gap := absf(foe.pos.x - me.pos.x)
	var toward := signf(foe.pos.x - me.pos.x)
	if blind and rng.randf() < 0.4:
		toward = -toward
	# Follow a landed hit with something stronger.
	if me.state == "attack" and me.connected and me.move.has("jump_cancel") and rng.randf() < 0.08 + level * 0.06:
		return {"jump": true}
	if me.state == "attack" and me.connected and me.move.has("tier") and me.move.tier < 3:
		if follow == "":
			var r := rng.randf()
			follow = "none" if r > 0.3 + level * 0.25 else ("heavy" if me.move.tier == 1 else "special")
		return {follow: true} if follow != "none" else {}
	follow = ""
	# Character missiles can be parried back and forth. Decide once for each, then press block just in time.
	var rally: float = [0.2, 0.45, 0.7][0 if blind else level]
	if me.glyph_in > GLYPH_SEEN or me.glyph_in > glyph_was + 3:   # none, or the next one already
		swing = 0
	glyph_was = me.glyph_in
	if me.glyph_in > GLYPH_SEEN:
		pass
	elif me.state == "free" and me.grounded:
		if swing == 0:
			swing = 1 if rng.randf() < rally else (2 if rng.randf() < lv[2] else -1)
		if swing > 0:
			return {"block": me.glyph_in <= 5, "no_parry": swing == 2, "x": toward * 0.6 if gap > 3.0 and me.glyph_in > 20 else 0.0}
	if foe.glyph_in > GLYPH_SEEN or foe.glyph_in > sent_was + 3:
		stay = 0
	sent_was = foe.glyph_in
	if foe.glyph_in <= GLYPH_SEEN and me.state == "free" and me.grounded:
		if stay == 0:
			stay = 1 if rng.randf() < rally else -1
		if stay == 1:
			return {"x": -toward if gap < 4.0 else 0.0}
	if me.orbit > 0 and me.state == "free" and gap > 1.5 and rng.randf() < 0.03 + level * 0.02:
		return {"special": true}
	plan_left -= 1
	if plan_left > 0:
		var x: float = plan.get("x", 0.0)
		return {"x": x, "block": plan.get("block", false)}
	plan = {}
	plan_left = rng.randi_range(lv[0], lv[1])
	var r := rng.randf()
	var own := Skills.plan(me, foe, gap, toward, rng.randf())
	for spot in danger:   # step out of cubes, puddles, falling logos and builds
		var x: float = spot[0]
		if absf(me.pos.x - x) < spot[1] and rng.randf() < lv[2] + 0.2:
			var away := signf(me.pos.x - x) if absf(me.pos.x - x) > 0.05 else -signf(me.pos.x)
			plan = {"x": away, "dash": r < 0.5}
			return plan
	if me.incoming and r < lv[2] + 0.15:
		plan = {"block": true}
		plan_left = 18
	elif (foe.state == "ult" and not foe.hidden and foe.depth == 0.0) or foe.locks > 0:   # punish openings
		plan = {"x": toward, "dash": gap > 3.0} if gap > 1.3 else {"heavy": true}
	elif foe.state == "attack" and gap < 2.6 and r < lv[2]:
		plan = {"block": true}
	elif foe.pos.y < -0.5 or foe.invuln > 20:
		plan = {"x": -signf(me.pos.x) * 0.5}
	elif me.meter >= Fighter.MAX_METER and me.grounded:
		plan = {"special": true} if (gap > 2.4 or foe.state in ["hit", "dizzy"]) and foe.grounded else {"normal": true} if me.cooldown == 0 and wants_special(me, foe, gap) and r < 0.3 else {"x": -toward if absf(me.pos.x) < 5.0 else toward}
	elif me.cooldown == 0 and wants_special(me, foe, gap) and r < 0.3 + level * 0.15:
		plan = {"special": true}
	elif not own.is_empty():
		plan = own
	elif foe.state == "dizzy" and gap < 1.4:
		plan = {"heavy": true}
	elif gap < 1.35 and absf(foe.pos.y - me.pos.y) < 1.0:
		plan = {"light": true} if r < 0.5 else ({"heavy": true} if r < 0.75 else {"x": -toward, "dash": r > 0.92})
	else:
		plan = {"x": toward, "jump": r > 0.92, "dash": r < 0.12 and gap > 3.0}
	if plan.has("block"):
		plan.no_parry = rng.randf() > lv[4]
	return plan

func wants_special(me: Fighter, foe: Fighter, gap: float) -> bool:
	match me.id:
		"gnu": return gap > 1.8
		"konqi": return gap < 2.8 and foe.pos.y < 1.0
		"tux": return gap < 4.5 and gap > 1.0
		"wilber": return me.past.size() > 100 and me.past[0][1] - me.hp >= 15
		"suzanne": return foe.grounded
		"xue": return gap > 1.8
		"puffy", "emule": return gap < 1.7
		"pidgin": return gap > 1.5
	return gap > 1.5 and gap < 6.0
