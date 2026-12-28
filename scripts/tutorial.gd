class_name Tutorial
# Teaches the basics one by one. You are Gnu; Tux stands there, attacks or shoots, whatever the step needs.
# A step: [title, what to do, how often, what Tux does, does this frame count?]

const PAUSE := 70          # frames between a finished step and the next
const REST := 75           # frames between two of Tux's attacks

var app
var d: Duel
var me: Fighter
var foe: Fighter
var steps := []
var at := 0
var count := 0
var won := 0               # frames left of the check mark
var wait := 0
var sounds := []           # everything that happened in this frame
var before := {}           # the frame before this one
var seen := {}
var title: Label
var text: Label
var dots: Label

func begin(the_app) -> void:
	app = the_app
	var kept := [app.picks, app.ult_picks]
	app.mode = "tutorial"
	app.picks = [Roster.ORDER.find("gnu"), Roster.ORDER.find("tux")]
	app.ult_picks = [0, 1]
	app.start_match()
	app.picks = kept[0]
	app.ult_picks = kept[1]
	d = app.duel
	d.boost = [false, false]
	d.sound.connect(func(s): sounds.append(s))
	me = d.fighters[0]
	foe = d.fighters[1]
	steps = lessons()
	var box := Ui.panel(app.ui, Rect2(-430, -132, 860, 118), Ui.style(Color(Ui.INK, 0.9)), Vector2(0.5, 1))
	title = Ui.label(box, "", 26, Rect2(24, 6, 600, 38), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT)
	dots = Ui.label(box, "", 20, Rect2(636, 6, 200, 38), Vector2.ZERO, HORIZONTAL_ALIGNMENT_RIGHT, Color(0.7, 0.7, 0.7))
	text = Ui.label(box, "", 20, Rect2(24, 44, 812, 66), Vector2.ZERO, HORIZONTAL_ALIGNMENT_LEFT, Color(0.85, 0.85, 0.85))
	text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	go(0)

func key(action: String) -> String:
	return "[%s]" % app.controls[0].named(action)

func moves() -> String:
	return "the stick" if app.controls[0].pad() >= 0 else key("left") + " and " + key("right")

func with(way: String) -> String:
	return ("up" if way == "up" else "down") + " on the stick" if app.controls[0].pad() >= 0 else key(way)

func struck() -> bool: return foe.hp < before.hp
func new_state(f: Fighter, s: String, was: String) -> bool: return f.state == s and before[was] != s

func lessons() -> Array:
	return [
		["Walk", func(): return "Use %s to walk left and right." % moves(), 2, "", func():
			var side := signf(me.vel.x) if absf(me.vel.x) > 3.0 and me.state == "free" else 0.0
			if side == 0.0 or seen.has(side):
				return false
			seen[side] = true
			return true],
		["Jump", func(): return "Press %s to jump, and again in the air for a second jump." % key("jump"), 1, "", func(): return not me.grounded and not me.air_jump],
		["Light attack", func(): return "Walk up to Tux and hit him with %s. It is quick, but weak." % key("light"), 2, "", func(): return struck() and me.move.get("tier", 0) == 1],
		["Heavy attack", func(): return "%s is slower and hits much harder. Fighters with a class skill have it on this button." % key("heavy"), 1, "", func(): return struck() and me.move.get("tier", 0) == 2],
		["Launcher", func(): return "Hold %s and press %s to throw him into the air. With %s it is a sweep." % [with("up"), key("heavy"), with("down")], 1, "", func(): return struck() and is_same(me.move, me.extra.launcher)],
		["Combo", func(): return "A hit can be followed by something stronger before he recovers. Press %s, %s, %s quickly." % [key("light"), key("light"), key("heavy")], 1, "", func(): return struck() and foe.combo >= 3],
		["Special", func(): return "Press %s. Every fighter has another one. The white bar shows when it is ready again." % key("special"), 1, "", func(): return me.state == "attack" and me.move.get("act", "") == "programs"],
		["Block", func(): return "Hold %s while Tux attacks. It costs guard, the blue bar. If that is empty you are stunned." % key("block"), 2, "light", func(): return new_state(me, "blockstun", "mine") or "parry" in sounds],
		["Parry", func(): return "Now press %s just before he hits you, when he comes sliding. No damage, and he is stunned." % key("block"), 2, "slide", func(): return "parry" in sounds],
		["Evade", func(): return "Let Tux hit you, then press %s while you are flying. The bar below you has to be green." % key("dash"), 1, "launcher", func(): return me.evade < before.evade],
		["Ultimate", func(): return "The yellow bar is full, so %s is your ultimate now. Then steer the logo over him, and let it fall with %s." % [key("special"), key("light")], 1, "", func(): return "boom" in sounds],
		["Parry tennis", func(): return "Tux's characters go up, lock on and dive. Press %s just before one hits: it flies back." % key("block"), 2, "random", func(): return "parry" in sounds],
	]

func go(n: int) -> void:
	at = n
	count = 0
	won = 0
	wait = REST
	seen = {}
	if n == steps.size():
		title.text = "That's it!"
		text.text = "How to play in the main menu has all buttons again. Training is the place for trying things out."
		dots.text = ""
	remember()

func remember() -> void:
	before = {"hp": foe.hp, "mine": me.state, "evade": me.evade}
	sounds.clear()

func skip() -> void:
	app.close_pause()
	if at < steps.size():
		go(at + 1)

func pause_menu() -> Array:
	var rows := [[app.fixed("Resume"), app.close_pause], [app.fixed("Options"), app.pause_options], [app.fixed("Main menu"), app.show_title]]
	if at < steps.size():
		rows.insert(1, [app.fixed("Skip this step"), skip])
	else:
		rows.insert(1, [app.fixed("Start over"), func(): begin(app)])
		rows.insert(2, [app.fixed("Fight the CPU"), func(): app.show_select("cpu")])
	return rows

# After every frame of the fight.
func advance() -> void:
	if d.phase == "fight" and at < steps.size():
		var s: Array = steps[at]
		if won > 0:
			won -= 1
			if won == 0:
				go(at + 1)
				if at == steps.size():
					app.open_pause("Done!")
				return
		elif s[4].call():
			count += 1
			if count >= s[2]:
				won = PAUSE
		title.text = "%d. %s%s" % [at + 1, s[0], "   ✓" if won > 0 else ""]
		title.add_theme_color_override("font_color", Color(0.4, 1, 0.55) if won > 0 else Color.WHITE)
		text.text = s[1].call()
		dots.text = "%d / %d" % [count, s[2]] if s[2] > 1 else ""
	for f in d.fighters:   # nobody loses here
		f.hp = maxi(f.hp, 45)
	if me.state == "free" and me.frame > 60:
		me.evade = Fighter.EVADE_TIME
	me.meter = Fighter.MAX_METER if at < steps.size() and steps[at][0] == "Ultimate" else 0.0
	remember()

func foe_command() -> Dictionary:
	if d.phase != "fight" or at >= steps.size() or won > 0:
		return {}
	var what: String = steps[at][3]
	var gap := absf(me.pos.x - foe.pos.x)
	var toward := signf(me.pos.x - foe.pos.x)
	if foe.state != "free" or not foe.grounded or what == "":
		return {}
	wait -= 1
	var far: float = {"light": 1.0, "launcher": 0.9, "slide": 3.4, "random": 4.6}[what]
	var x := 0.0
	if absf(gap - far) > 0.25:
		x = toward * signf(gap - far)
		if foe.arena.top_at(foe.pos.x + x * 0.7, foe.pos.y) == Arena.NONE:
			x = 0.0
	if what == "random":
		var flying := d.things.any(func(t): return t.kind == "glyph" and not t.held)
		foe.meter = Fighter.MAX_METER if foe.orbit == 0 and not flying else 0.0
		if wait <= 0 and not flying and gap > 2.0:
			wait = REST
			return {"special": true}
	elif wait <= 0 and me.state == "free" and me.grounded and (gap < 1.25 if far < 2.0 else gap > 2.2 and gap < 4.5):
		wait = REST
		foe.cooldown = 0
		return {"light": {"light": true}, "launcher": {"heavy": true, "y": 1.0}, "slide": {"normal": true}}[what]
	return {"x": x}
