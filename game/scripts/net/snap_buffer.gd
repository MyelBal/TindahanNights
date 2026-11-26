class_name SnapBuffer
extends RefCounted
## Netcode step 4b (docs/NETCODE.md): the partner drawn a little in the past, between two positions that
## really arrived, so their motion is smooth and lands on the same places in the same order as on their own
## screen. Positions are pushed with the time they arrived; `sample` reads the path DELAY seconds back.

const DELAY := 0.1           # seconds behind: about two updates at 30 Hz, so one late packet does not stall
const KEEP := 1.0            # seconds of history kept
const JUMP_DIST := 4.0       # a gap this big between two updates is a teleport: start the path over there
## Updates come only when the partner moves: after a pause this long they stood still until just before the
## new update (one update interval), not drifting across the whole pause.
const STILL := 0.2
const STEP := 1.0 / 30.0

var _times: Array[float] = []
var _points: Array[Vector3] = []


func push(t: float, p: Vector3) -> void:
	if not p.is_finite():
		return
	if not _times.is_empty():
		if t <= _times[-1]:
			return   # out of order or the same instant: the newer one already stands
		if p.distance_to(_points[-1]) >= JUMP_DIST:
			clear()
		elif t - _times[-1] > STILL:
			_times.append(t - STEP)
			_points.append(_points[-1])
	_times.append(t)
	_points.append(p)
	while _times.size() > 2 and _times[0] < t - KEEP:
		_times.pop_front()
		_points.pop_front()


func clear() -> void:
	_times.clear()
	_points.clear()


func size() -> int:
	return _times.size()


## Where the partner was at `t` (pass now - DELAY): between the two updates around it, the first one before
## the path starts, the last one after it ends (held, never guessed ahead). Vector3.INF when empty.
func sample(t: float) -> Vector3:
	if _times.is_empty():
		return Vector3.INF
	if t <= _times[0]:
		return _points[0]
	if t >= _times[-1]:
		return _points[-1]
	var i := _times.bsearch(t)   # the first update at or after t
	var k := (t - _times[i - 1]) / (_times[i] - _times[i - 1])
	return _points[i - 1].lerp(_points[i], k)
