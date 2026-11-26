class_name NetReconcile
extends RefCounted
## Netcode steps 3-4 (docs/NETCODE.md), the parts with no scene in them.
##
## Owner side: the inputs this player has moved on but the host has not confirmed yet, each with where the
## body ended up after it (the prediction). When the host's state for input `seq` arrives, the inputs up to
## it are done; if the host put the body somewhere else, the owner snaps to the host's state and replays
## the rest on top (`pending` after `ack`). Host side: how many queued inputs to run this tick.

const FIX_EPS := 0.05        # metres: closer than this to the host's answer and the prediction stands
const TELEPORT_DIST := 4.0   # metres: a gap this big is a teleport (night start, a portal), not drift
const MAX_PENDING := 120     # two seconds of ticks unconfirmed: the oldest are dropped
const QUEUE_CALM := 2        # host: inputs waiting that count as a normal jitter buffer

var pending: Array = []      # [input, base_speed, predicted position], oldest first


## The owner moved on `input` (with walking speed `base_speed`) and landed at `pos`.
func record(input: Array, base_speed: float, pos: Vector3) -> void:
	pending.append([input, base_speed, pos])
	while pending.size() > MAX_PENDING:
		pending.pop_front()


func clear() -> void:
	pending.clear()


## The host has run every input up to `seq`: drop them, and return where the owner predicted the body after
## `seq` (Vector3.INF when that input is no longer here, e.g. dropped as too old or never recorded).
func ack(seq: int) -> Vector3:
	var predicted := Vector3.INF
	while not pending.is_empty() and PlayerInput.seq_of(pending[0][0]) <= seq:
		var e: Array = pending.pop_front()
		if PlayerInput.seq_of(e[0]) == seq:
			predicted = e[2]
	return predicted


## What to do with the host's position for an input the owner predicted at `predicted`:
## "keep" (close enough), "fix" (snap to the host and replay what is pending), "skip" (a teleport gap or no
## prediction to compare: the owner's own position stands, the host follows it).
static func verdict(predicted: Vector3, host: Vector3) -> String:
	if not predicted.is_finite() or not host.is_finite():
		return "skip"
	var d := predicted.distance_to(host)
	if d >= TELEPORT_DIST:
		return "skip"
	return "fix" if d > FIX_EPS else "keep"


## Host: inputs to run this tick from a queue of `waiting`. One a tick keeps the player's pace; when packets
## bunch up past the jitter buffer it catches up, so the host never falls further behind than QUEUE_CALM.
static func take_count(waiting: int) -> int:
	if waiting <= 0:
		return 0
	return maxi(1, waiting - QUEUE_CALM)
