class_name PlayerInput
extends RefCounted
## One physics tick of a player's controls, as sent to the host (docs/NETCODE.md, step 1): where they move
## (a world-space vector, length <= 1), where they look (yaw, pitch), which buttons are held, stamped with a
## sequence number that only grows. Sent unreliably every tick with the previous REDUNDANCY - 1 inputs
## repeated, so one lost packet costs nothing; the host keeps only valid inputs newer than the last it took.
##
## On the wire an input is a plain Array (RPC-friendly, no objects): [seq, tick, move_x, move_z, yaw, pitch, buttons].

const JUMP := 1
const SPRINT := 2
const FIRE := 4
const ADS := 8
const INTERACT := 16
const FIRST_PERSON := 32     # walking at the first-person speed (the store by day, the first-person fight)
const DASH := 64             # a dash tick (the host keeps its own dash timer: it cannot be held on)
const ALL_BUTTONS := JUMP | SPRINT | FIRE | ADS | INTERACT | FIRST_PERSON | DASH

const REDUNDANCY := 3        # inputs per packet: this tick's and the two before it
const SIZE := 7              # fields per input on the wire
const PITCH_MAX := 1.6       # a little past the view's own clamp (1.35) for rounding; beyond it is a forged packet
## A sequence may skip ahead (lost packets, a hitch) but not by more than this: a jump of a minute of ticks is
## a forged or corrupt packet, and taking it would make every honest input after it look stale.
const SEQ_JUMP_MAX := 3600


static func pack(seq: int, tick: int, move: Vector2, yaw: float, pitch: float, buttons: int) -> Array:
	return [seq, tick, move.x, move.y, yaw, pitch, buttons]


static func seq_of(a: Array) -> int:
	return int(a[0])


static func move_of(a: Array) -> Vector2:
	return Vector2(float(a[2]), float(a[3]))


static func buttons_of(a: Array) -> int:
	return int(a[6])


## The host's boundary check of one input (fail closed: anything unexpected is false).
static func valid(a: Variant, last_seq: int) -> bool:
	if not a is Array or (a as Array).size() != SIZE:
		return false
	var arr: Array = a
	if typeof(arr[0]) != TYPE_INT or typeof(arr[1]) != TYPE_INT or typeof(arr[6]) != TYPE_INT:
		return false
	for i in range(2, 6):
		if typeof(arr[i]) != TYPE_FLOAT or not is_finite(float(arr[i])):
			return false
	var seq := int(arr[0])
	if seq <= last_seq or seq - last_seq > SEQ_JUMP_MAX:
		return false
	if move_of(arr).length() > 1.0001:
		return false
	if absf(float(arr[5])) > PITCH_MAX:
		return false
	var b := int(arr[6])
	return b >= 0 and (b & ~ALL_BUTTONS) == 0


## The host takes a packet: the inputs in it newer than `last_seq`, oldest first, each one checked. A packet
## that is not a list of at most REDUNDANCY inputs is dropped whole. Repeats of inputs already taken are
## skipped silently (that is the redundancy working); an invalid input is dropped and the rest still count.
static func accept(packet: Variant, last_seq: int) -> Array:
	var out: Array = []
	if not packet is Array or (packet as Array).size() > REDUNDANCY:
		return out
	var ordered: Array = []
	for a in packet:
		if a is Array and (a as Array).size() == SIZE and typeof(a[0]) == TYPE_INT:
			ordered.append(a)
	ordered.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) < int(y[0]))
	var newest := last_seq
	for a in ordered:
		if valid(a, newest):
			out.append(a)
			newest = seq_of(a)
	return out
