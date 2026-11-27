class_name NetInterp
extends RefCounted
## The partner drawn a little in the past, between two of their states that really arrived (docs/NETCODE.md).
## Each state carries the SENDER's time (its physics frame), so the path keeps the spacing it had on their
## screen: a late packet does not make them speed up or stall, which is what made the 30 Hz try of round 3
## jerky (it timed states by arrival). How far back to draw (the playout delay) follows the link: one send
## interval plus the arrival jitter of the last WINDOW seconds, so a steady link is drawn ~50 ms behind and a
## jittery one further. The playout clock slews (at most SLEW faster or slower) instead of jumping, so a change
## of delay never shows as a hitch. Past the newest state it carries on along the last velocity for at most
## EXTRAPOLATE seconds, then holds.

const JUMP_DIST := 4.0     # m between two states: a teleport, start the path over there
const KEEP := 1.0          # s of states kept behind the newest
const WINDOW := 2.0        # s of arrivals for the latency and jitter estimate
const MIN_DELAY := 0.03
const MAX_DELAY := 0.35
const MARGIN := 0.01       # s added to the jitter estimate
const SLEW := 0.1          # the playout clock runs at 0.9x to 1.1x real time to reach its target
const GAIN := 2.0          # 1/s: how hard it steers toward the target delay inside SLEW
const RESYNC := 0.25       # s off the target: jump instead of slewing (a new path, a long stall)
const EXTRAPOLATE := 0.1

var yaw := 0.0             # set by sample(): the facing at the drawn instant
var pitch := 0.0
var delay := 0.0           # the current target playout delay (for logs and tests)

var _t: Array[float] = []      # sender seconds
var _p: Array[Vector3] = []
var _yaw: Array[float] = []
var _pitch: Array[float] = []
var _arr: Array[float] = []    # arrival seconds (local clock), for the window
var _lat: Array[float] = []    # arrival - sender seconds: clock offset plus this state's trip
var _play := NAN               # the instant drawn, in the sender's clock


## One state that arrived at `arrival` (local seconds), stamped `sent` by the sender's clock (seconds).
## Returns false when it was dropped (older than the newest, or not finite).
func push(sent: float, arrival: float, pos: Vector3, yaw_: float, pitch_: float) -> bool:
	if not pos.is_finite() or not is_finite(sent) or not is_finite(arrival) or not is_finite(yaw_) \
			or not is_finite(pitch_):
		return false
	if not _t.is_empty():
		if sent <= _t[-1]:
			return false
		if pos.distance_to(_p[-1]) >= JUMP_DIST:
			clear()
	_t.append(sent)
	_p.append(pos)
	_yaw.append(yaw_)
	_pitch.append(pitch_)
	while _t.size() > 2 and _t[0] < sent - KEEP:
		_t.pop_front()
		_p.pop_front()
		_yaw.pop_front()
		_pitch.pop_front()
	_arr.append(arrival)
	_lat.append(arrival - sent)
	while _arr.size() > 2 and _arr[0] < arrival - WINDOW:
		_arr.pop_front()
		_lat.pop_front()
	return true


func clear() -> void:
	_t.clear()
	_p.clear()
	_yaw.clear()
	_pitch.clear()
	_arr.clear()
	_lat.clear()
	_play = NAN


func size() -> int:
	return _t.size()


## Where to draw the partner at local time `now`, `dt` seconds after the last call. Vector3.INF when nothing
## has arrived yet. Sets `yaw` and `pitch` too.
func sample(now: float, dt: float) -> Vector3:
	if _t.is_empty():
		return Vector3.INF
	var lo := INF
	var hi := -INF
	for x in _lat:
		lo = minf(lo, x)
		hi = maxf(hi, x)
	var interval := (_t[-1] - _t[0]) / (_t.size() - 1) if _t.size() > 1 else 0.0
	delay = clampf(interval + (hi - lo) + MARGIN, MIN_DELAY, MAX_DELAY)
	var target := now - lo - delay   # the sender's instant to draw: the newest that surely arrived, minus delay
	if is_nan(_play) or absf(target - _play) > RESYNC:
		_play = target
	else:
		_play += dt * (1.0 + clampf((target - _play) * GAIN, -SLEW, SLEW))
	return _at(_play)


func _at(t: float) -> Vector3:
	var n := _t.size()
	if t <= _t[0] or n == 1:
		yaw = _yaw[0] if t <= _t[0] else _yaw[-1]
		pitch = _pitch[0] if t <= _t[0] else _pitch[-1]
		return _p[0] if t <= _t[0] else _p[-1]
	if t >= _t[-1]:
		yaw = _yaw[-1]
		pitch = _pitch[-1]
		var ahead := minf(t - _t[-1], EXTRAPOLATE)
		var v := (_p[-1] - _p[-2]) / (_t[-1] - _t[-2])
		v.y = 0.0   # along the ground only: carrying on a jump would sink them into the floor
		return _p[-1] + v * ahead
	var i := _t.bsearch(t)   # the first state at or after t
	var k := (t - _t[i - 1]) / (_t[i] - _t[i - 1])
	yaw = lerp_angle(_yaw[i - 1], _yaw[i], k)
	pitch = lerpf(_pitch[i - 1], _pitch[i], k)
	return _p[i - 1].lerp(_p[i], k)
