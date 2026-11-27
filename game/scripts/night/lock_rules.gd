class_name LockRules
extends RefCounted
## The lock-on's pick (user 2026-11-27: "it will target the most nearest mob to where im looking at ahead ...
## not behind it, can be beside but not behind ... it will just hop to another in my sight. But when all are gone
## the toggle is automatically switched off"): the creature nearest the way you look, ahead or beside you.

## The farthest a lock reaches (metres from the player).
const REACH := 22.0
## Ahead or beside: at most this many degrees off the way you look (90 = level with you; more = a little behind).
const MAX_OFF_DEG := 100.0
## Two creatures about as far off the view as each other (within this many degrees): the nearer one.
const TIE_DEG := 5.0


## Index into `cands` of the creature to lock, or -1. Each candidate is {to: Vector2 (from the player to it, on
## the ground plane), ok: bool (alive, visible, not the one to skip)}. `look` is the way the view faces on the
## ground plane. Picks the smallest angle off `look` within MAX_OFF_DEG and REACH; near-equal angles go to
## the nearer creature.
static func pick_ahead(cands: Array, look: Vector2) -> int:
	if look.length() < 0.001:
		return -1
	var best := -1
	var best_deg := INF
	var best_dist := INF
	for i in cands.size():
		var c: Dictionary = cands[i]
		var to: Vector2 = c.get("to", Vector2.ZERO)
		var dist := to.length()
		if not bool(c.get("ok", false)) or dist > REACH:
			continue
		var deg := 0.0 if dist < 0.01 else rad_to_deg(absf(look.angle_to(to)))
		if deg > MAX_OFF_DEG:
			continue
		if best < 0 or deg < best_deg - TIE_DEG or (absf(deg - best_deg) <= TIE_DEG and dist < best_dist):
			best = i
			best_deg = deg
			best_dist = dist
	return best
