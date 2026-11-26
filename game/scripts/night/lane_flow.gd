class_name LaneFlow
extends RefCounted
## The build phase's "creatures come this way" arrow: each open path's big red INCOMING arrow travels from
## its entrance along the path to the store, then starts over at the entrance. The arrows are in step:
## every path's arrow reaches the store at the same moment (shorter paths set off later in the cycle).
## group() gives GROUP points GAP apart (the arrow uses the lead one).

const GROUP := 3
const GAP := 1.1
const SPEED := 4.0     # meters per second
const PAUSE := 1.5     # seconds between a group reaching the store and the next one setting off
const LABEL_MERGE := 1.5   # meters: arrows closer than this share one label


## Lanes open tonight that were not open last night.
static func new_lanes(night: int) -> Array:
	var before: Array = LaneMap.lanes_for_night(night - 1) if night > 1 else []
	return LaneMap.lanes_for_night(night).filter(func(l): return not before.has(l))


static func length(lane: String) -> float:
	var p := LaneMap.path(lane)
	var total := 0.0
	for i in range(1, p.size()):
		total += p[i - 1].distance_to(p[i])
	return total


## Which arrows show their label. Paths join the same trunk and the arrows move in step, so on the trunk
## several sit on one spot and their "NEW PATH" and "INCOMING" labels were drawn over each other into an
## unreadable mess. `at`: lane -> arrow position. One label per spot; a new path's wins (it says more).
static func labelled(at: Dictionary, fresh: Array) -> Dictionary:
	var order: Array = at.keys()
	order.sort_custom(func(a: String, b: String) -> bool:
		if fresh.has(a) != fresh.has(b):
			return fresh.has(a)
		return a < b)   # a steady pick, so the label does not hop between lanes
	var shown: Array = []
	var out := {}
	for lane in order:
		var p: Vector3 = at[lane]
		var free := true
		for q in shown:
			if p.distance_to(q) < LABEL_MERGE:
				free = false
				break
		out[lane] = free
		if free:
			shown.append(p)
	return out


## The longest of `lanes` (sets the shared cycle).
static func longest(lanes: Array) -> float:
	var m := 0.0
	for l in lanes:
		m = maxf(m, length(l))
	return m


## Lane `lane`'s chevrons at time `t` (seconds): GROUP entries {pos, yaw (toward the store), alpha}. alpha 0
## when a chevron is not on the path at this point of the cycle (the count never changes: no flicker).
static func group(lane: String, t: float, cycle_len: float) -> Array:
	var out: Array = []
	var total := length(lane)
	var period := (cycle_len + GROUP * GAP) / SPEED + PAUSE
	var lead_from_store := cycle_len - fmod(t, period) * SPEED   # the lead chevron's distance to the store
	var p := LaneMap.path(lane)
	for k in GROUP:
		var from_store := lead_from_store + k * GAP
		var at := total - from_store   # distance from the entry
		if at < 0.0 or from_store < 0.0:
			out.append({"pos": p[0], "yaw": 0.0, "alpha": 0.0})
			continue
		var d := at
		for i in range(1, p.size()):
			var seg := p[i - 1].distance_to(p[i])
			if d <= seg or i == p.size() - 1:
				var dir := (p[i] - p[i - 1]).normalized()
				var fade := clampf(at / 1.5, 0.0, 1.0) * clampf(from_store / 1.5, 0.0, 1.0)
				out.append({"pos": p[i - 1] + dir * minf(d, seg), "yaw": atan2(dir.x, dir.z), "alpha": fade})
				break
			d -= seg
	return out
