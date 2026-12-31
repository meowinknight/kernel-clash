class_name Roster
# All character tuning lives here. Times are in 60 Hz frames, distances in metres.
# box = Rect2(forward offset, height, width, height) relative to the feet.
# Move extras: travel (speed held while active), rehit (frames between multi-hits),
# act (what a special does when it comes out, see Duel.perform), cooldown.
# class = shown on the select screen. skill = replaces heavy: for "aimed" ones in every direction, for the
# others only without up or down held. charges = uses before touching the ground again.
# says = a text in the fighter's colour that is typed at the hit and rises. link and chain = what the next light turns into. uncaught = can't be parried.
# pogo = how high it bounces off. nice = held down it gets faster and harder.
# swap = trades places with whoever it hits. interjects = goes on through one hit, and does more to a foe who is attacking.
# floats = leans into where it goes and sinks when it lands.
# effect = what a window effect does to the look of whoever it hits. both = hits on both sides. returns = sends shots back.
# breath = aimed with the stick, and goes on while the button is held: plasma, then too hot.
# frail = takes that much more damage. turns = faces the foe in the air too.
# Fighters of the Heavy class have no skill; their heavy is the big hit.
# reels = pulls in whoever it hits. sticks = stays on them, see Geeko.
# root = the ultimate while holding sudo, for those who have one: name and description.
# ults = names and descriptions; the ultimates themselves are in ultimates.gd.

static var ORDER := ["tux", "gnu", "konqi", "kiki", "suzanne", "wilber", "xue", "puffy", "emule", "pidgin", "larry", "yumi", "ferris", "geeko"]

static var shipped := ORDER.size()   # how many of them everyone has. The rest were made at home, see Made
static var mine := []
static var rigs := {}

static func rig(id: String) -> Dictionary:
	if rigs.is_empty():
		rigs = JSON.parse_string(FileAccess.get_file_as_string("res://characters/characters.json"))
	return rigs[id]

static func light(damage: int, startup: int, reach: float) -> Dictionary:
	return {"tier": 1, "pose": "punch", "startup": startup, "active": 3, "recovery": 10, "damage": damage, "stun": 17,
		"push": Vector2(3.2, 0), "box": Rect2(0.1, 0.5, reach, 0.9), "lunge": 1.8}

static func heavy(pose: String, damage: int, startup: int, reach: float) -> Dictionary:
	return {"tier": 2, "pose": pose, "startup": startup, "active": 4, "recovery": 20, "damage": damage, "stun": 27,
		"push": Vector2(8, 5.5), "box": Rect2(0.1, 0.2, reach, 1.4), "lunge": 4.0}

# Moves everyone has: up + heavy, down + heavy, and light and heavy in the air.
static func common(info: Dictionary) -> Dictionary:
	var hard: int = info.heavy.damage
	var moves := {
		"launcher": {"tier": 2, "pose": "uppercut", "startup": 9, "active": 5, "recovery": 24, "damage": hard - 4, "stun": 40,
			"push": Vector2(1, 13), "box": Rect2(0, 0.4, 1.1, 2.1), "jump_cancel": true},
		"sweep": {"tier": 2, "pose": "sweep", "startup": 8, "active": 4, "recovery": 20, "damage": hard - 5, "stun": 30,
			"push": Vector2(2.5, 4), "box": Rect2(0.1, 0, 1.55, 0.5), "lunge": 2.0, "guard": 20},
		"air_light": {"tier": 1, "pose": "kick", "startup": 4, "active": 12, "recovery": 8, "damage": info.light.damage, "stun": 18,
			"push": Vector2(3, 2), "box": Rect2(-0.1, -0.2, 1.2, 1.0), "air": true},
		"air_heavy": {"tier": 2, "pose": "dive", "startup": 9, "active": 10, "recovery": 14, "damage": hard - 3, "stun": 26,
			"push": Vector2(5, -9), "box": Rect2(-0.3, -0.6, 1.3, 1.3), "air": true},
	}
	if info.has("air_says"):
		moves.air_light.says = info.air_says
	if info.light.has("act"):   # shooters also shoot in the air
		moves.air_light = info.light
	moves.merge(info.get("extra", {}), true)
	return moves

static var DATA := {
	"tux": {"name": "TUX", "class": "Rushdown", "height": 1.65, "hover": 0.0, "color": Color(0.35, 0.75, 1.0), "speed": 5.6, "jump": 11.5,
		"waddles": true, "ults": [["Fork bomb", "A small Tux copies you. Every hit you land doubles them, up to 8. Then the OOM killer comes, and they blow up on the foe."], ["cat /dev/random", "5 characters circle Tux. Press special to shoot one: it goes up, locks on and dives. A parry sends it back, faster and harder."]],
		"root": ["rm -rf", "Pulse red. Land a hit before taking one, and the foe loses a random move for the round."],
		"special_name": "Belly slide", "about": "Slides on his belly, under projectiles. Hold for a better nice value: faster and harder. Jump gets out of it.",
		"light": light(5, 5, 1.1).merged({"says": "SIGTERM", "link": 1, "push": Vector2(2.4, 0)}, true), "air_says": "SIGINT", "heavy": heavy("kick", 11, 12, 1.4),
		"chain": [   # what light turns into after a hit
			{"tier": 1, "pose": "cast", "startup": 5, "active": 3, "recovery": 12, "damage": 4, "stun": 28, "push": Vector2(0.8, 0), "box": Rect2(0.1, 0.4, 1.3, 1.0), "lunge": 3.0, "says": "SIGSTOP", "link": 2},
			{"tier": 2, "pose": "uppercut", "startup": 9, "active": 4, "recovery": 24, "damage": 8, "stun": 34, "push": Vector2(4, 10), "box": Rect2(0.0, 0.2, 1.5, 1.6), "lunge": 4.0, "says": "SIGKILL", "uncaught": true}],
		"skill_name": "Pogo", "skill_about": "Bounce on a small Tux, straight down onto the foe. Hold to keep going. The third is a belly flop.",
		"skill": {"tier": 2, "pose": "pogo", "startup": 20, "active": 40, "recovery": 10, "damage": 10, "stun": 36, "push": Vector2(0.6, 2),
			"box": Rect2(-0.5, -0.15, 1.0, 0.8), "pogo": 11.5, "charges": 3},
		"flop": {"tier": 2, "pose": "flop", "startup": 20, "active": 40, "recovery": 20, "damage": 13, "stun": 32, "push": Vector2(7, 7),
			"box": Rect2(-0.9, -0.4, 1.8, 1.0), "pogo": 7.0},
		"special": {"pose": "slide", "startup": 11, "active": 26, "recovery": 18, "damage": 11, "stun": 28, "push": Vector2(4, 8.5),
			"box": Rect2(-0.3, 0, 1.3, 0.9), "travel": 12.5, "ducks": true, "nice": true, "cooldown": 75}},
	"gnu": {"name": "GNU", "class": "Heavy", "height": 1.75, "hover": 0.22, "color": Color(1.0, 0.72, 0.2), "speed": 5.2, "jump": 11.4,
		"floats": true,
		"ults": [["Copyleft", "Steer the GPL over the foe, light lets it fall. Hit by it they are licensed: for 8 seconds you use their special."], ["Emacs", "A random button appears. Press it within a second and the foe's config is edited: for 5 seconds they walk backwards and their buttons are mixed up."]],
		"root": ["shred", "A grab that cannot be blocked. 3 passes overwrite the foe's evade, guard and meter with nothing."],
		"special_name": "Coreutils and friends", "about": "Lobs 8 programs. Those that miss stay on the floor. Again: tar -c, they all fly back through the foe.",
		"light": light(5, 6, 1.7).merged({"pose": "grep", "says": "grep", "link": 1, "stun": 22, "push": Vector2(-3.4, 0)}, true),
		"heavy": heavy("horns", 14, 13, 1.5).merged({"interjects": true}),
		"skill_name": "Interjection", "skill_about": "A headbutt that goes on through one hit. More damage if it interrupts the foe.",
		"chain": [   # a pipe: pull them in, trade places, and away
			{"tier": 1, "pose": "sed", "startup": 6, "active": 3, "recovery": 12, "damage": 4, "stun": 28, "push": Vector2(0, 0), "box": Rect2(0.0, 0.4, 1.4, 1.1), "lunge": 2.0, "says": "| sed 's/you/me/'", "link": 2, "swap": true},
			{"tier": 2, "pose": "smash", "startup": 9, "active": 4, "recovery": 22, "damage": 8, "stun": 30, "push": Vector2(10, 6), "box": Rect2(0.0, 0.2, 1.5, 1.5), "lunge": 3.0, "says": "| awk"}],
		"special": {"pose": "cast", "startup": 12, "active": 26, "recovery": 14, "damage": 2, "stun": 13, "push": Vector2(1.2, 0), "act": "programs", "cooldown": 150}},
	"konqi": {"name": "KONQI", "class": "Heavy", "height": 1.8, "hover": 0.0, "color": Color(0.5, 0.95, 0.3), "speed": 5.0, "jump": 11.2,
		"ults": [["Popups", "3 windows cover the foe, who can't act until they are closed."], ["KWallet", "The foe's heavy and specials are locked for 6 seconds, or until they enter the password: one random button, 3 times."]],
		"root": ["DrKonqi", "For 5 seconds, the next hit crashes the foe: frozen until they are restarted or hit."],
		"special_name": "Fire breath", "about": "Aim it with the stick, hold to go on. After a second it is plasma, and after two he overheats.",
		"light": light(5, 6, 1.2).merged({"says": "Wobbly windows", "link": 1, "stun": 22, "effect": "wobble", "push": Vector2(1.8, 0)}, true),
		"heavy": heavy("tail", 13, 13, 1.4).merged({"box": Rect2(-1.45, 0.1, 2.9, 1.3), "active": 9, "lunge": 0.0, "both": true, "returns": true}, true),
		"skill_name": "Tail spin", "skill_about": "Hits on both sides, and sends shots back to whoever fired them.",
		"chain": [   # effects of KWin
			{"tier": 1, "pose": "cast", "startup": 6, "active": 3, "recovery": 12, "damage": 4, "stun": 30, "push": Vector2(0.6, 0), "box": Rect2(0.0, 0.3, 1.45, 1.1), "lunge": 3.0, "says": "Magic lamp", "link": 2, "effect": "lamp"},
			{"tier": 2, "pose": "smash", "startup": 10, "active": 4, "recovery": 22, "damage": 8, "stun": 34, "push": Vector2(6, 9), "box": Rect2(0.0, 0.1, 1.5, 1.6), "lunge": 4.0, "says": "Fall apart", "effect": "apart"}],
		"special": {"pose": "breath", "startup": 16, "active": 32, "recovery": 18, "damage": 3, "stun": 14, "push": Vector2(2.4, 0),
			"box": Rect2(0.3, 0.4, 2.9, 1.0), "breath": 2.5, "fire": true, "cooldown": 150}},
	"kiki": {"name": "KIKI", "class": "Zoner", "height": 1.8, "hover": 0.0, "color": Color(1.0, 0.45, 0.8), "speed": 6.0, "jump": 12.0,
		"ults": [["Cut", "Steer a line with the right stick. When it ends, it cuts whoever is on it."], ["Onion skin", "For 6 seconds a ghost does all you do, half a second later, and hits for half. A hit on you ends it."]],
		"root": ["Multibrush", "For 5 seconds, every stroke and paint throw is copied 6 times in a circle."],
		"special_name": "Wet paint", "about": "Red burns, blue slows, yellow stops jumps. The brush shows the next one. Two puddles mix.",
		"light": light(4, 5, 1.2).merged({"pose": "sketch", "says": "Sketch", "link": 1, "stun": 20, "effect": "sketch", "push": Vector2(1.8, 0)}, true), "heavy": heavy("swing", 10, 11, 1.75).merged({"says": "500 px", "effect": "splash"}),
		"chain": [   # how a painting is made
			{"tier": 1, "pose": "ink", "startup": 6, "active": 3, "recovery": 12, "damage": 2, "stun": 26, "push": Vector2(0.8, 0), "box": Rect2(0.0, 0.4, 1.3, 1.1), "lunge": 2.0, "says": "Line art", "link": 2, "effect": "lines"},
			{"tier": 2, "pose": "fill", "startup": 9, "active": 4, "recovery": 22, "damage": 6, "stun": 28, "push": Vector2(6.5, 5.5), "box": Rect2(0.0, 0.2, 1.35, 1.5), "lunge": 2.5, "says": "Fill", "effect": "fill"}],
		"skill_name": "Brush stroke", "skill_about": "Aim it. It stays, hurts, and wipes out shots. She can stand on flat ones. Close to the foe she swings a huge brush instead.",
		"skill": {"tier": 2, "pose": "throw", "startup": 10, "active": 1, "recovery": 21, "damage": 8, "stun": 22, "push": Vector2(5, 3),
			"act": "stroke", "aimed": true, "near": 1.9},
		"special": {"pose": "throw", "startup": 13, "active": 1, "recovery": 18, "damage": 5, "stun": 18, "push": Vector2(3, 2), "act": "paint", "cooldown": 190}},
	"suzanne": {"name": "SUZANNE", "class": "Builder", "posture": -0.12, "height": 1.65, "hover": 0.0, "color": Color(1.0, 0.55, 0.15), "speed": 5.4, "jump": 12.2,
		"ults": [["Primitives", "3 random shapes bounce around and hurt on contact."], ["Rigid body", "For 7 seconds the foe is a physics object: hits make them bounce, and every bounce hurts."]],
		"root": ["G, R, S", "Grab, rotate and scale the foe. Steer them anywhere, then let go."],
		"special_name": "Default cube", "about": "A cube rises under the foe and stays for 5 seconds as a block. Press again to delete it: it bursts.",
		"light": light(4, 5, 1.55).merged({"pose": "extrude", "says": "Extrude", "link": 1, "stun": 20, "push": Vector2(1.8, 0)}, true),
		"heavy": heavy("fist", 12, 13, 1.6).merged({"says": "S 3 Enter"}),
		"chain": [   # modeling
			{"tier": 1, "pose": "loop", "startup": 6, "active": 3, "recovery": 12, "damage": 3, "stun": 29, "push": Vector2(0.8, 0), "box": Rect2(0.0, 0.3, 1.4, 1.2), "lunge": 3.0, "says": "Loop cut", "link": 2, "effect": "loop"},
			{"tier": 2, "pose": "boolean", "startup": 9, "active": 4, "recovery": 22, "damage": 7, "stun": 32, "push": Vector2(6, 7.5), "box": Rect2(0.0, 0.2, 1.45, 1.6), "lunge": 3.0, "says": "Boolean", "effect": "boolean"}],
		"skill_name": "Primitive", "skill_about": "Place a shape. Whoever hits it sends it flying: balls bounce, cubes hit hard, cones are fast. Close to the foe it is a big fist.",
		"skill": {"tier": 2, "pose": "smash", "startup": 9, "active": 4, "recovery": 13, "damage": 6, "stun": 22, "push": Vector2(5, 2),
			"box": Rect2(0.1, 0.4, 1.1, 1.0), "act": "ball", "near": 1.7},
		"special": {"pose": "summon", "startup": 14, "active": 1, "recovery": 18, "damage": 12, "stun": 30, "push": Vector2(0, 11), "act": "cube", "cooldown": 130}},
	"wilber": {"name": "WILBER", "class": "Trickster", "height": 1.75, "hover": 0.0, "color": Color(0.75, 0.68, 0.5), "speed": 5.4, "jump": 11.5,
		"ults": [["Spill", "A huge bucket flies over the foe, tips and pours. Paint covers their view for 4 seconds, and the floor is slippery with it."], ["Color to alpha", "For 6 seconds Wilber is invisible: only his shadow stays, and hits show him for a moment."]],
		"root": ["Clear selection", "Selects a random third of the map and clears it until the round ends. Again: another third."],
		"special_name": "Undo", "about": "Goes back 2.5 seconds: old position, old health (up to 25). Press again within 3 seconds to redo: back again, with a hit.",
		"light": light(5, 5, 1.3).merged({"pose": "blur", "says": "Gaussian Blur", "link": 1, "stun": 20, "effect": "blur", "push": Vector2(2.4, 0)}, true),
		"heavy": heavy("erase", 13, 12, 1.6).merged({"says": "Eraser"}),
		"chain": [   # filters
			{"tier": 1, "pose": "smudge", "startup": 6, "active": 3, "recovery": 12, "damage": 3, "stun": 29, "push": Vector2(-1.6, 0), "box": Rect2(0.0, 0.4, 1.6, 1.1), "lunge": 2.0, "says": "Smudge", "link": 2, "effect": "smudge"},
			{"tier": 2, "pose": "invert", "startup": 9, "active": 4, "recovery": 22, "damage": 7, "stun": 32, "push": Vector2(8, 6), "box": Rect2(0.0, 0.2, 1.45, 1.5), "lunge": 3.0, "says": "Invert", "effect": "invert"}],
		"skill_name": "Clone stamp", "skill_about": "Leave a clone. Again: swap places, and it strikes. Close to the foe it is a huge eraser, with the stick away the clone.",
		"skill": {"tier": 2, "pose": "cast", "startup": 8, "active": 1, "recovery": 13, "damage": 11, "stun": 28, "push": Vector2(6, 6), "act": "clone", "near": 1.7},
		"special": {"pose": "cast", "startup": 12, "active": 1, "recovery": 10, "act": "undo", "cooldown": 360}},
	"xue": {"name": "XUE", "class": "Assassin", "height": 1.4, "hover": 0.0, "color": Color(0.3, 0.9, 0.95), "speed": 6.8, "jump": 12.4,
		"ults": [["Shadow", "Vanish and strike 4 times: left, right or up. The foe can block toward the shadow."], ["TTY3", "Press light 3 times to enter TTY3. Walk and heal there, then leap out at the login prompt."]],
		"root": ["Roll up", "The foe is rolled up for 4 seconds: flat, and only able to walk and jump."],
		"special_name": "Lightweight", "about": "Blinks behind the foe and strikes. Hold it to wait there, unseen, for up to a second.",
		"light": light(4, 5, 1.05).merged({"pose": "claw", "says": "Minimize", "link": 1, "stun": 20, "effect": "minimize", "push": Vector2(1.8, 0)}, true),
		"heavy": heavy("cursor", 10, 13, 1.75).merged({"says": "xkill"}), "weight": 1.35,
		"chain": [   # the buttons of a window
			{"tier": 1, "pose": "claw2", "startup": 5, "active": 3, "recovery": 12, "damage": 2, "stun": 28, "push": Vector2(0.8, 0), "box": Rect2(0.0, 0.2, 1.25, 1.2), "lunge": 3.5, "says": "Shade", "link": 2, "effect": "shade"},
			{"tier": 2, "pose": "close", "startup": 8, "active": 4, "recovery": 22, "damage": 4, "stun": 32, "push": Vector2(7.5, 6), "box": Rect2(0.0, 0.2, 1.35, 1.4), "lunge": 4.0, "says": "Close", "effect": "close"}], "frail": 1.15,
		"backstab": 1.35, "turns": true,
		"skill_name": "Slip through", "skill_about": "Flick and press: a dash any way, through the foe, who needs a moment to turn around. Hits from behind do more. Close to the foe, without a flick, it is a huge mouse pointer.",
		"skill": {"tier": 2, "pose": "dash", "startup": 5, "active": 8, "recovery": 12, "damage": 5, "stun": 24, "push": Vector2(0.5, 3),
			"box": Rect2(-0.6, 0, 1.2, 1.4), "fly": 17.0, "through": true, "aimed": true, "charges": 1, "near": 1.7},
		"special": {"pose": "claw", "startup": 13, "active": 5, "recovery": 19, "damage": 8, "stun": 24, "push": Vector2(6, 4),
			"box": Rect2(0.0, 0.2, 1.3, 1.2), "act": "blink", "cooldown": 130}},
	"puffy": {"name": "PUFFY", "class": "Heavy", "height": 1.5, "hover": 0.35, "color": Color(1.0, 0.9, 0.2), "speed": 4.9, "jump": 11.8,
		"ults": [["pledge()", "For 5 seconds the foe may only walk, block and use light attacks. Anything else is a violation and hurts."],
			["Hackathon", "A whole school of small Puffys swims across the map, row after row, while Puffy fights on. Jump over the low rows, stay down for the high ones."]],
		"root": ["pf: block all", "A firewall splits the map for 6 seconds. Only Puffy and his attacks get through."],
		"special_name": "Puff up", "about": "Hold it to grow into a ball of spikes, let go to bounce around. The stick steers. Whoever hits the ball up close hurts themselves.",
		"light": light(5, 5, 1.15).merged({"pose": "fin", "letter": "W", "link": 1, "stun": 21, "push": Vector2(1.8, 0)}, true),
		"heavy": heavy("belly", 13, 13, 1.4).merged({"says": "doas", "lunge": 5.0}, true), "weight": 0.8,
		"chain": [   # memory can be written or executed, never both
			{"tier": 1, "pose": "fin2", "startup": 6, "active": 3, "recovery": 13, "damage": 3, "stun": 25, "push": Vector2(1.2, 0), "box": Rect2(0.0, 0.3, 1.3, 1.2), "lunge": 3.5, "letter": "^", "link": 2},
			{"tier": 2, "pose": "bite", "startup": 8, "active": 4, "recovery": 21, "damage": 6, "stun": 30, "push": Vector2(7, 5), "box": Rect2(0.0, 0.2, 1.4, 1.4), "lunge": 4.5, "letter": "X"}],
		"skill_name": "ssh", "skill_about": "A tunnel: into the floor, and up again under the foe. Close to the foe, unless the stick points away, it is a belly slam.",
		"skill": {"tier": 2, "pose": "dig", "startup": 11, "active": 7, "recovery": 24, "damage": 9, "stun": 32, "push": Vector2(2, 10), "says": "ssh -L",
			"box": Rect2(-0.75, -0.2, 1.5, 2.1), "both": true, "tunnel": true, "near": 1.7},
		"special": {"pose": "puff", "startup": 10, "active": 26, "recovery": 1, "damage": 8, "stun": 24, "push": Vector2(5, 6), "both": true, "pinball": true,
			"box": Rect2(-0.8, -0.1, 1.6, 1.7), "cooldown": 150}},
	"emule": {"name": "EMULE", "class": "Heavy", "height": 1.8, "hover": 0.0, "color": Color(0.8, 0.6, 0.35), "speed": 5.5, "jump": 11.4,
		"ults": [["Peer to peer", "6 peers run in from both sides, each with a part of a file. It is put together over the foe, and falls. Whoever stops a peer makes it smaller."],
			["Shared folder", "Throws a folder at the foe. For 8 seconds everything is shared: half of the damage eMule takes, the foe takes too."]],
		"root": ["Queue rank", "For 5 seconds, every button the foe presses waits a second in the queue."],
		"special_name": "Open file", "about": "Every hit gets him one of 9 parts, being hit loses one. This opens what he has: 10 files, from untitled.part to gentoo.iso, and each does something else.",
		"light": light(5, 5, 1.2).merged({"pose": "headbutt", "says": "QR: 2947", "link": 1, "stun": 21, "push": Vector2(1.8, 0)}, true), "air_says": "Low ID",
		"heavy": heavy("buck", 15, 14, 1.75).merged({"says": "Connection lost", "stun": 34, "push": Vector2(12, 7), "lunge": 2.0}, true),
		"chain": [
			{"tier": 1, "pose": "hoof", "startup": 6, "active": 3, "recovery": 13, "damage": 3, "stun": 25, "push": Vector2(1.2, 0), "box": Rect2(0.0, 0.3, 1.35, 1.2), "lunge": 3.5, "says": "QR: 12", "link": 2},
			{"tier": 2, "pose": "hooves", "startup": 8, "active": 4, "recovery": 21, "damage": 6, "stun": 30, "push": Vector2(7, 5), "box": Rect2(0.0, 0.2, 1.45, 1.4), "lunge": 4.5, "says": "Downloading"}],
		"skill_name": "High ID", "skill_about": "Gallops at the foe, and one hit does not stop him. Close to the foe it is a kick with both hind legs, and the foe really flies.",
		"skill": {"tier": 2, "pose": "gallop", "startup": 11, "active": 34, "recovery": 18, "damage": 10, "stun": 30, "push": Vector2(7, 6), "says": "High ID",
			"box": Rect2(0.0, 0.2, 1.15, 1.4), "travel": 8.5, "firm": true, "near": 1.9},
		"special": {"pose": "throw", "startup": 12, "active": 1, "recovery": 17, "act": "open", "cooldown": 50}},
	"pidgin": {"name": "PIDGIN", "class": "Ranged", "height": 1.55, "hover": 0.0, "color": Color(0.72, 0.5, 0.9), "speed": 5.6, "jump": 10.4,
		"ults": [["Unread messages", "8 chat windows open around the foe, then fly in one by one. A hit closes them before that."],
			["Group chat", "For 8 seconds 4 old messengers join in: petals, dives, a runner and a falling #. Each one leaves after a single hit."]],
		"root": ["Buddy pounce", "For 5 seconds, whenever the foe attacks, Pidgin pounces first."],
		"special_name": "Smileys", "about": "Three :) chase the foe. With the stick up a :'( rains on them and makes them slow, with the stick down a >:( waits on the floor, and gets angrier.",
		"light": {"tier": 1, "pose": "punch", "startup": 7, "active": 1, "recovery": 20, "damage": 3, "stun": 12, "push": Vector2(2.5, 0), "act": "ping"},
		"slap": light(4, 5, 1.2).merged({"pose": "wing", "says": "hi", "link": 1, "stun": 21, "push": Vector2(1.8, 0)}, true),
		"chain": [
			{"tier": 1, "pose": "wing2", "startup": 6, "active": 3, "recovery": 13, "damage": 3, "stun": 25, "push": Vector2(1.2, 0), "box": Rect2(0.0, 0.3, 1.3, 1.2), "lunge": 3.5, "says": "you there?", "link": 2},
			{"tier": 2, "pose": "wings", "startup": 8, "active": 4, "recovery": 21, "damage": 6, "stun": 30, "push": Vector2(7, 5), "box": Rect2(0.0, 0.2, 1.4, 1.4), "lunge": 4.5, "says": "HELLO???"}],
		"heavy": heavy("nudge", 12, 12, 1.4).merged({"says": "Attention!", "effect": "nudge", "stun": 32, "push": Vector2(10, 6), "lunge": 6.0}, true), "weight": 1.2,
		"turns": true, "gravity": 0.62, "frail": 1.25,
		"skill_name": "Flap", "skill_about": "Fly any way, 3 times before landing. Close to the foe, unless the stick points away or up, it is a nudge that shakes them.",
		"skill": {"tier": 2, "pose": "flap", "startup": 3, "active": 1, "recovery": 8, "fly": 9.5, "aimed": true, "charges": 3, "near": 1.8},
		"special": {"pose": "throw", "startup": 13, "active": 1, "recovery": 16, "damage": 4, "stun": 16, "push": Vector2(2, 1), "act": "smiley", "cooldown": 230}},
	"larry": {"name": "LARRY", "class": "Paper", "height": 1.7, "hover": 0.0, "color": Color(0.62, 0.56, 0.95), "speed": 5.5, "jump": 11.0,
		"ults": [["USE flags", "A random boost for 5 seconds. 1 time in 6 it is a minus."]],
		"root": ["emerge -e @world", "Compiles another map, all of paper. The foe turns into a flat figure."],
		"special_name": "emerge", "about": "Hold to compile, let go to throw. The longer, the bigger.",
		"light": light(5, 6, 1.25).merged({"pose": "headbutt"}, true), "heavy": heavy("mule", 12, 12, 1.5),
		"weight": 1.3, "gravity": 0.72,
		"skill_name": "Paper plane", "skill_about": "Folds himself up and flies at the foe. Steer with the right stick.",
		"skill": {"tier": 2, "pose": "plane", "startup": 9, "active": 38, "recovery": 14, "damage": 9, "stun": 26, "push": Vector2(5, 4),
			"box": Rect2(-0.45, 0.2, 1.1, 1.0), "glide": 11.0, "steer": 0.075, "charges": 1},
		"special": {"pose": "emerge", "startup": 10, "active": 1, "recovery": 20, "compile": true, "cooldown": 110}},
	"yumi": {"name": "YUMI", "class": "Convergent", "height": 1.6, "hover": 0.16, "color": Color(1.0, 0.45, 0.2), "speed": 6.0, "jump": 11.6,
		"ults": [["OTA update", "Downloads while you fight. Getting hit sets it back, hitting speeds it up. At 100%: a blast, 15 health, and 8 seconds of more speed and damage."]],
		"root": ["fastboot flash", "A USB cable. Whoever it reaches is stuck in a bootloop, 3 times."],
		"special_name": "Convergence", "about": "Phone or desktop: big, slow and strong, and growing pushes the foe away. Shrinking dodges.",
		"light": light(3, 4, 1.15).merged({"pose": "tap", "says": "tap", "link": 1, "push": Vector2(2.0, 0), "stun": 19}, true), "air_says": "tap",
		"chain": [
			{"tier": 1, "pose": "swipe", "startup": 5, "active": 3, "recovery": 12, "damage": 4, "stun": 30, "push": Vector2(1.0, 0), "box": Rect2(0.0, 0.2, 1.45, 1.2), "lunge": 3.4, "says": "swipe", "link": 2},
			{"tier": 2, "pose": "press", "startup": 13, "active": 4, "recovery": 22, "damage": 8, "stun": 32, "push": Vector2(6, 8), "box": Rect2(0.0, 0.2, 1.55, 1.3), "lunge": 4.5, "says": "long press"}],
		"heavy": heavy("slab", 13, 13, 1.75).merged({"says": "1 new notification", "box": Rect2(-0.1, 0.0, 1.85, 1.9)}, true),
		"skill_name": "Edge swipe", "skill_about": "Slides and drags the foe along. Up close without a direction: a giant phone.",
		"skill": {"tier": 2, "pose": "edge", "startup": 9, "active": 22, "recovery": 18, "damage": 9, "stun": 30, "push": Vector2(4, 0),
			"box": Rect2(-0.1, 0.1, 1.15, 1.3), "travel": 12.5, "drags": true, "near": 1.9, "says": "swiped away"},
		"special": {"pose": "converge", "startup": 9, "active": 1, "recovery": 13, "act": "converge", "cooldown": 100}},
	"ferris": {"name": "FERRIS", "class": "Borrower", "height": 1.18, "hover": 0.0, "color": Color(1.0, 0.38, 0.14), "speed": 5.8, "jump": 11.6,
		"ults": [["Rewrite it in Rust", "The foe becomes a small crab for 5 seconds. #![forbid(unsafe_code)]: all it can do is walk, jump, dash, block and pinch for 2."]],
		"root": ["unsafe", "For 6 seconds, every hit is undefined behavior: something extra happens, and nobody knows what."],
		"special_name": "Borrow", "about": "Takes the foe's last move out of their hands: they can't use it for 8 seconds, or until you do. Again: use it, once.",
		"light": light(4, 5, 1.15).merged({"pose": "pinch", "says": "let", "link": 1, "stun": 21, "push": Vector2(1.8, 0), "box": Rect2(0.1, 0.3, 1.15, 0.8)}, true), "air_says": "let",
		"chain": [
			{"tier": 1, "pose": "pinch2", "startup": 6, "active": 3, "recovery": 12, "damage": 4, "stun": 28, "push": Vector2(1.0, 0), "box": Rect2(0.0, 0.3, 1.35, 1.0), "lunge": 3.4, "says": "let mut", "link": 2},
			{"tier": 2, "pose": "match", "startup": 9, "active": 4, "recovery": 22, "damage": 8, "stun": 32, "push": Vector2(7, 6), "box": Rect2(0.0, 0.1, 1.5, 1.4), "lunge": 4.0, "says": "match"}],
		"heavy": heavy("unwrap", 17, 14, 1.85).merged({"says": ".unwrap()", "unwraps": true, "stun": 32, "push": Vector2(10, 6.5)}, true),
		"special": {"pose": "borrow", "startup": 10, "active": 5, "recovery": 16, "damage": 3, "stun": 24, "push": Vector2(1.5, 0), "box": Rect2(0.0, 0.2, 1.8, 1.0), "lunge": 6.0,
			"borrows": true, "cooldown": 150}},
	"geeko": {"name": "GEEKO", "class": "Sticker", "height": 1.1, "hover": 0.0, "color": Color(0.25, 0.8, 0.72), "speed": 5.8, "jump": 11.8,
		"ults": [["Tumbleweed", "A rolling release: a tumbleweed rolls over the map 3 times, and each version is bigger. You fight on meanwhile."]],
		"root": ["snapper rollback", "Takes a snapshot of you. After 6 seconds you are back there. A knock-out before that takes you back with 1 health instead."],
		"special_name": "Sticker", "about": "Leaps and sticks to the foe. Light licks, heavy kicks off, jump lets go. They have to mash buttons to peel you off.",
		"light": light(4, 5, 1.35).merged({"pose": "lick", "says": "zypper ref", "link": 1, "stun": 21, "push": Vector2(1.8, 0)}, true), "air_says": "zypper ref",
		"chain": [
			{"tier": 1, "pose": "lick2", "startup": 6, "active": 3, "recovery": 12, "damage": 3, "stun": 28, "push": Vector2(0.8, 0), "box": Rect2(0.0, 0.2, 1.5, 1.1), "lunge": 3.0, "says": "zypper up", "link": 2},
			{"tier": 2, "pose": "lick3", "startup": 9, "active": 4, "recovery": 22, "damage": 8, "stun": 32, "push": Vector2(5, 9), "box": Rect2(0.0, 0.1, 1.55, 1.7), "lunge": 3.5, "says": "zypper dup"}],
		"heavy": heavy("whip", 13, 13, 1.75).merged({"says": "zypper rm", "push": Vector2(10, 6)}, true),
		"skill_name": "zypper in", "skill_about": "The tongue grabs the foe from afar and pulls them in. Up close it is a swing of the tail.",
		"skill": {"tier": 2, "pose": "tongue", "startup": 13, "active": 12, "recovery": 20, "damage": 5, "stun": 30, "push": Vector2(0, 0),
			"box": Rect2(0.3, 0.35, 4.7, 0.55), "reels": true, "near": 1.7},
		"special": {"pose": "leap", "startup": 9, "active": 34, "recovery": 16, "damage": 3, "stun": 10, "push": Vector2(0, 0), "box": Rect2(-0.4, 0.0, 1.2, 1.2),
			"sticks": true, "cooldown": 200}},
}
