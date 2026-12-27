class_name Dummy
# What the training dummy does. The options are changed in the pause menu and kept between matches.
# It sends commands like any player; only the perfect parry is a flag on the fighter.

const DOES := ["Stands", "Walks", "Jumps", "Light attack", "Heavy attack", "Special", "Ultimate", "Fights back"]
const GUARDS := ["Off", "Always blocks", "Blocks after first hit", "Always parries", "Random"]
const AFTER := ["Nothing", "Evades", "Hits back"]
const REST := 40           # frames between two attacks or jumps

var does := 0
var guard := 0
var after := 0
var side := 1              # the way it walks
var wait := 0
var luck := 0              # random guard: what it does about the current attack, as in GUARDS
var threatened := false
var stunned := false
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()

# The menu entries, see App.menu().
func options() -> Array:
	return [
		[func(): return "Dummy: " + DOES[does], null, func(n): does = posmod(does + n, DOES.size())],
		[func(): return "Guard: " + GUARDS[guard], null, func(n): guard = posmod(guard + n, GUARDS.size())],
		[func(): return "After a hit: " + AFTER[after], null, func(n): after = posmod(after + n, AFTER.size())],
	]

func command(d: Duel, me: Fighter, foe: Fighter, brain: Controls) -> Dictionary:
	var what: String = DOES[does]
	d.boost[d.fighters.find(me)] = what != "Fights back"   # someone who fights plays by the normal rules
	var threat := foe.state in ["attack", "ult"] or me.incoming or me.glyph_in < 20
	if threat and not threatened:
		luck = [0, 1, 3][rng.randi() % 3]
	threatened = threat
	var how: int = luck if guard == 4 else guard
	if how == 2:
		how = 1 if d.loose <= Duel.COMBO_GAP else 0
	me.perfect = how == 3
	if d.phase != "fight":
		return {}
	if AFTER[after] == "Evades":
		if me.state in ["hit", "dizzy"]:
			me.evade = Fighter.EVADE_TIME   # as often as needed
			return {"dash": true}
	elif AFTER[after] == "Hits back":
		if me.state in ["hit", "dizzy", "blockstun"]:
			stunned = true
		elif stunned:
			stunned = false
			if me.state == "free":
				return {"light": true}
	if me.state == "ult":
		return me.ult.bot(rng, 2) if me.ult else {}
	var held := {"block": how > 0}
	if threat and how > 0:
		return held
	if what == "Fights back":
		return brain.cpu(me, foe, d.danger_for(me))
	if me.state != "free" or not me.grounded:
		return held
	wait -= 1
	var toward := signf(foe.pos.x - me.pos.x)
	match what:
		"Walks":
			var goes := -side if me.mangled > 0 else side
			if wait <= 0 or me.arena.top_at(me.pos.x + goes * 0.7, me.pos.y) == Arena.NONE or me.arena.wall(me.pos, goes):
				side = -side
				wait = REST * 2
			return {"x": float(side)}
		"Jumps":
			if wait <= 0:
				wait = REST
				return {"jump": true}
		"Light attack", "Heavy attack":
			if wait <= 0:
				wait = REST
				return {"light": true} if what == "Light attack" else {"heavy": true, "x": toward, "y": 0.0}
		"Special":
			if wait <= 0 and me.cooldown == 0:
				wait = REST
				return {"normal": true}
		"Ultimate":
			if wait <= 0 and (me.meter >= Fighter.MAX_METER or me.orbit > 0):
				wait = REST
				return {"special": true}
	return held
