class_name Controls
# Turns a gamepad, the keyboard or the CPU into commands, and reads menu input.

const KEYS := [
	{"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "jump": KEY_W, "light": KEY_J, "heavy": KEY_K, "special": KEY_L, "normal": KEY_I, "dash": KEY_SPACE, "block": KEY_SHIFT},
	{"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN, "jump": KEY_UP, "light": KEY_KP_1, "heavy": KEY_KP_2, "special": KEY_KP_3, "normal": KEY_KP_5, "dash": KEY_KP_ENTER, "block": KEY_KP_0},
]
const TRIGGER := 100   # a trigger is this plus its axis, everything else is a button
const PAD := {"jump": [JOY_BUTTON_A], "light": [JOY_BUTTON_X], "heavy": [JOY_BUTTON_Y], "special": [JOY_BUTTON_B], "normal": [TRIGGER + JOY_AXIS_TRIGGER_LEFT],
	"dash": [JOY_BUTTON_LEFT_SHOULDER], "block": [JOY_BUTTON_RIGHT_SHOULDER, TRIGGER + JOY_AXIS_TRIGGER_RIGHT]}
const ACTIONS := ["left", "right", "up", "down", "jump", "light", "heavy", "special", "normal", "dash", "block"]
const PRESSED := ["jump", "light", "heavy", "special", "normal", "dash"]   # these count once per press
const ABOUT := {"left": "Left", "right": "Right", "up": "Up (launcher, aiming)", "down": "Down (sweep, drop)", "jump": "Jump", "light": "Light attack", "heavy": "Heavy attack or skill",
	"special": "Special / ultimate", "normal": "Special, saving the ultimate", "dash": "Dash / evade", "block": "Block / parry"}
const KEY_NAMES := {KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓", KEY_KP_ENTER: "Num Enter"}
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", TRIGGER + JOY_AXIS_TRIGGER_LEFT: "LT", TRIGGER + JOY_AXIS_TRIGGER_RIGHT: "RT"}
const DPAD := {"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN}
# per level: [fewest frames between decisions, most, chance to block, chance per frame to close a window, chance that a block can parry]
const LEVELS := [[22, 45, 0.12, 0.04, 0.05], [11, 24, 0.42, 0.07, 0.15], [5, 13, 0.75, 0.11, 0.3]]

const GLYPH_SEEN := 65   # frames before a character missile arrives in which the CPU starts nothing long

static var keys := KEYS.duplicate(true)   # as chosen in the options
static var pads := PAD.duplicate(true)    # for every gamepad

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
var cook := 0          # how long Larry will let this package build
var fooled := false    # by an edited config, right now
var fooled_at := 0
var level := 1
var forced_pad := -1   # tests only: read this device instead of the real ones

func _init(player_slot: int) -> void:
	slot = player_slot
	rng.randomize()

func key(k: Key) -> bool:
	return not deaf and Input.is_physical_key_pressed(k)

# Whatever is down right now does not count as newly pressed.
func swallow() -> void:
	for k in PRESSED:
		held[k] = true
	for k in DPAD.keys() + ["ok", "back", "start"]:
		menu_held[k] = true

func pad() -> int:
	if forced_pad >= 0:
		return forced_pad
	if not in_front():   # gamepads reach every window, also a second copy of the game
		return -1
	var pads := Input.get_connected_joypads()
	return pads[slot] if slot < pads.size() else -1

# What to call an attack button in on-screen prompts.
func glyph(action: String) -> String:
	return named(action).trim_prefix("Num ")

# The same in full: the first gamepad button for it, or the key.
func named(action: String) -> String:
	return pad_name(action).get_slice(" / ", 0) if pad() >= 0 else key_name(keys[slot][action])

# Is the window of the game the active one? On Wayland window_is_focused() can be wrong, but the events are right.
static var entered := false

static func in_front() -> bool:
	return entered if DisplayServer.get_name() == "Wayland" else DisplayServer.window_is_focused()

static func reset() -> void:
	keys = KEYS.duplicate(true)
	pads = PAD.duplicate(true)

static func key_name(k: int) -> String:
	if k == KEY_NONE:
		return "none"
	if KEY_NAMES.has(k):
		return KEY_NAMES[k]
	var numpad := k >= KEY_KP_MULTIPLY and k <= KEY_KP_9   # would be called End, Page Up and so on
	if not numpad and DisplayServer.get_name() != "headless":   # what is printed on it, also when the layout is not the American one
		k = DisplayServer.keyboard_get_keycode_from_physical(k as Key)
	return OS.get_keycode_string(k as Key).replace("Kp ", "Num ")

static func pad_name(action: String) -> String:
	return " / ".join(pads[action].map(func(b): return PAD_NAMES.get(b, "Button %d" % b))) if not pads[action].is_empty() else "none"

# Give an action another key. Whatever used that key before gets the old one, for both players:
# they share a keyboard. Only up and jump of one player may be the same. Returns what to tell the player.
static func bind_key(who: int, action: String, k: int) -> String:
	if k == KEY_T or k == KEY_F11:
		return "T opens the chat online, please pick another key" if k == KEY_T else "F11 is for fullscreen, please pick another key"
	var old: int = keys[who][action]
	var twin: String = {"up": "jump", "jump": "up"}.get(action, "")
	keys[who][action] = k
	if old == k:
		return ""
	if twin != "" and keys[who][twin] == old:   # that one keeps it
		old = KEY_NONE
	var moved := []
	for i in 2:
		for a in ACTIONS:
			if keys[i][a] == k and not (i == who and a in [action, twin]):
				keys[i][a] = old
				moved.append("%s%s is now %s" % ["Player %d: " % (i + 1) if i != who else "", ABOUT[a], key_name(old)])
	return ".  ".join(moved)

static func bind_pad(action: String, b: int) -> String:
	if not PAD_NAMES.has(b):
		return "This one can't be used, please pick another button"
	var old: Array = pads[action]
	if old == [b]:
		return ""
	pads[action] = [b]
	var moved := []
	for a in pads:
		if a != action and b in pads[a]:
			var left: Array = pads[a].filter(func(q): return q != b)
			pads[a] = left if not left.is_empty() else old.filter(func(q): return q != b).slice(0, 1)
			moved.append("%s is now %s" % [ABOUT[a], pad_name(a)])
	return ".  ".join(moved)

func on_pad(p: int, action: String) -> bool:
	return p >= 0 and pads[action].any(func(b): return Input.get_joy_axis(p, b - TRIGGER) > 0.4 if b >= TRIGGER else Input.is_joy_button_pressed(p, b))

func human() -> Dictionary:
	var mine: Dictionary = keys[slot]
	var x := float(key(mine.right)) - float(key(mine.left))
	var p := pad()
	if p >= 0:
		var stick := Input.get_joy_axis(p, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.25:
			x = stick
		x += float(Input.is_joy_button_pressed(p, DPAD.right)) - float(Input.is_joy_button_pressed(p, DPAD.left))
	# aim steers Kiki's line: the right stick, or the movement keys.
	var y := float(key(mine.up)) - float(key(mine.down))
	var aim := Vector2(x, y) if p < 0 else Vector2(Input.get_joy_axis(p, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(p, JOY_AXIS_RIGHT_Y))
	if p < 0 and y == 0.0:   # walking keys alone are too weak to steer the paper plane: they are held anyway
		aim *= 0.5
	if p >= 0:
		y -= Input.get_joy_axis(p, JOY_AXIS_LEFT_Y)
		y += float(Input.is_joy_button_pressed(p, DPAD.up)) - float(Input.is_joy_button_pressed(p, DPAD.down))
	var cmd := {"x": clampf(x, -1, 1), "y": clampf(y, -1, 1), "aim": aim, "block": key(mine.block) or on_pad(p, "block")}
	for k in PRESSED:   # "normal" always does the normal special, even when the ultimate is ready
		var down := key(mine[k]) or on_pad(p, k)
		cmd[k] = down and not held.get(k, false)
		held[k] = down
	cmd.hold_heavy = held.heavy   # Tux keeps bouncing
	cmd.hold = held.special or held.normal   # Larry compiles as long as it is down
	return cmd

# Newly pressed menu directions and buttons: left, right, up, down, ok, back, start.
func menu() -> Dictionary:
	var mine: Dictionary = keys[slot]
	var p := pad()
	var now := {}
	for d in DPAD:
		now[d] = key(mine[d]) or (slot == 0 and key(KEYS[1][d]) and Input.get_connected_joypads().is_empty() and not split)
		if p >= 0:
			var axis := JOY_AXIS_LEFT_X if d in ["left", "right"] else JOY_AXIS_LEFT_Y
			var push := Input.get_joy_axis(p, axis) * (1.0 if d in ["right", "down"] else -1.0)
			now[d] = now[d] or push > 0.55 or Input.is_joy_button_pressed(p, DPAD[d])
	now.ok = key(mine.light) or (slot == 0 and key(KEY_ENTER)) or (p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_A))
	now.back = key(mine.heavy) or (slot == 0 and key(KEY_BACKSPACE)) or (p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_B))
	now.start = (slot == 0 and key(KEY_ESCAPE)) or (p >= 0 and Input.is_joy_button_pressed(p, JOY_BUTTON_START))
	var fresh := {}
	for k in now:
		fresh[k] = now[k] and not menu_held.get(k, false)
	menu_held = now
	return fresh

var followed := -1
var deaf := false    # someone is typing: ignore the keyboard
var split := false   # true while two people share the keyboard in a menu

func cpu(me: Fighter, foe: Fighter, danger := []) -> Dictionary:
	if foe.alpha == 0 or foe.glimpse > 0:
		last_seen = foe.pos
		return look(me, foe, danger)
	# Nobody can see Wilber: it goes for his clone, or where he was last.
	var real := [foe.pos, foe.state, foe.vel]
	foe.pos = foe.marker if foe.marker != Vector2.INF else last_seen
	foe.state = "free"
	foe.vel = Vector2.ZERO
	var out := look(me, foe, danger)
	foe.pos = real[0]
	foe.state = real[1]
	foe.vel = real[2]
	return out

var last_seen := Vector2.ZERO

func look(me: Fighter, foe: Fighter, danger: Array) -> Dictionary:
	var cmd := walk(me, foe, think(me, foe, danger))
	if me.pledge > 0 and me.grounded and rng.randf() > [0.2, 0.08, 0.03][level]:   # mostly remembers the pledge
		for k in ["jump", "heavy", "special", "normal", "dash"]:
			cmd.erase(k)
	if foe.pounce > 0 and me.state == "free" and rng.randf() < [0.4, 0.7, 0.95][level]:   # do not provoke Pidgin
		for k in ["light", "heavy", "special", "normal"]:
			cmd.erase(k)
	if not me.removed.is_empty():   # works with what is left
		for k in ["light", "heavy"]:
			if k in me.removed and cmd.get(k, false) and me.state != "ult" and me.locks == 0 and me.asking == "":
				cmd.erase(k)
				cmd["heavy" if k == "light" else "light"] = true
		for k in ["dash", "block"]:
			if k in me.removed and not me.can_evade():
				cmd.erase(k)
	return misled(me, cmd) if me.mangled > 0 else cmd

# With Gnu's config a CPU gets some of its moves wrong, but like anyone it stops before an edge, and in
# the air it always finds its way back.
func misled(me: Fighter, cmd: Dictionary) -> Dictionary:
	if me.mangled % 20 == 0 or me.mangled > fooled_at:
		fooled = rng.randf() < [0.8, 0.6, 0.45][level]
	fooled_at = me.mangled
	if not fooled or not me.grounded:
		return me.against_config(cmd)
	var x: float = -cmd.get("x", 0.0)
	if absf(x) > 0.1 and me.arena.top_at(me.pos.x + signf(x) * 0.7, me.pos.y) == Arena.NONE:
		cmd.x = 0.0
	return cmd

# Fit a command to the map: stop at edges, hop gaps and walls, follow the foe up and down.
func walk(me: Fighter, foe: Fighter, cmd: Dictionary) -> Dictionary:
	if me.state != "free" or me.depth != 0.0 or me.locks > 0 or me.asking != "":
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
	if me.asking != "":   # types the password, now and then a wrong one
		if rng.randf() > [0.05, 0.09, 0.15][level]:
			return {}
		return {me.password[me.typed] if rng.randf() > 0.06 else Fighter.WALLET_KEYS[rng.randi() % 5]: true}
	if me.stolen > 0 and me.stolen < Duel.STOLEN - [22, 15, 9][level] and me.state == "free":   # looks behind
		return {"x": signf(foe.pos.x - me.pos.x)}
	if me.state == "attack" and me.move.get("act", "") == "blink":   # waits behind them for a moment
		return {"hold": rng.randf() > 0.06}
	if me.can_evade() and (me.combo >= 2 or me.state == "dizzy") and rng.randf() < [0.01, 0.03, 0.06][level]:
		return {"dash": true, "x": -signf(me.pos.x) if absf(me.pos.x) > 3.0 else 0.0}
	if me.grounded and me.floor in me.boards and me.state == "free" and me.arena.top_at(me.pos.x, me.pos.y) == Arena.NONE:
		return {"x": signf(me.arena.nearest(me.pos).x - me.pos.x), "jump": true}
	for s in me.boards:   # over a cube that is in the way
		if s.kind == "block" and me.grounded and me.state == "free" and me.pos.y < s.top and signf(s.mid() - me.pos.x) == signf(foe.pos.x - me.pos.x) and absf(s.mid() - me.pos.x) < 1.5 and absf(foe.pos.x - me.pos.x) > absf(s.mid() - me.pos.x):
			return {"x": signf(s.mid() - me.pos.x), "jump": true}
		if s.kind == "block" and not me.grounded and me.pos.y < s.top + 0.5 and me.state == "free" and absf(s.mid() - me.pos.x) < 1.6:
			return {"x": signf(foe.pos.x - me.pos.x), "jump": me.vel.y < 0.0 and me.air_jump}
	# Getting back to a floor beats everything else.
	if me.depth == 0.0 and not me.grounded and me.arena.top_at(me.pos.x, me.pos.y) == Arena.NONE:
		var goal := me.arena.nearest(me.pos + Vector2(me.vel.x * 0.3, 0))
		if me.id == "kiki" and me.vel.y < -2.0 and not me.air_jump and not me.drawn and "heavy" not in me.removed:   # paints herself something to stand on
			return {"x": signf(goal.x - me.pos.x), "y": 0.0, "heavy": true}
		if me.vel.y < -1.0 and not me.air_jump and me.charges > 0 and me.info.get("skill", {}).has("fly"):
			return {"x": signf(goal.x - me.pos.x), "y": 1.0, "heavy": true}
		return {"x": signf(goal.x - me.pos.x), "jump": me.vel.y < -1.0 and me.air_jump}
	if me.stuck > 0:   # licks, and kicks off before it is peeled off
		return {"heavy": true} if me.peel >= Geeko.PEELS - 2 or me.stuck < 20 else {"light": rng.randf() < 0.15}
	if foe.stuck > 0:
		return {"light": rng.randf() < [0.06, 0.1, 0.15][level], "x": signf(me.arena.nearest(me.pos, 1.0).x - me.pos.x)}
	if me.state == "ult":
		return me.ult.bot(rng, level) if me.ult else {}
	if me.arena.going >= 0 and rng.randf() < [0.5, 0.8, 1.0][level]:   # out of Wilber's selection
		var out := me.arena.way_out(me.pos.x)
		if out != 0.0:
			return {"x": out}
	if me.rolled > 0:   # nothing to do but run
		return {"x": -signf(foe.pos.x - me.pos.x), "jump": rng.randf() < 0.02}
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
	if me.state == "attack" and me.move.has("compile"):
		if me.built <= 1:
			cook = rng.randi_range(0, [50, 90, 130][level])
		return {"hold": me.built < cook and not (gap < 2.4 and foe.state in ["free", "dash", "attack"] and rng.randf() < [0.02, 0.08, 0.2][level])}
	if me.state == "attack" and me.move.has("pinball"):
		if me.built <= 1:
			cook = rng.randi_range(5, Fighter.BIGGEST)
		var under := me.arena.top_at(me.pos.x + me.vel.x * 0.35, me.pos.y) != Arena.NONE
		return {"hold": me.built < cook, "x": toward if under else signf(me.arena.nearest(me.pos).x - me.pos.x)}
	if me.crab > 0 and me.state == "free":   # small, and nearly harmless
		if gap < 0.9 and rng.randf() < 0.1:
			return {"light": true}
		return {"block": true} if gap < 2.0 and foe.state == "attack" and rng.randf() < lv[2] else {"x": -toward if absf(me.pos.x) < 5.0 else toward, "jump": rng.randf() < 0.03}
	if me.fish == 1 and me.grounded and rng.randf() < [0.05, 0.12, 0.25][level]:   # over the low ones
		return {"jump": true, "x": toward * 0.5}
	if me.fish == 2 and me.grounded and rng.randf() < [0.3, 0.7, 0.95][level]:   # and not into the high ones
		return {"light": gap < 1.4}
	if foe.spiky() and gap < 2.6:   # not with bare hands
		return {"block": true, "no_parry": true} if foe.frame > foe.move.startup else {"x": -toward}
	if foe.buried > 0 and gap < 2.5 and rng.randf() < [0.03, 0.08, 0.2][level]:   # off the bump
		return {"jump": true, "x": -toward}
	if me.state == "attack" and me.move.has("breath"):
		if me.built <= 1:
			cook = rng.randi_range([30, 45, 60][level], [140, 122, 112][level])   # an easy one burns himself now and then
		var far := foe.pos - me.pos
		return {"hold": me.built < cook and absf(far.x) < 3.8 and signf(far.x) == me.facing, "y": clampf(far.y / maxf(absf(far.x), 0.5) * 1.3, -1.0, 1.0)}
	if me.state == "attack" and me.move.has("nice") and me.frame <= me.move.startup:
		if me.built <= 1:
			cook = rng.randi_range(0, 45) if gap > 2.6 else 0
		return {"hold": me.built < cook and gap > 2.0}
	# Follow a landed hit with something stronger.
	if me.state == "attack" and me.connected and me.move.has("jump_cancel") and rng.randf() < 0.08 + level * 0.06:
		return {"jump": true}
	if me.state == "attack" and me.connected and me.move.has("tier") and me.move.tier < 3:
		if me.swings != followed:   # decide anew for each hit of a chain
			followed = me.swings
			follow = ""
		if follow == "":
			var r := rng.randf()
			follow = "light" if me.move.has("link") and r < 0.35 + level * 0.2 else "none" if r > 0.3 + level * 0.25 else ("heavy" if me.move.tier == 1 else "special")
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
	if me.can_root_ult() and me.state == "free" and (gap > 1.5 or me.id == "gnu") and (gap < 3.2 or me.id != "gnu") and rng.randf() < [0.02, 0.05, 0.1][level]:
		return {"special": true}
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
	if me.id == "konqi" and me.incoming and me.grounded and r < 0.4:   # back to where it came from
		plan = {"heavy": true, "y": 0.0}
	elif me.incoming and r < lv[2] + 0.15:
		plan = {"block": true}
		plan_left = 18
	elif (foe.state == "ult" and not foe.hidden and foe.depth == 0.0) or foe.locks > 0:   # punish openings
		plan = {"x": toward, "dash": gap > 3.0} if gap > 1.3 else {"heavy": true}
	elif foe.state == "attack" and gap < 2.6 and r < lv[2]:
		plan = {"block": true}
	elif foe.pos.y < -0.5 or foe.invuln > 20:
		plan = {"x": -signf(me.pos.x) * 0.5}
	elif me.meter >= Fighter.MAX_METER and me.grounded and "ultimate" not in me.removed:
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
	if "special" in me.removed or me.moved == "special":
		return false
	match me.lent if me.lent_left > 0 and me.id != "ferris" else Made.whose(me, "special"):
		"gnu": return gap > 1.8 and me.tools == 0
		"konqi": return gap < 2.8 and foe.pos.y - me.pos.y < 2.0
		"tux": return gap < 4.5 and gap > 1.0
		"wilber": return me.redo_left > 0 and foe.pos.distance_to(me.redo_to) < 1.4 or me.redo_left == 0 and me.past.size() > 100 and me.past[0][1] - me.hp >= 15
		"suzanne": return foe.grounded and me.cubed == Vector2.INF
		"xue": return gap > 1.8
		"larry": return gap > 2.6
		"puffy": return gap < 5.0
		"emule": return Files.count(me) >= [2, 3, 4][level] and gap > 1.3 and gap < 7.0
		"pidgin": return gap > 1.5
		"geeko": return gap > 0.8 and gap < 3.6 and foe.state != "attack"
		"ferris": return gap < 2.0 or me.loan == "special" and gap < 5.0
		"yumi": return gap < 1.7 and foe.state != "attack" if not me.desk else gap > 4.0
	return gap > 1.5 and gap < 6.0
