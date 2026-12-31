class_name Rig
extends Node3D
# Poses a character's skeleton from code. A pose is a set of directions in body space
# (+Z forward, +Y up, +X the character's left), blended every frame.

const BASE := {
	"lean": Vector3(0.08, 0, 0), "head": Vector3.ZERO, "drop": 0.0, "tilt": 0.0, "size": 1.0,
	"ul": Vector3(0.45, -0.8, 0.45), "fl": Vector3(-0.1, 0.5, 1), "ur": Vector3(-0.45, -0.9, 0.2), "fr": Vector3(0.1, 0.6, 1),
	"sl": 1.0, "sr": 1.0, "kick": 1.0,
	"tl": Vector3(0.12, -1, 0.45), "cl": Vector3(0.08, -1, -0.15), "tr": Vector3(-0.12, -1, 0.05), "cr": Vector3(-0.08, -1, -0.5),
}
const SPREAD := {"ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.5, 0.2), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.5, 0.2)}
const POSES := {
	"idle": {},
	"menu": {"lean": Vector3.ZERO, "ul": Vector3(0.5, -1, 0), "fl": Vector3(0.2, -0.7, 0.6), "ur": Vector3(-0.5, -1, 0), "fr": Vector3(-0.2, -0.7, 0.6),
		"tl": Vector3(0.1, -1, 0.05), "cl": Vector3(0.05, -1, -0.05), "tr": Vector3(-0.1, -1, 0.05), "cr": Vector3(-0.05, -1, -0.05)},
	"air": {"ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.5, 0.2), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.5, 0.2),
		"tl": Vector3(0.1, -0.5, 1), "cl": Vector3(0.1, -1, -0.3), "tr": Vector3(-0.1, -1, 0.1), "cr": Vector3(-0.1, -0.6, -1)},
	"dash": {"lean": Vector3(0.5, 0, 0), "ul": Vector3(0.5, -0.4, -1), "fl": Vector3(0.2, -0.3, -1), "ur": Vector3(-0.5, -0.4, -1), "fr": Vector3(-0.2, -0.3, -1),
		"tl": Vector3(0.1, -0.6, 1), "tr": Vector3(-0.1, -0.7, -0.8), "cr": Vector3(-0.1, -0.2, -1)},
	"block": {"lean": Vector3(-0.12, 0, 0), "head": Vector3(0.25, 0, 0), "drop": 0.08,
		"ul": Vector3(0.3, 0.1, 1), "fl": Vector3(-0.5, 1, 0.4), "ur": Vector3(-0.3, 0.1, 1), "fr": Vector3(0.5, 1, 0.4)},
	"hit": {"lean": Vector3(-0.45, 0, 0), "head": Vector3(-0.4, 0, 0),
		"ul": Vector3(0.8, 0.1, 0.8), "fl": Vector3(0.6, 0.3, 1), "ur": Vector3(-0.8, 0.1, 0.8), "fr": Vector3(-0.6, 0.3, 1)},
	"dizzy": {"lean": Vector3(0.35, 0, 0), "head": Vector3(0.4, 0, 0.2), "ul": Vector3(0.3, -1, 0.3), "fl": Vector3(0, -1, 0.3), "ur": Vector3(-0.3, -1, 0.3), "fr": Vector3(0, -1, 0.3)},
	"ko": {"tilt": -1.45, "ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.3, 0), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.3, 0)},
	"win": {"lean": Vector3(-0.1, 0, 0), "head": Vector3(-0.2, 0, 0),
		"ul": Vector3(0.7, 1, 0.1), "fl": Vector3(0.2, 1, 0), "ur": Vector3(-0.7, 1, 0.1), "fr": Vector3(-0.2, 1, 0)},
	"punch_wind": {"lean": Vector3(0, -0.5, 0), "ur": Vector3(-0.6, -0.3, -0.8), "fr": Vector3(-0.1, 0, 1)},
	"punch": {"lean": Vector3(0.2, 0.55, 0), "ur": Vector3(-0.25, 0.1, 1), "fr": Vector3(-0.2, 0.1, 1), "sr": 1.5},
	"kick_wind": {"lean": Vector3(-0.1, -0.3, 0), "tr": Vector3(-0.1, -0.7, -0.8), "cr": Vector3(0, -0.4, -1)},
	"kick": {"lean": Vector3(-0.5, 0.3, 0), "tr": Vector3(-0.1, 0.3, 1), "cr": Vector3(-0.1, 0.35, 1), "kick": 1.4,
		"ul": Vector3(1, 0.2, -0.2), "fl": Vector3(1, 0.4, 0), "ur": Vector3(-1, 0.2, -0.2), "fr": Vector3(-1, 0.4, 0)},
	"headbutt_wind": {"lean": Vector3(-0.4, 0, 0), "head": Vector3(-0.3, 0, 0)},
	"headbutt": {"lean": Vector3(0.75, 0, 0), "head": Vector3(0.5, 0, 0),
		"ul": Vector3(0.6, -0.3, -1), "fl": Vector3(0.4, -0.2, -1), "ur": Vector3(-0.6, -0.3, -1), "fr": Vector3(-0.4, -0.2, -1)},
	# Gnu: the whole head with the horns goes back, and then down and forward
	"horns_wind": {"lean": Vector3(-0.3, 0, 0), "head": Vector3(-0.35, 0, 0), "ul": Vector3(0.7, -0.5, 0.5), "ur": Vector3(-0.7, -0.5, 0.5)},
	"horns": {"lean": Vector3(1.0, 0, 0), "head": Vector3(0.7, 0, 0),
		"ul": Vector3(0.7, -0.2, -1), "fl": Vector3(0.5, 0, -1), "ur": Vector3(-0.7, -0.2, -1), "fr": Vector3(-0.5, 0, -1)},
	"tail_wind": {"lean": Vector3(0.1, -0.6, 0), "drop": 0.12, "ul": Vector3(0.9, 0, 0.3), "fl": Vector3(1, 0.2, 0.3), "ur": Vector3(-0.5, -0.4, 0.6), "fr": Vector3(0.4, 0, 1)},
	"tail": {"lean": Vector3(0.4, 0.3, 0), "drop": 0.08, "head": Vector3(-0.3, 0, 0), "ul": Vector3(1, 0.1, 0), "fl": Vector3(1, 0.2, 0), "ur": Vector3(-1, 0.1, 0), "fr": Vector3(-1, 0.2, 0)},
	"grep_wind": {"lean": Vector3(-0.1, -0.4, 0), "ur": Vector3(-0.6, 0, -0.5), "fr": Vector3(-0.1, 0.5, 1)},
	"grep": {"lean": Vector3(0.35, 0.5, 0), "ur": Vector3(-0.1, 0.15, 1), "fr": Vector3(0.1, 0.1, 1), "sr": 1.7},
	"sed_wind": {"lean": Vector3(0, 0.5, 0), "ul": Vector3(-0.4, 0, 1), "fl": Vector3(-1, 0, 0.3), "ur": Vector3(-1, 0, 0.4), "fr": Vector3(-0.6, 0.2, 0.8)},
	"sed": {"lean": Vector3(0.1, -0.7, 0), "ul": Vector3(1, 0.1, 0.5), "fl": Vector3(1, 0.2, 0.2), "ur": Vector3(0.3, 0, 1), "fr": Vector3(1, 0, 0.5), "sl": 1.3, "sr": 1.3},
	"smash_wind": {"lean": Vector3(-0.35, 0, 0), "ul": Vector3(0.4, 1, -0.3), "fl": Vector3(0, 1, -0.5), "ur": Vector3(-0.4, 1, -0.3), "fr": Vector3(0, 1, -0.5), "sl": 1.2, "sr": 1.2},
	"smash": {"lean": Vector3(0.6, 0, 0), "ul": Vector3(0.2, -0.3, 1), "fl": Vector3(0, -0.4, 1), "ur": Vector3(-0.2, -0.3, 1), "fr": Vector3(0, -0.4, 1), "sl": 1.45, "sr": 1.45},
	# Xue: one paw, the other one, both together, and a huge mouse pointer
	"claw_wind": {"lean": Vector3(0, -0.6, 0), "ur": Vector3(-0.5, 0.9, -0.3), "fr": Vector3(-0.1, 1, 0.1)},
	"claw": {"lean": Vector3(0.4, 0.6, 0), "ur": Vector3(0.1, -0.3, 1), "fr": Vector3(0.3, -0.5, 1), "sr": 1.45, "ul": Vector3(0.7, -0.4, -0.6), "tl": Vector3(0.1, -0.8, 0.7), "tr": Vector3(-0.1, -0.8, -0.6)},
	"claw2_wind": {"lean": Vector3(0, 0.6, 0), "ul": Vector3(0.5, 0.9, -0.3), "fl": Vector3(0.1, 1, 0.1)},
	"claw2": {"lean": Vector3(0.45, -0.6, 0), "ul": Vector3(-0.1, -0.4, 1), "fl": Vector3(-0.3, -0.6, 1), "sl": 1.45, "ur": Vector3(-0.7, -0.4, -0.6), "tr": Vector3(-0.1, -0.8, 0.7), "tl": Vector3(0.1, -0.8, -0.6)},
	"close_wind": {"lean": Vector3(-0.2, 0, 0), "drop": 0.1, "ul": Vector3(1, 0.6, 0.1), "fl": Vector3(0.8, 0.8, 0.3), "ur": Vector3(-1, 0.6, 0.1), "fr": Vector3(-0.8, 0.8, 0.3)},
	"close": {"lean": Vector3(0.55, 0, 0), "ul": Vector3(-0.35, -0.1, 1), "fl": Vector3(-0.7, -0.2, 0.8), "ur": Vector3(0.35, -0.1, 1), "fr": Vector3(0.7, -0.2, 0.8), "sl": 1.4, "sr": 1.4, "tl": Vector3(0.1, -0.7, 0.8), "tr": Vector3(-0.1, -0.7, -0.7)},
	"cursor_wind": {"lean": Vector3(-0.4, 0, 0), "ul": Vector3(0.3, 1, -0.3), "fl": Vector3(-0.2, 1, -0.6), "ur": Vector3(-0.3, 1, -0.3), "fr": Vector3(0.2, 1, -0.6), "sl": 1.2, "sr": 1.2, "tl": Vector3(0.1, -0.5, 1)},
	"cursor": {"lean": Vector3(0.75, 0, 0), "drop": 0.05, "ul": Vector3(0.2, -0.1, 1), "fl": Vector3(-0.2, -0.2, 1), "ur": Vector3(-0.2, -0.1, 1), "fr": Vector3(0.2, -0.2, 1), "sl": 1.4, "sr": 1.4,
		"tl": Vector3(0.1, -0.7, 0.8), "tr": Vector3(-0.1, -0.7, -0.7)},
	# Wilber: wipes across, reaches out and drags back, throws both arms open, and an eraser in both hands
	"blur_wind": {"lean": Vector3(0, -0.6, 0), "ur": Vector3(-1, 0.3, -0.2), "fr": Vector3(-0.5, 0.8, 0.4), "ul": Vector3(0.5, -0.4, 0.6)},
	"blur": {"lean": Vector3(0.25, 0.6, 0), "ur": Vector3(0.2, 0.15, 1), "fr": Vector3(0.5, 0.05, 0.9), "sr": 1.35, "ul": Vector3(0.7, -0.4, -0.5), "tl": Vector3(0.1, -0.8, 0.6), "tr": Vector3(-0.1, -0.8, -0.5)},
	"smudge_wind": {"lean": Vector3(0.45, 0.3, 0), "ur": Vector3(-0.1, 0.2, 1), "fr": Vector3(0, 0.1, 1), "sr": 1.6, "tl": Vector3(0.1, -0.7, 0.8)},
	"smudge": {"lean": Vector3(-0.25, -0.5, 0), "ur": Vector3(-0.6, -0.3, 0.3), "fr": Vector3(0, 0.3, 1), "sr": 1.1, "ul": Vector3(0.5, 0, 0.8), "tr": Vector3(-0.1, -0.8, -0.6), "cr": Vector3(-0.1, -0.8, -0.4)},
	"invert_wind": {"lean": Vector3(0.3, 0, 0), "drop": 0.12, "ul": Vector3(-0.3, -0.2, 1), "fl": Vector3(-0.9, 0.3, 0.5), "ur": Vector3(0.3, -0.2, 1), "fr": Vector3(0.9, 0.3, 0.5)},
	"invert": {"lean": Vector3(-0.2, 0, 0), "drop": -0.12, "head": Vector3(-0.2, 0, 0), "ul": Vector3(1, 0.35, 0.5), "fl": Vector3(0.8, 0.5, 0.5), "ur": Vector3(-1, 0.35, 0.5), "fr": Vector3(-0.8, 0.5, 0.5), "sl": 1.3, "sr": 1.3,
		"tl": Vector3(0.15, -0.8, 0.6), "tr": Vector3(-0.15, -0.9, -0.4)},
	"erase_wind": {"lean": Vector3(-0.35, 0, 0), "ul": Vector3(0.3, 1, -0.2), "fl": Vector3(-0.2, 1, -0.4), "ur": Vector3(-0.3, 1, -0.2), "fr": Vector3(0.2, 1, -0.4), "sl": 1.2, "sr": 1.2, "tl": Vector3(0.1, -0.5, 1)},
	"erase": {"lean": Vector3(0.7, 0, 0), "drop": 0.08, "ul": Vector3(0.2, -0.3, 1), "fl": Vector3(-0.2, -0.4, 1), "ur": Vector3(-0.2, -0.3, 1), "fr": Vector3(0.2, -0.4, 1), "sl": 1.4, "sr": 1.4,
		"tl": Vector3(0.1, -0.7, 0.8), "tr": Vector3(-0.1, -0.7, -0.7), "cr": Vector3(-0.1, -0.5, -1)},
	# Suzanne: a long straight, both arms around something, clapping them together from below, and one huge fist
	"extrude_wind": {"lean": Vector3(0, -0.7, 0), "ur": Vector3(-0.7, -0.1, -0.8), "fr": Vector3(0, 0.1, 1), "ul": Vector3(0.3, 0, 1)},
	"extrude": {"lean": Vector3(0.25, 0.65, 0), "ur": Vector3(-0.1, 0.05, 1), "fr": Vector3(0, 0.05, 1), "sr": 1.45, "ul": Vector3(0.6, -0.4, -0.7), "fl": Vector3(0.2, 0.4, 0.8),
		"tl": Vector3(0.1, -0.8, 0.7), "cl": Vector3(0.1, -1, -0.1), "tr": Vector3(-0.1, -0.8, -0.6), "cr": Vector3(-0.1, -0.6, -0.9)},
	"loop_wind": {"lean": Vector3(-0.1, 0.6, 0), "ul": Vector3(1, 0.1, 0), "fl": Vector3(1, 0.1, 0.3), "ur": Vector3(-1, 0.1, 0), "fr": Vector3(-1, 0.1, 0.3)},
	"loop": {"lean": Vector3(0.25, -0.5, 0), "ul": Vector3(0.4, 0.05, 1), "fl": Vector3(-0.8, 0.05, 0.8), "ur": Vector3(-0.4, 0.05, 1), "fr": Vector3(0.8, 0.05, 0.8), "sl": 1.3, "sr": 1.3,
		"tr": Vector3(-0.1, -0.8, 0.6), "tl": Vector3(0.1, -0.8, -0.5), "cl": Vector3(0.1, -0.7, -0.8)},
	"boolean_wind": {"lean": Vector3(0.5, 0, 0), "drop": 0.22, "ul": Vector3(0.7, -0.8, -0.3), "fl": Vector3(0.5, -0.5, 0.6), "ur": Vector3(-0.7, -0.8, -0.3), "fr": Vector3(-0.5, -0.5, 0.6)},
	"boolean": {"lean": Vector3(-0.25, 0, 0), "drop": -0.15, "head": Vector3(-0.3, 0, 0), "ul": Vector3(0.3, 0.8, 0.8), "fl": Vector3(-0.2, 0.9, 0.5), "ur": Vector3(-0.3, 0.8, 0.8), "fr": Vector3(0.2, 0.9, 0.5), "sl": 1.35, "sr": 1.35,
		"tl": Vector3(0.1, -0.6, 0.8), "tr": Vector3(-0.1, -1, -0.4)},
	"fist_wind": {"lean": Vector3(-0.35, -0.8, 0), "ur": Vector3(-0.7, 0.5, -0.8), "fr": Vector3(-0.2, 1, -0.3), "ul": Vector3(0.2, 0.2, 1), "fl": Vector3(-0.1, 0.3, 1), "tl": Vector3(0.1, -0.5, 1), "cl": Vector3(0.1, -1, 0)},
	"fist": {"lean": Vector3(0.75, 0.7, 0), "ur": Vector3(0, -0.2, 1), "fr": Vector3(0.1, -0.6, 1), "sr": 1.5, "ul": Vector3(0.7, -0.3, -0.8), "fl": Vector3(0.4, -0.2, -0.8),
		"tl": Vector3(0.1, -0.7, 0.9), "cl": Vector3(0.1, -1, 0), "tr": Vector3(-0.1, -0.7, -0.7), "cr": Vector3(-0.1, -0.5, -1)},
	# Kiki paints: down, across, up, and with both hands on a huge brush
	"sketch_wind": {"lean": Vector3(-0.15, -0.5, 0), "ur": Vector3(-0.4, 0.9, -0.3), "fr": Vector3(-0.1, 1, -0.2), "ul": Vector3(0.5, -0.3, 0.8)},
	"sketch": {"lean": Vector3(0.35, 0.5, 0), "ur": Vector3(-0.05, -0.35, 1), "fr": Vector3(0.15, -0.5, 1), "sr": 1.3, "ul": Vector3(0.8, -0.2, -0.6), "fl": Vector3(0.6, 0.2, -0.7),
		"tl": Vector3(0.1, -0.8, 0.7), "cl": Vector3(0.1, -1, -0.1), "tr": Vector3(-0.1, -0.8, -0.5), "cr": Vector3(-0.1, -0.7, -0.8)},
	"ink_wind": {"lean": Vector3(0.05, 0.8, 0), "ur": Vector3(0.6, 0.1, 0.8), "fr": Vector3(1, 0.2, 0.1), "ul": Vector3(0.8, -0.4, -0.3)},
	"ink": {"lean": Vector3(0.15, -0.75, 0), "head": Vector3(0, 0.4, 0), "ur": Vector3(-0.8, 0.1, 0.8), "fr": Vector3(-0.5, 0.05, 1), "sr": 1.35, "ul": Vector3(0.6, -0.5, -0.6), "fl": Vector3(0.3, -0.3, -1),
		"tr": Vector3(-0.1, -0.7, 0.8), "cr": Vector3(-0.1, -1, 0), "tl": Vector3(0.1, -0.8, -0.5), "cl": Vector3(0.1, -0.7, -0.8)},
	"fill_wind": {"lean": Vector3(0.55, -0.6, 0), "drop": 0.2, "ur": Vector3(-0.4, -0.8, -0.6), "fr": Vector3(-0.2, -0.6, -0.8), "ul": Vector3(0.5, -0.2, 0.9)},
	"fill": {"lean": Vector3(-0.3, 0.5, 0), "drop": -0.18, "head": Vector3(-0.25, 0, 0), "ur": Vector3(-0.1, 0.9, 0.5), "fr": Vector3(0, 1, 0.3), "sr": 1.4, "ul": Vector3(0.8, -0.5, -0.4), "fl": Vector3(0.6, -0.6, -0.5),
		"tl": Vector3(0.1, -0.4, 1), "cl": Vector3(0.1, -1, -0.3), "tr": Vector3(-0.1, -1, -0.3), "cr": Vector3(-0.1, -0.8, -0.6)},
	"swing_wind": {"lean": Vector3(-0.4, -0.4, 0), "ul": Vector3(0.0, 0.9, -0.2), "fl": Vector3(-0.3, 1, -0.6), "ur": Vector3(-0.4, 0.9, -0.4), "fr": Vector3(0, 0.8, -0.9), "sl": 1.2, "sr": 1.2,
		"tl": Vector3(0.1, -0.5, 1), "cl": Vector3(0.1, -1, 0)},
	"swing": {"lean": Vector3(0.7, 0.2, 0), "drop": 0.1, "ul": Vector3(0.1, -0.3, 1), "fl": Vector3(-0.3, -0.3, 1), "ur": Vector3(-0.2, -0.3, 1), "fr": Vector3(0, -0.25, 1), "sl": 1.3, "sr": 1.3,
		"tl": Vector3(0.1, -0.7, 0.9), "cl": Vector3(0.1, -1, 0), "tr": Vector3(-0.1, -0.7, -0.7), "cr": Vector3(-0.1, -0.5, -1)},
	"cast_wind": {"lean": Vector3(-0.15, 0, 0), "ul": Vector3(0.6, -0.5, -0.5), "fl": Vector3(-0.2, -0.1, 1), "ur": Vector3(-0.6, -0.5, -0.5), "fr": Vector3(0.2, -0.1, 1)},
	"cast": {"lean": Vector3(0.25, 0, 0), "ul": Vector3(0.2, 0.1, 1), "fl": Vector3(-0.1, 0.1, 1), "ur": Vector3(-0.2, 0.1, 1), "fr": Vector3(0.1, 0.1, 1), "sl": 1.2, "sr": 1.2},
	"throw_wind": {"lean": Vector3(-0.2, -0.6, 0), "ur": Vector3(-0.5, 0.7, -0.6), "fr": Vector3(-0.1, 1, -0.4)},
	"throw": {"lean": Vector3(0.35, 0.5, 0), "ur": Vector3(-0.1, -0.1, 1), "fr": Vector3(0, -0.4, 1), "sr": 1.3},
	"breath_wind": {"lean": Vector3(-0.35, 0, 0), "head": Vector3(-0.4, 0, 0)},
	"breath": {"lean": Vector3(0.35, 0, 0), "head": Vector3(-0.15, 0, 0), "ul": Vector3(0.7, -0.4, -0.8), "fl": Vector3(0.6, -0.5, -0.5), "ur": Vector3(-0.7, -0.4, -0.8), "fr": Vector3(-0.6, -0.5, -0.5)},
	"uppercut_wind": {"lean": Vector3(0.3, -0.5, 0), "drop": 0.15, "ur": Vector3(-0.4, -0.9, -0.3), "fr": Vector3(-0.1, -0.5, 1)},
	"uppercut": {"lean": Vector3(-0.25, 0.4, 0), "head": Vector3(-0.3, 0, 0), "ur": Vector3(-0.1, 1, 0.35), "fr": Vector3(0, 1, 0.2), "sr": 1.5},
	"sweep_wind": {"lean": Vector3(0.1, -0.4, 0), "drop": 0.2, "tr": Vector3(-0.3, -0.7, -0.6), "cr": Vector3(-0.2, -0.4, -0.8)},
	"sweep": {"lean": Vector3(-0.55, 0.4, 0), "drop": 0.3, "tr": Vector3(-0.1, -0.45, 1), "cr": Vector3(-0.1, -0.3, 1), "kick": 1.35,
		"ul": Vector3(0.8, -0.5, -0.6), "fl": Vector3(0.5, -0.8, -0.4)},
	"dive_wind": {"lean": Vector3(-0.3, 0, 0), "ul": Vector3(0.5, 1, 0), "fl": Vector3(0.2, 1, 0), "ur": Vector3(-0.5, 1, 0), "fr": Vector3(-0.2, 1, 0),
		"tl": Vector3(0.1, -0.2, 1), "tr": Vector3(-0.1, -0.2, 1)},
	"dive": {"lean": Vector3(0.55, 0, 0), "ul": Vector3(0.2, -0.9, 0.6), "fl": Vector3(0, -1, 0.4), "ur": Vector3(-0.2, -0.9, 0.6), "fr": Vector3(0, -1, 0.4), "sl": 1.4, "sr": 1.4,
		"tl": Vector3(0.1, -0.8, -0.6), "tr": Vector3(-0.1, -0.8, -0.6)},
	"flap_wind": {"lean": Vector3(0.2, 0, 0), "ul": Vector3(0.7, 1, -0.1), "fl": Vector3(0.6, 1, 0), "ur": Vector3(-0.7, 1, -0.1), "fr": Vector3(-0.6, 1, 0), "sl": 1.5, "sr": 1.5},
	"flap": {"lean": Vector3(0.45, 0, 0), "ul": Vector3(0.8, -0.8, 0), "fl": Vector3(0.6, -1, 0), "ur": Vector3(-0.8, -0.8, 0), "fr": Vector3(-0.6, -1, 0), "sl": 1.5, "sr": 1.5,
		"tl": Vector3(0.1, -0.8, -0.7), "tr": Vector3(-0.1, -0.8, -0.7)},
	# Puffy: one fin, the other one, the teeth, the belly, and up out of the ground
	"fin_wind": {"lean": Vector3(0, -0.8, 0), "ur": Vector3(-1, 0.3, -0.6)},
	"fin": {"lean": Vector3(0.15, 0.95, 0), "ur": Vector3(-0.5, 0, 1), "sr": 1.9, "ul": Vector3(1, 0.2, -0.5)},
	"fin2_wind": {"lean": Vector3(0, 0.8, 0), "ul": Vector3(1, 0.3, -0.6)},
	"fin2": {"lean": Vector3(0.15, -0.95, 0), "ul": Vector3(0.5, 0, 1), "sl": 1.9, "ur": Vector3(-1, 0.2, -0.5)},
	"bite_wind": {"lean": Vector3(-0.4, 0, 0), "size": 0.92, "ul": Vector3(1, 0.6, -0.3), "ur": Vector3(-1, 0.6, -0.3)},
	"bite": {"lean": Vector3(0.45, 0, 0), "size": 1.18, "ul": Vector3(1, -0.2, -0.7), "ur": Vector3(-1, -0.2, -0.7)},
	"belly_wind": {"lean": Vector3(0.25, 0, 0), "size": 0.78, "drop": 0.1},
	"belly": {"lean": Vector3(-0.4, 0, 0), "size": 1.5, "ul": Vector3(1, 0.5, -0.5), "ur": Vector3(-1, 0.5, -0.5), "sl": 1.3, "sr": 1.3},
	"dig_wind": {"lean": Vector3(1.0, 0, 0), "size": 0.85, "drop": 0.5, "ul": Vector3(0.6, 1, 0), "ur": Vector3(-0.6, 1, 0)},
	"dig": {"lean": Vector3(-0.9, 0, 0), "size": 1.15, "ul": Vector3(0.6, -1, 0), "ur": Vector3(-0.6, -1, 0)},
	"puff_wind": {"size": 0.8, "drop": 0.05},
	"puff": {"size": 1.6, "ul": Vector3(1, 0.3, 0), "fl": Vector3(1, 0.3, 0), "ur": Vector3(-1, 0.3, 0), "fr": Vector3(-1, 0.3, 0)},
	# Pidgin: one wing, the other one, both, and running into somebody with everything
	"wing_wind": {"lean": Vector3(0, -0.8, 0), "ur": Vector3(-1, 0.4, -0.5), "fr": Vector3(-1, 0.5, -0.2)},
	"wing": {"lean": Vector3(0.2, 0.8, 0), "ur": Vector3(-0.2, 0.1, 1), "fr": Vector3(0.1, 0.1, 1), "sr": 1.7, "ul": Vector3(1, 0, -0.5)},
	"wing2_wind": {"lean": Vector3(0, 0.8, 0), "ul": Vector3(1, 0.4, -0.5), "fl": Vector3(1, 0.5, -0.2)},
	"wing2": {"lean": Vector3(0.2, -0.8, 0), "ul": Vector3(0.2, 0.1, 1), "fl": Vector3(-0.1, 0.1, 1), "sl": 1.7, "ur": Vector3(-1, 0, -0.5)},
	"wings_wind": {"lean": Vector3(-0.35, 0, 0), "ul": Vector3(1, 0.8, -0.2), "fl": Vector3(1, 0.9, 0), "ur": Vector3(-1, 0.8, -0.2), "fr": Vector3(-1, 0.9, 0), "sl": 1.4, "sr": 1.4},
	"wings": {"lean": Vector3(0.5, 0, 0), "head": Vector3(-0.3, 0, 0), "ul": Vector3(0.1, 0, 1), "fl": Vector3(-0.3, 0, 1), "ur": Vector3(-0.1, 0, 1), "fr": Vector3(0.3, 0, 1), "sl": 1.6, "sr": 1.6},
	"nudge_wind": {"lean": Vector3(-0.4, 0, 0), "drop": 0.12, "ul": Vector3(1, 0.2, -0.8), "fl": Vector3(0.8, 0.3, -0.8), "ur": Vector3(-1, 0.2, -0.8), "fr": Vector3(-0.8, 0.3, -0.8), "sl": 1.3, "sr": 1.3},
	"nudge": {"lean": Vector3(0.85, 0, 0), "head": Vector3(-0.4, 0, 0), "ul": Vector3(0.9, 0, -0.9), "fl": Vector3(0.8, 0, -1), "ur": Vector3(-0.9, 0, -0.9), "fr": Vector3(-0.8, 0, -1), "sl": 1.5, "sr": 1.5,
		"tl": Vector3(0.1, -0.7, 0.8), "tr": Vector3(-0.1, -0.7, -0.8)},
	# eMule: the other hoof, both at once, kicks out backwards with his hands on the floor, and runs on all fours
	"hoof_wind": {"lean": Vector3(0, 0.6, 0), "ul": Vector3(0.6, 0.2, -0.8), "fl": Vector3(0.1, 0.6, 0.6)},
	"hoof": {"lean": Vector3(0.3, -0.65, 0), "ul": Vector3(0.1, 0.0, 1), "fl": Vector3(0, -0.1, 1), "sl": 1.5, "ur": Vector3(-0.7, -0.4, -0.6), "tr": Vector3(-0.1, -0.8, 0.6), "tl": Vector3(0.1, -0.8, -0.5)},
	"hooves_wind": {"lean": Vector3(-0.3, 0, 0), "drop": 0.15, "ul": Vector3(0.4, 1, -0.2), "fl": Vector3(0, 1, 0.2), "ur": Vector3(-0.4, 1, -0.2), "fr": Vector3(0, 1, 0.2)},
	"hooves": {"lean": Vector3(0.5, 0, 0), "head": Vector3(-0.3, 0, 0), "ul": Vector3(0.15, 0.1, 1), "fl": Vector3(0, 0, 1), "ur": Vector3(-0.15, 0.1, 1), "fr": Vector3(0, 0, 1), "sl": 1.5, "sr": 1.5,
		"tl": Vector3(0.1, -0.7, 0.8), "tr": Vector3(-0.1, -0.7, -0.7)},
	"buck_wind": {"lean": Vector3(1.0, 0, 0), "head": Vector3(-0.5, 0, 0), "drop": 0.2, "ul": Vector3(0.3, -1, 0.5), "fl": Vector3(0.05, -1, 0.1), "ur": Vector3(-0.3, -1, 0.5), "fr": Vector3(-0.05, -1, 0.1), "sl": 1.2, "sr": 1.2,
		"tl": Vector3(0.15, -0.6, 0.9), "cl": Vector3(0.1, -0.7, -0.8), "tr": Vector3(-0.15, -0.6, 0.9), "cr": Vector3(-0.1, -0.7, -0.8)},
	"buck": {"lean": Vector3(1.35, 0, 0), "head": Vector3(-0.6, 0, 0), "drop": -0.12, "ul": Vector3(0.3, -1, 0.3), "fl": Vector3(0.05, -1, 0.1), "ur": Vector3(-0.3, -1, 0.3), "fr": Vector3(-0.05, -1, 0.1), "sl": 1.35, "sr": 1.35,
		"tl": Vector3(0.12, 0.05, -1), "cl": Vector3(0.05, 0.2, -1), "tr": Vector3(-0.12, 0.05, -1), "cr": Vector3(-0.05, 0.2, -1)},
	"gallop_wind": {"lean": Vector3(0.7, 0, 0), "head": Vector3(-0.3, 0, 0), "drop": 0.18, "ul": Vector3(0.3, -1, 0.2), "ur": Vector3(-0.3, -1, 0.2)},
	"gallop": {"lean": Vector3(1.1, 0, 0), "head": Vector3(-0.7, 0, 0), "drop": 0.1, "ul": Vector3(0.2, -0.9, 0.5), "fl": Vector3(0.05, -1, 0.2), "ur": Vector3(-0.2, -0.9, 0.5), "fr": Vector3(-0.05, -1, 0.2), "sl": 1.2, "sr": 1.2},
	"slide_wind": {"lean": Vector3(-0.3, 0, 0), "drop": 0.15},
	"slide": {"tilt": 1.35, "head": Vector3(-0.9, 0, 0), "ul": Vector3(0.8, -0.4, -0.6), "fl": Vector3(0.5, -0.4, -1), "ur": Vector3(-0.8, -0.4, -0.6), "fr": Vector3(-0.5, -0.4, -1)},
	# standing on a small Tux, and falling on the belly
	"pogo_wind": {"lean": Vector3(0.1, 0, 0), "ul": Vector3(0.8, 0.8, 0), "fl": Vector3(0.7, 1, 0), "ur": Vector3(-0.8, 0.8, 0), "fr": Vector3(-0.7, 1, 0),
		"tl": Vector3(0.15, -0.5, 0.8), "cl": Vector3(0.1, -1, -0.4), "tr": Vector3(-0.15, -0.5, 0.8), "cr": Vector3(-0.1, -1, -0.4)},
	"pogo": {"lean": Vector3(0.05, 0, 0), "head": Vector3(0.35, 0, 0), "ul": Vector3(0.6, 1, 0), "fl": Vector3(0.3, 1, 0), "ur": Vector3(-0.6, 1, 0), "fr": Vector3(-0.3, 1, 0),
		"tl": Vector3(0.05, -1, 0.1), "cl": Vector3(0, -1, 0), "tr": Vector3(-0.05, -1, 0.1), "cr": Vector3(0, -1, 0)},
	"flop_wind": {"lean": Vector3(-0.4, 0, 0), "ul": Vector3(1, 0.7, 0), "fl": Vector3(1, 0.8, 0), "ur": Vector3(-1, 0.7, 0), "fr": Vector3(-1, 0.8, 0)},
	"flop": {"tilt": 1.4, "head": Vector3(-0.7, 0, 0), "ul": Vector3(1, 0.1, 0.1), "fl": Vector3(1, 0.1, 0), "ur": Vector3(-1, 0.1, 0.1), "fr": Vector3(-1, 0.1, 0),
		"tl": Vector3(0.5, -1, 0), "cl": Vector3(0.5, -1, 0), "tr": Vector3(-0.5, -1, 0), "cr": Vector3(-0.5, -1, 0)},
	"meditate": {"lean": Vector3.ZERO, "head": Vector3(0.2, 0, 0), "ul": Vector3(0.6, -0.8, 0.3), "fl": Vector3(-0.75, 0.35, 0.7), "ur": Vector3(-0.6, -0.8, 0.3), "fr": Vector3(0.75, 0.35, 0.7)},
	# hammering on a keyboard, one hand up and the other down
	"type_l": {"lean": Vector3(0.22, 0, 0.05), "head": Vector3(0.3, 0, 0), "ul": Vector3(0.35, 0.1, 0.7), "fl": Vector3(-0.2, 0.9, 1), "ur": Vector3(-0.35, -0.9, 0.7), "fr": Vector3(0.15, -0.15, 1)},
	"type_r": {"lean": Vector3(0.22, 0, -0.05), "head": Vector3(0.3, 0, 0), "ul": Vector3(0.35, -0.9, 0.7), "fl": Vector3(-0.15, -0.15, 1), "ur": Vector3(-0.35, 0.1, 0.7), "fr": Vector3(0.2, 0.9, 1)},
	"summon": {"lean": Vector3(-0.25, 0, 0), "head": Vector3(-0.4, 0, 0), "ul": Vector3(0.4, 1, 0.2), "fl": Vector3(0.1, 1, 0.1), "ur": Vector3(-0.4, 1, 0.2), "fr": Vector3(-0.1, 1, 0.1), "sl": 1.25, "sr": 1.25},
}

static var fit_cache := {}
var skel: Skeleton3D
var info: Dictionary
var hover := 0.0
var posture := 0.0
var now := BASE.duplicate()
var flash := 0.0
var overlay := StandardMaterial3D.new()
var model: Node3D
var outline: ShaderMaterial   # made when first needed
var selected := false
var faded := 0
var ghost_skin: StandardMaterial3D
var pieces: Array[ShaderMaterial] = []
var skins: Array[BaseMaterial3D] = []   # its own materials, once it dissolves
var inked := false                 # Kiki's line art
var cardboard := false             # flat, in Larry's paper world
var pivot := Node3D.new()
var foot := 0.0
var squash := 0.0             # above 0 taller and thinner, below 0 the opposite
var nod := 0.0                # looks up or down by this, with fire in the mouth
var twirl := 0.0              # Konqi: once around with the tail, and how long, curled up and far behind it is
var tail := 1.0
var curl := 0.0
var trail := 0.0
var tip := 0.0                # Gnu leans this far into where he floats
var sink := 0.0               # and is this much closer to the ground
var waddles := false          # Tux: rocks from side to side, and flaps in the air
var paper: Paper              # instead of a model, for a fighter who is a drawing
var crab := false             # claws and six legs, see Ferris
var ids := {}

func setup(id: String) -> void:
	var data: Dictionary = Roster.DATA[id]
	info = Roster.rig(id)
	hover = data.hover
	posture = data.get("posture", 0.0)
	waddles = data.get("waddles", false)
	add_child(pivot)
	crab = info.has("claws")
	if crab:
		now.merge(Ferris.REST, true)
	if info.has("paper"):
		paper = Yumi.new() if info.has("app") else Geeko.new() if info.has("sticker") else Paper.new()
		model = paper
		pivot.add_child(paper)
		paper.build(info, data.height)
		skel = paper.skel
		pose("idle", 1.0, 0.0, 0.0)
		return
	model = Made.instance(info, id)
	pivot.add_child(model)
	skel = model.find_child("Skeleton3D", true, false)
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.albedo_color = Color(1, 1, 1, 0)
	for m in model.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = overlay
		m.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
	pose("menu", 1.0, 0.0, 0.0)
	if not fit_cache.has(id):
		fit_cache[id] = measure()
	var ext: Vector2 = fit_cache[id]
	model.scale = Vector3.ONE * data.height / (ext.y - ext.x)
	foot = ext.x * model.scale.y
	pose("idle", 1.0, 0.0, 0.0)

# The orange line Blender draws around a selected object.
func select(on: bool) -> void:
	if on == selected:
		return
	selected = on
	if paper:
		paper.pick(on)
	else:
		draw_outline()

# The white edge of a cardboard figure.
func cut_out(on: bool) -> void:
	if on == cardboard or paper:
		return
	cardboard = on
	draw_outline()

# Wilber's Color to alpha: 0 all there, 1 only a shadow, 2 a checkerboard, 3 half see through.
func fade_out(how: int) -> void:
	if how == faded or paper:
		return
	faded = how
	var m: Material = null
	if how == 2:
		m = ShaderMaterial.new()
		m.shader = preload("res://art/checker.gdshader")
	elif how == 3:
		m = StandardMaterial3D.new()
		m.albedo_color = Color(0.8, 0.75, 0.62, 0.35)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for n in model.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if how == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# Only a ghost, for good.
func see_through(color: Color) -> void:
	var m := StandardMaterial3D.new()
	ghost_skin = m
	m.albedo_color = Color(color, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for n in pivot.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Fades away in its own colours: 1 is all there, 0 is gone.
func dissolve(left: float) -> void:
	if skins.is_empty():
		for n in pivot.find_children("*", "MeshInstance3D", true, false):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in n.mesh.get_surface_count():
				var m := n.get_active_material(i) as BaseMaterial3D
				if m:
					m = m.duplicate()
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
					n.set_surface_override_material(i, m)
					skins.append(m)
	for m in skins:
		m.albedo_color.a = left

# eMule, knocked out: he turns into parts, which go one by one. Below 0: himself again.
func fall_apart(base: Vector2, gone: float) -> void:
	if gone < 0.0 and pieces.is_empty():
		return
	var start := pieces.is_empty()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		if gone < 0.0:
			n.material_overlay = overlay
		for i in n.mesh.get_surface_count():
			if gone < 0.0:
				n.set_surface_override_material(i, null)
			elif start:
				var was := n.get_active_material(i) as BaseMaterial3D
				var m := ShaderMaterial.new()
				m.shader = preload("res://art/parts.gdshader")
				if was:
					m.set_shader_parameter("skin", was.albedo_texture)
					m.set_shader_parameter("tint", was.albedo_color)
				n.set_surface_override_material(i, m)
				n.material_overlay = null
				pieces.append(m)
	for m in pieces:
		m.set_shader_parameter("base", base)
		m.set_shader_parameter("gone", gone)
	pivot.visible = gone < 1.0
	if gone < 0.0:
		pieces.clear()

# Gnu, knocked out: nothing of the model above this height. INF: himself again.
func cut_at(height: float) -> void:
	if height == INF and pieces.is_empty():
		return
	var start := pieces.is_empty()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		if start:
			n.material_overlay = null
		elif height == INF:
			n.material_overlay = overlay
		for i in n.mesh.get_surface_count():
			if height == INF:
				n.set_surface_override_material(i, null)
			elif start:
				var was := n.get_active_material(i) as BaseMaterial3D
				var m := ShaderMaterial.new()
				m.shader = preload("res://art/scan.gdshader")
				if was:
					m.set_shader_parameter("skin", was.albedo_texture)
					m.set_shader_parameter("tint", was.albedo_color)
				n.set_surface_override_material(i, m)
				pieces.append(m)
	for m in pieces:
		m.set_shader_parameter("cut", height)
	if height == INF:
		pieces.clear()

# Undoes dissolve().
func whole() -> void:
	if skins.is_empty():
		return
	skins.clear()
	for n in pivot.find_children("*", "MeshInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in n.mesh.get_surface_count():
			n.set_surface_override_material(i, null)

func ink(on: bool) -> void:
	if on == inked or paper:
		return
	inked = on
	draw_outline()

# One line around all of it, where it meets the background.
func draw_outline() -> void:
	if outline == null:
		outline = ShaderMaterial.new()
		outline.shader = preload("res://art/outline.gdshader")
	outline.set_shader_parameter("color", Color(1, 0.5, 0.05) if selected else Color(0.03, 0.03, 0.03) if inked else Color(0.95, 0.95, 0.95))
	outline.set_shader_parameter("behind", 0.15 if cardboard else 1.0)
	overlay.next_pass = outline if selected or cardboard or inked else null

# Colour the whole fighter right now, without waiting for the next pose.
func cover(color: Color) -> void:
	overlay.albedo_color = color
	if paper:
		for p in paper.paints:
			p.set_shader_parameter("flash", color)

# Between two poses, when not every frame gets one.
func fade() -> void:
	flash = move_toward(flash, 0.0, 0.08)
	cover(Color(overlay.albedo_color, flash))

func knows(id: String) -> bool:
	return paper.knows(id) if paper else info.get("poses", {}).has(id) or POSES.has(id) or crab and Ferris.POSES.has(id)

# How far to turn for a view from the front: a drawing has to be seen from the side.
func view(turn: float) -> float:
	return signf(turn) * 1.2 if paper else turn

# Lowest and highest skinned vertex, so every model can be sized and stood on the ground.
func measure() -> Vector2:
	var low := INF
	var high := -INF
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mats := []
		for i in m.skin.get_bind_count():
			var b: int = m.skin.get_bind_bone(i)
			if b < 0:
				b = skel.find_bone(m.skin.get_bind_name(i))
			mats.append(skel.get_bone_global_pose(b) * m.skin.get_bind_pose(i))
		for s in m.mesh.get_surface_count():
			var arr: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
			var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			for i in range(0, v.size(), 2):
				var y := 0.0
				for k in 4:
					if bw[i * 4 + k] > 0.0:
						y += (mats[bi[i * 4 + k]] * v[i]).y * bw[i * 4 + k]
				low = minf(low, y)
				high = maxf(high, y)
	return Vector2(low, high)

func bone(bone_name: String) -> int:
	if not ids.has(bone_name):
		var i := skel.find_bone(bone_name)
		if i < 0:   # Godot renames duplicates and characters it does not allow
			i = skel.find_bone(bone_name.validate_node_name())
		assert(i >= 0, "missing bone " + bone_name)
		ids[bone_name] = i
	return ids[bone_name]

# Rotate a bone by `delta`, expressed in model axes, on top of its rest pose.
func turn(i: int, delta: Quaternion, size := 1.0) -> void:
	var p := skel.get_bone_parent(i)
	var pr := skel.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
	skel.set_bone_pose_rotation(i, pr.inverse() * delta * pr * skel.get_bone_rest(i).basis.get_rotation_quaternion())
	skel.set_bone_pose_scale(i, Vector3.ONE * size)

# Aim each segment of a limb along one of the given directions.
# The middle of the body, seen from the pivot, and how far it is from there to the skin.
func body_box() -> AABB:
	var out := AABB()
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = pivot.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out

func middle() -> Vector3:
	return body_box().get_center()

func round_as() -> float:
	var s := body_box().size
	return minf(s.x, minf(s.y, s.z)) * 0.42

func limb(chain: Array, dirs: Array, size: float) -> void:
	var turned := Quaternion.IDENTITY
	for n in chain.size():
		var i := bone(chain[n][0])
		var rest := (skel.get_bone_global_rest(bone(chain[n][1])).origin - skel.get_bone_global_rest(i).origin).normalized()
		var want: Vector3 = dirs[int(chain[n][2])].normalized()
		var d := Quaternion(rest, (turned.inverse() * want).normalized())
		turn(i, d, size if n == 0 else 1.0)
		turned = turned * d

# The body goes up and down between the legs, which walk sideways and stand still otherwise.
func pose_crab(t: float, walk: float, breathe: float) -> void:
	var b := bone(info.body)
	skel.set_bone_pose_position(b, skel.get_bone_rest(b).origin + Vector3(0, now.high + breathe * 0.4 + absf(sin(t * 13.0)) * 0.05 * walk, 0))
	for n in info.legs.size():
		var side := 1.0 if n < 3 else -1.0
		var step := sin(t * 15.0 + n * 2.3) * walk
		var lift := maxf(cos(t * 15.0 + n * 2.3), 0.0) * walk
		var fan: float = (1 - n % 3) * -0.32 * side   # the first ones to the front
		turn(bone(info.legs[n][0]), Quaternion(Vector3.UP, fan) * Quaternion(Vector3.BACK, side * (0.3 + lift * 0.45)))
		turn(bone(info.legs[n][1]), Quaternion(Vector3.BACK, side * (-1.0 + step * 0.4)))

# Opens a claw, after limb() has aimed its finger.
func pinch(side: int, open: float) -> void:
	var chain: Array = info.arm_l if side == 0 else info.arm_r
	var finger := bone(chain[1][0])
	var thumb := bone(info.claws[side])
	var up := Quaternion(Vector3.UP, open * (1.0 if side == 0 else -1.0))
	var aimed := skel.get_bone_pose_rotation(finger) * skel.get_bone_rest(finger).basis.get_rotation_quaternion().inverse()
	var pr := skel.get_bone_global_rest(skel.get_bone_parent(finger)).basis.get_rotation_quaternion()
	var delta := pr * aimed * pr.inverse()
	turn(finger, delta * up)
	turn(thumb, delta * up.inverse())

func pose(id: String, speed: float, t: float, walk: float) -> void:
	if not knows(id):   # someone else's special, see Fighter.special
		id = "summon"
	if paper:
		flash = move_toward(flash, 0.0, 0.08)
		overlay.albedo_color.a = flash
		paper.pose(id, speed, t, walk, overlay.albedo_color)
		return
	var target: Dictionary = BASE.merged(POSES.get(id, {}), true) if not crab else BASE.merged(Ferris.REST, true).merged(Ferris.POSES[id] if Ferris.POSES.has(id) else POSES.get(id, {}), true)
	if info.has("poses") and info.poses.has(id):   # its own one instead
		target = (BASE if not crab else BASE.merged(Ferris.REST, true)).merged(info.poses[id], true)
	for k in now:
		now[k] = lerp(now[k], target[k], speed)
	var breathe := sin(t * 3.0) * 0.03
	var stride := sin(t * 13.0) * walk
	turn(bone(info.body), Quaternion.from_euler(now.lean + Vector3(breathe + posture, 0, stride * 0.08)))
	turn(bone(info.head), Quaternion.from_euler(now.head + Vector3(nod, 0, 0) - Vector3(breathe + posture * 0.6, 0, 0)))
	var up := Vector3(0, breathe, stride * 0.3)
	var flap := Vector3(0, sin(t * 26.0) * 0.8, 0) if waddles and id == "air" else Vector3.ZERO
	if crab:
		pose_crab(t, walk, breathe)
	limb(info.arm_l, [now.ul + flap + Vector3(0, breathe, -stride * 0.4), now.fl + flap], now.sl)
	limb(info.arm_r, [now.ur + flap + up, now.fr + flap], now.sr)
	if crab:
		pinch(0, now.ol)
		pinch(1, now["or"])
	var sole := Vector3(0, -0.15, 1)
	if not info.leg_l.is_empty():
		limb(info.leg_l, [now.tl + Vector3(0, 0, stride * 0.8), now.cl + Vector3(0, 0, stride * 0.5 - absf(stride) * 0.3), sole], 1.0)
		var kicking: float = clampf((now.kick - 1.0) * 2.5, 0, 1)
		limb(info.leg_r, [now.tr - Vector3(0, 0, stride * 0.8), now.cr - Vector3(0, 0, stride * 0.5 + absf(stride) * 0.3), sole.lerp(Vector3(0, 1, 0.3), kicking)], now.kick)
	for i in info.sway.size():
		turn(bone(info.sway[i]), Quaternion.from_euler(Vector3(curl, sin(t * 2.5 - i * 0.7) * 0.18 + trail, 0)), tail if i == 0 else 1.0)
	var lift: float = hover + (sin(t * 2.2) * 0.06 if hover > 0.0 else absf(stride) * 0.06) - now.drop - sink
	model.position.y = -foot
	pivot.position.y = lift + absf(sin(now.tilt)) * 0.35
	pivot.rotation.x = now.tilt + tip
	pivot.rotation.y = twirl
	pivot.rotation.z = stride * 0.17 if waddles else 0.0
	pivot.scale = Vector3(1.0 - squash * 0.5, 1.0 + squash, 1.0 - squash * 0.5) * now.size
	flash = move_toward(flash, 0.0, 0.08)
	overlay.albedo_color.a = flash
