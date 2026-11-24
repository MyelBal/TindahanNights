class_name LaneFlow
extends RefCounted
## The gliding chevrons that show, in the build phase, where creatures will walk: along every open path from
## its entry point to the store. Spacing is counted back from the store, so on the shared trunk and wherever
## paths merge the chevrons of different paths sit on the same spots and move in step. Paths opened for the
## first time tonight are drawn (on their own stretch) in red.


## Lanes open tonight that were not open last night.
static func new_lanes(night: int) -> Array:
	var before: Array = LaneMap.lanes_for_night(night - 1) if night > 1 else []
	return LaneMap.lanes_for_night(night).filter(func(l): return not before.has(l))


## Chevrons: [{pos, yaw (facing toward the store), fresh, fade}]. `travel` = meters moved so far.
## Old lanes are laid first, so a stretch shared with an old lane keeps the old color; each spot once.
static func chevrons(lanes: Array, fresh: Array, travel: float, spacing: float) -> Array:
	var out: Array = []
	var seen := {}
	var order: Array = lanes.filter(func(l): return not fresh.has(l)) + lanes.filter(func(l): return fresh.has(l))
	var phase := fmod(travel, spacing)
	for lane in order:
		var p := LaneMap.path(lane)
		var total := 0.0
		for i in range(1, p.size()):
			total += p[i - 1].distance_to(p[i])
		var from_store := spacing - phase   # distance back from the store of the nearest chevron
		while from_store < total:
			var at := total - from_store      # distance from the entry
			var d := at
			for i in range(1, p.size()):
				var seg := p[i - 1].distance_to(p[i])
				if d <= seg or i == p.size() - 1:
					var dir := (p[i] - p[i - 1]).normalized()
					var pos := p[i - 1] + dir * minf(d, seg)
					var key := Vector2i(roundi(pos.x * 2.0), roundi(pos.z * 2.0))
					if not seen.has(key):
						seen[key] = true
						# Fade in at the entry and out at the store.
						var fade := clampf(at / 2.0, 0.0, 1.0) * clampf(from_store / 2.0, 0.0, 1.0)
						out.append({"pos": pos, "yaw": atan2(dir.x, dir.z), "fresh": fresh.has(lane), "fade": fade})
					break
				d -= seg
			from_store += spacing
	return out
