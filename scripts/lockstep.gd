class_name Lockstep
# Keeps two games on two computers the same by sending only inputs. A frame is played when the
# inputs of both players for it are known. Own inputs are used `delay` frames later, which gives
# them time to arrive on the other side; it grows when that is not enough. Every packet repeats all inputs that were not confirmed
# yet, so a lost packet does no harm.

const SIZE := 6              # bytes per input
const BUTTONS := ["block", "jump", "light", "heavy", "special", "normal", "dash", "hold", "hold_heavy"]
const MOST := 60             # inputs in one packet
const CHECK := 30            # frames between comparisons of the two games
const LONGEST := 12          # most frames of delay
const WINDOW := 120          # waiting 3 times within this many frames is too often

var me := 0
var delay := 3
var frame := 0               # the next one to play
var mine := {}               # frame: packed input
var theirs := {}
var next_mine := 0           # the next own input to record
var next_theirs := 0         # everything before this has arrived
var confirmed := 0           # the other side has all of ours before this
var their_frame := 0
var their_lead := 0
var patience := 0            # frames until the clocks may be corrected again
var stalled := 0             # frames spent waiting for the other side
var ask := 0                 # the delay we would like the other side to use
var waits := 0
var window := 0
var sums := {}               # frame: [ours, theirs]
var split := false           # the games are no longer the same

func _init(player: int, frames: int) -> void:
	me = player
	delay = frames
	ask = frames
	var none := pack({})
	for i in delay:
		mine[i] = none
		theirs[i] = none
	next_mine = delay
	next_theirs = delay
	confirmed = delay

static func pack(cmd: Dictionary) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(SIZE)
	var aim: Vector2 = cmd.get("aim", Vector2.ZERO)
	out.encode_s8(0, roundi(clampf(cmd.get("x", 0.0), -1, 1) * 127))
	out.encode_s8(1, roundi(clampf(cmd.get("y", 0.0), -1, 1) * 127))
	out.encode_s8(2, roundi(clampf(aim.x, -1, 1) * 127))
	out.encode_s8(3, roundi(clampf(aim.y, -1, 1) * 127))
	for i in BUTTONS.size():
		if cmd.get(BUTTONS[i], false):
			out[4 + i / 8] |= 1 << (i % 8)
	return out

static func unpack(b: PackedByteArray) -> Dictionary:
	var cmd := {"x": b.decode_s8(0) / 127.0, "y": b.decode_s8(1) / 127.0, "aim": Vector2(b.decode_s8(2) / 127.0, b.decode_s8(3) / 127.0)}
	for i in BUTTONS.size():
		cmd[BUTTONS[i]] = b[4 + i / 8] & (1 << (i % 8)) != 0
	return cmd

# Call once per frame. Reads the player's input when one is needed, and returns both players'
# commands, or [] if this frame has to wait.
func step(read: Callable) -> Array:
	patience -= 1
	window += 1
	if window >= WINDOW:
		window = 0
		waits = 0
	if next_mine <= frame + delay:
		mine[next_mine] = pack(read.call())
		next_mine += 1
	# Each side sees how far ahead of the other it seems. The delay of the line is in both
	# numbers, so half their difference is how far this game really is ahead.
	if patience <= 0 and (frame - their_frame) - their_lead >= 3:
		patience = 12
		return []
	if frame >= next_theirs:
		stalled += 1
		waits += 1
		if waits >= 3 and frame > 30 and stalled < 30:   # their inputs keep coming too late
			ask = mini(ask + 1, LONGEST)
			waits = 0
			window = 0
		return []
	stalled = 0
	var both := [unpack(mine[frame]), unpack(theirs[frame])]
	theirs.erase(frame)
	mine.erase(frame - 300)   # long confirmed
	frame += 1
	return both if me == 0 else [both[1], both[0]]

# Remember how the game looks after the frame just played.
func note(sum: int) -> void:
	if frame % CHECK == 0:
		compare(frame, 0, sum)

func compare(at: int, side: int, sum: int) -> void:
	if not sums.has(at):
		sums[at] = [null, null]
	sums[at][side] = sum
	if sums[at][0] != null and sums[at][1] != null:
		split = split or sums[at][0] != sums[at][1]
	for old in sums.keys():
		if old < at - CHECK * 20:
			sums.erase(old)

func write(b: StreamPeerBuffer) -> void:
	var count := mini(next_mine - confirmed, MOST)
	b.put_u32(frame)
	b.put_8(clampi(frame - their_frame, -128, 127))
	b.put_u32(next_theirs)
	var at := frame - frame % CHECK
	b.put_u32(at if sums.has(at) and sums[at][0] != null else 0)
	b.put_u32(sums[at][0] if sums.has(at) and sums[at][0] != null else 0)
	b.put_u8(ask)
	b.put_u32(confirmed)
	b.put_u8(count)
	for i in count:
		b.put_data(mine[confirmed + i])

func read(b: StreamPeerBuffer) -> void:
	if b.get_available_bytes() < 23:
		return
	var at := b.get_u32()
	var lead := b.get_8()
	var has := b.get_u32()
	var sum_at := b.get_u32()
	var sum := b.get_u32()
	var wish := b.get_u8()
	var first := b.get_u32()
	var count := b.get_u8()
	if count > MOST or b.get_available_bytes() != count * SIZE:
		return
	if at >= their_frame:   # packets can overtake each other
		their_frame = at
		their_lead = lead
	delay = clampi(wish, delay, LONGEST)
	while confirmed < has and confirmed < next_mine:
		confirmed += 1
	if sum_at > 0 and sum_at % CHECK == 0 and absi(sum_at - frame) < CHECK * 20:
		compare(sum_at, 1, sum)
	for i in count:
		var input: PackedByteArray = b.get_data(SIZE)[1]
		if first + i == next_theirs and next_theirs < frame + 600:
			theirs[next_theirs] = input
			next_theirs += 1
