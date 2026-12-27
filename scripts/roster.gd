class_name Roster
# All character tuning lives here. Times are in 60 Hz frames, distances in metres.
# box = Rect2(forward offset, height, width, height) relative to the feet.
# Move extras: travel (speed held while active), rehit (frames between multi-hits),
# act (what a special does when it comes out, see Duel.perform), cooldown.
# class = shown on the select screen. skill = replaces heavy: for "aimed" ones in every direction, for the
# others only without up or down held. charges = uses before touching the ground again.
# frail = takes that much more damage. turns = faces the foe in the air too.
# Fighters of the Heavy class have no skill; their heavy is the big hit.
# root = the ultimate while holding sudo, for those who have one: name and description.
# ults = names and descriptions; the ultimates themselves are in ultimates.gd.

const ORDER := ["tux", "gnu", "konqi", "kiki", "suzanne", "wilber", "xue", "puffy", "emule", "pidgin", "larry"]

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
	if info.light.has("act"):   # shooters also shoot in the air
		moves.air_light = info.light
	return moves

static var DATA := {
	"tux": {"name": "TUX", "class": "Rushdown", "height": 1.65, "hover": 0.0, "color": Color(0.35, 0.75, 1.0), "speed": 5.6, "jump": 11.5,
		"ults": [["Boot sequence", "Press light 3 times. Each press sends out a small Tux."], ["cat /dev/random", "5 characters circle Tux. Press special to shoot one: it goes up, locks on and dives. A parry sends it back, faster and harder."]],
		"root": ["rm -rf", "Pulse red. Land a hit before taking one, and the foe loses a random move for the round."],
		"special_name": "Belly slide", "about": "Slides across the stage on his belly, under projectiles.",
		"light": light(5, 5, 1.1), "heavy": heavy("kick", 11, 12, 1.4),
		"skill_name": "Pogo", "skill_about": "Hop onto the foe, bounce off, go again.",
		"skill": {"tier": 2, "pose": "dive", "startup": 6, "active": 40, "recovery": 10, "damage": 10, "stun": 26, "push": Vector2(2.5, 3),
			"box": Rect2(-0.4, -0.5, 1.5, 1.3), "hop": Vector2(8, 6.5), "charges": 3},
		"special": {"pose": "slide", "startup": 11, "active": 26, "recovery": 18, "damage": 11, "stun": 28, "push": Vector2(4, 8.5),
			"box": Rect2(-0.3, 0, 1.3, 0.9), "travel": 12.5, "ducks": true, "cooldown": 75}},
	"gnu": {"name": "GNU", "class": "Heavy", "height": 1.75, "hover": 0.22, "color": Color(1.0, 0.72, 0.2), "speed": 5.2, "jump": 11.4,
		"ults": [["Copyleft", "Meditate and mash light 3 times: the GPL falls on the foe."], ["Emacs", "A random button appears. Press it within a second and the foe's config is edited: for 5 seconds they walk backwards and their buttons are mixed up."]],
		"root": ["shred", "A grab that cannot be blocked. 3 passes overwrite the foe's evade, guard and meter with nothing."],
		"special_name": "Coreutils and friends", "about": "Lobs a volley of small GNU programs.",
		"light": light(6, 5, 1.3), "heavy": heavy("headbutt", 14, 13, 1.5),
		"special": {"pose": "cast", "startup": 12, "active": 26, "recovery": 14, "damage": 2, "stun": 13, "push": Vector2(1.2, 0), "act": "programs", "cooldown": 150}},
	"konqi": {"name": "KONQI", "class": "Heavy", "height": 1.8, "hover": 0.0, "color": Color(0.5, 0.95, 0.3), "speed": 5.0, "jump": 11.2,
		"ults": [["Popups", "3 windows cover the foe, who can't act until they are closed."]],
		"root": ["DrKonqi", "For 5 seconds, the next hit crashes the foe: frozen until they are restarted or hit."],
		"special_name": "Fire breath", "about": "Breathes a stream of fire that hits again and again.",
		"light": light(5, 6, 1.15), "heavy": heavy("smash", 13, 14, 1.4),
		"special": {"pose": "breath", "startup": 16, "active": 40, "recovery": 18, "damage": 3, "stun": 14, "push": Vector2(2.4, 0),
			"box": Rect2(0.3, 0.4, 2.9, 1.0), "rehit": 8, "fire": true, "cooldown": 150}},
	"kiki": {"name": "KIKI", "class": "Zoner", "height": 1.8, "hover": 0.0, "color": Color(1.0, 0.45, 0.8), "speed": 6.0, "jump": 12.0,
		"ults": [["Cut", "Steer a line with the right stick. When it ends, it cuts whoever is on it."]],
		"root": ["Multibrush", "For 5 seconds, every stroke and paint throw is copied 6 times in a circle."],
		"special_name": "Wet paint", "about": "Throws paint that leaves a puddle: it slows and stings anyone standing in it.",
		"light": light(4, 5, 1.1), "heavy": heavy("kick", 10, 12, 1.4),
		"skill_name": "Brush stroke", "skill_about": "Aim it. It stays, hurts, and wipes out shots.",
		"skill": {"tier": 2, "pose": "throw", "startup": 10, "active": 1, "recovery": 21, "damage": 8, "stun": 22, "push": Vector2(5, 3),
			"act": "stroke", "aimed": true},
		"special": {"pose": "throw", "startup": 13, "active": 1, "recovery": 18, "damage": 5, "stun": 18, "push": Vector2(3, 2), "act": "paint", "cooldown": 190}},
	"suzanne": {"name": "SUZANNE", "class": "Builder", "posture": -0.12, "height": 1.65, "hover": 0.0, "color": Color(1.0, 0.55, 0.15), "speed": 5.4, "jump": 12.2,
		"ults": [["Primitives", "3 random shapes bounce around and hurt on contact."]],
		"root": ["G, R, S", "Grab, rotate and scale the foe. Steer them anywhere, then let go."],
		"special_name": "Default cube", "about": "Adds a cube under the foe. Watch the outline and move!",
		"light": light(5, 5, 1.25), "heavy": heavy("smash", 12, 13, 1.45),
		"skill_name": "Primitive", "skill_about": "Place a shape. Whoever hits it sends it flying.",
		"skill": {"tier": 2, "pose": "smash", "startup": 9, "active": 4, "recovery": 13, "damage": 6, "stun": 22, "push": Vector2(5, 2),
			"box": Rect2(0.1, 0.4, 1.1, 1.0), "act": "ball"},
		"special": {"pose": "summon", "startup": 14, "active": 1, "recovery": 18, "damage": 12, "stun": 30, "push": Vector2(0, 11), "act": "cube", "cooldown": 130}},
	"wilber": {"name": "WILBER", "class": "Trickster", "height": 1.75, "hover": 0.0, "color": Color(0.75, 0.68, 0.5), "speed": 5.4, "jump": 11.5,
		"ults": [["Spill", "Paint falls on the foe and covers their view for 3 seconds."]],
		"root": ["Clear selection", "Selects a random third of the map and clears it until the round ends. Again: another third."],
		"special_name": "Undo", "about": "Goes back 2.5 seconds: old position, old health (up to 25).",
		"light": light(6, 5, 1.2), "heavy": heavy("kick", 13, 12, 1.5),
		"skill_name": "Clone stamp", "skill_about": "Leave a clone. Again: swap places, and it strikes.",
		"skill": {"tier": 2, "pose": "cast", "startup": 8, "active": 1, "recovery": 13, "damage": 11, "stun": 28, "push": Vector2(6, 6), "act": "clone"},
		"special": {"pose": "cast", "startup": 12, "active": 1, "recovery": 10, "act": "undo", "cooldown": 360}},
	"xue": {"name": "XUE", "class": "Assassin", "height": 1.4, "hover": 0.0, "color": Color(0.3, 0.9, 0.95), "speed": 6.8, "jump": 12.4,
		"ults": [["Shadow", "Vanish and strike 4 times: left, right or up. The foe can block toward the shadow."], ["TTY3", "Press light 3 times to enter TTY3. Walk and heal there, then leap out at the login prompt."]],
		"root": ["Roll up", "The foe is rolled up for 4 seconds: flat, and only able to walk and jump."],
		"special_name": "Lightweight", "about": "Blinks behind the foe and strikes.",
		"light": light(4, 5, 1.0), "heavy": heavy("headbutt", 10, 10, 1.3), "weight": 1.35, "frail": 1.15,
		"backstab": 1.35, "turns": true,
		"skill_name": "Slip through", "skill_about": "Dash any way, through the foe. Hits from behind do more.",
		"skill": {"tier": 2, "pose": "dash", "startup": 5, "active": 8, "recovery": 12, "damage": 5, "stun": 24, "push": Vector2(0.5, 3),
			"box": Rect2(-0.6, 0, 1.2, 1.4), "fly": 17.0, "through": true, "aimed": true, "charges": 1},
		"special": {"pose": "punch", "startup": 13, "active": 5, "recovery": 19, "damage": 8, "stun": 24, "push": Vector2(6, 4),
			"box": Rect2(0.0, 0.2, 1.3, 1.2), "act": "blink", "cooldown": 130}},
	"puffy": {"name": "PUFFY", "class": "Heavy", "height": 1.5, "hover": 0.35, "color": Color(1.0, 0.9, 0.2), "speed": 4.9, "jump": 11.8,
		"ults": [["pledge()", "For 5 seconds the foe may only walk, block and use light attacks. Anything else is a violation and hurts."]],
		"root": ["pf: block all", "A firewall splits the map for 6 seconds. Only Puffy and his attacks get through."],
		"special_name": "Puff up", "about": "Blows up into a ball of spikes that hits on every side. Hard to push around.",
		"light": light(5, 5, 1.1), "heavy": heavy("headbutt", 12, 13, 1.35), "weight": 0.8,
		"special": {"pose": "puff", "startup": 10, "active": 14, "recovery": 18, "damage": 11, "stun": 26, "push": Vector2(6, 7),
			"box": Rect2(-1.25, -0.2, 2.5, 2.2), "cooldown": 120}},
	"emule": {"name": "EMULE", "class": "Heavy", "height": 1.8, "hover": 0.0, "color": Color(0.8, 0.6, 0.35), "speed": 5.5, "jump": 11.4,
		"ults": [["Peer to peer", "6 peers connect and run in from both sides."]],
		"root": ["Queue rank", "For 5 seconds, every button the foe presses waits a second in the queue."],
		"special_name": "Donkey kick", "about": "Slow, but it sends the foe flying.",
		"light": light(6, 5, 1.25), "heavy": heavy("smash", 14, 11, 1.5),
		"special": {"pose": "kick", "startup": 13, "active": 5, "recovery": 20, "damage": 15, "stun": 34, "push": Vector2(12, 7),
			"box": Rect2(0.1, 0.2, 1.7, 1.3), "lunge": 6.0, "cooldown": 120}},
	"pidgin": {"name": "PIDGIN", "class": "Ranged", "height": 1.55, "hover": 0.0, "color": Color(0.72, 0.5, 0.9), "speed": 5.6, "jump": 10.4,
		"ults": [["Unread messages", "8 messages pop up around the foe, then fly in one by one."]],
		"root": ["Buddy pounce", "For 5 seconds, whenever the foe attacks, Pidgin pounces first."],
		"special_name": "Instant messages", "about": "3 homing messages. They can be hit away.",
		"light": {"tier": 1, "pose": "punch", "startup": 7, "active": 1, "recovery": 22, "damage": 3, "stun": 12, "push": Vector2(2.5, 0), "act": "ping"},
		"heavy": heavy("kick", 11, 12, 1.35), "weight": 1.2,
		"turns": true, "gravity": 0.62, "frail": 1.25,
		"skill_name": "Flap", "skill_about": "Fly any way, 3 times before landing.",
		"skill": {"tier": 2, "pose": "flap", "startup": 3, "active": 1, "recovery": 8, "fly": 9.5, "aimed": true, "charges": 3},
		"special": {"pose": "throw", "startup": 13, "active": 1, "recovery": 16, "damage": 4, "stun": 16, "push": Vector2(2, 1), "act": "homing", "cooldown": 260}},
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
}
