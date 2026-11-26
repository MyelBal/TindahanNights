class_name LockRules
extends RefCounted
## Ctrl lock-on, chained (user: "when i press ctrl key auto aim after killing the target mob it will transfer to
## the next ... until i press ctrl again"): which creature the lock moves to when the locked one dies.

## The farthest a chained lock reaches for its next creature (metres from the player).
const REACH := 22.0


## Index into `cands` of the next creature to lock, or -1 if none. Each candidate is {screen: Vector2 (where
## it shows), lane: String ("" if not known, e.g. on a client), ok: bool (in front of the camera and in reach)}.
## Creatures on `lane` (the one the dead creature walked) come first, nearest `center` (the view's centre);
## with none left on that lane, the nearest to `center` of the rest.
static func next_target(cands: Array, lane: String, center: Vector2) -> int:
	var best := -1
	var best_d := INF
	var same_lane := false
	for i in cands.size():
		var c: Dictionary = cands[i]
		if not bool(c.get("ok", false)):
			continue
		var on_lane := lane != "" and str(c.get("lane", "")) == lane
		var d := (c.screen as Vector2).distance_to(center)
		if on_lane and not same_lane:   # the first on the lane beats any off it
			same_lane = true
			best = i
			best_d = d
		elif on_lane == same_lane and d < best_d:
			best = i
			best_d = d
	return best
