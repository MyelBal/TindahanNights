class_name TowerLift
extends RefCounted
## The towers live underground by day (user: "towers hide in underground using smart high tech trapdoor like
## system that they will just come out animatedly chronologically in night then in morning they will hide and it
## should only trigger when back to store pov"). Each town pad is a steel trapdoor (the TowerManager's hatch):
## at night its doors swing down and the tower rides its lift deck up, one tower after another in the order they
## were built; when the players are back behind the counter in the morning they sink again, last built first.
## Rooftop pads cannot open into the store below: their panel flips over instead, bringing the tower up from
## its underside (user: "at the top or rooftop of store think of something else").
##
## Pure timing rules. Every peer runs them from the phase it sees, so no network traffic is needed.

## Seconds between one tower and the next, at most; a big town spreads its towers over MAX_SPREAD seconds.
const STAGGER := 0.45
const MAX_SPREAD := 6.0
## A rise: the lamp blinks, the doors swing down (DOORS_FROM..DOORS_TO), the lift comes up (LIFT_FROM..RISE_SEC).
const RISE_SEC := 1.8
const DOORS_FROM := 0.2
const DOORS_TO := 0.6
const LIFT_FROM := 0.5
## A sink: the lift goes down (0..LIFT_DOWN), then the doors swing shut (DOORS_SHUT_FROM..SINK_SEC).
const SINK_SEC := 1.5
const LIFT_DOWN := 0.95
const DOORS_SHUT_FROM := 0.95


## Are the towers up in this phase? Up from the night until the morning's store opens (the dawn report and the
## forest still show the town as the night left it); down by day, at closing time and on the title screen.
static func up_in(phase: String) -> bool:
	return phase in ["night", "dawn", "expedition"]


## Each tower's wait before it moves, {pad key: seconds}: `keys` in build order (s.towers keeps insertion order),
## the first built first when rising, the last built first when sinking.
static func delays(keys: Array, up: bool) -> Dictionary:
	var out := {}
	var n := keys.size()
	var step := minf(STAGGER, MAX_SPREAD / float(maxi(1, n - 1)))
	for i in n:
		out[keys[i]] = step * float(i if up else n - 1 - i)
	return out


## Where a move stands `t` seconds in: {"lift": 0 down .. 1 up (overshoots a little on the way up), "doors":
## 0 shut .. 1 open, "busy": the lamp blinks}. t < 0 is still waiting.
static func at(up: bool, t: float) -> Dictionary:
	if up:
		if t <= 0.0:
			return {"lift": 0.0, "doors": 0.0, "busy": t > -0.6}
		var doors := smoothstep(DOORS_FROM, DOORS_TO, t)
		var k := clampf((t - LIFT_FROM) / (RISE_SEC - LIFT_FROM), 0.0, 1.0)
		return {"lift": _out_back(k), "doors": doors, "busy": t < RISE_SEC}
	if t <= 0.0:
		return {"lift": 1.0, "doors": 1.0, "busy": t > -0.6}
	var down := clampf(t / LIFT_DOWN, 0.0, 1.0)
	return {"lift": 1.0 - down * down, "doors": 1.0 - smoothstep(DOORS_SHUT_FROM, SINK_SEC, t), "busy": t < SINK_SEC}


static func done(up: bool, t: float) -> bool:
	return t >= (RISE_SEC if up else SINK_SEC)


## 0 -> 1 with a small overshoot at the end: the lift clunks into place.
static func _out_back(k: float) -> float:
	var c := 1.4
	var x := k - 1.0
	return 1.0 + (c + 1.0) * x * x * x + c * x * x
