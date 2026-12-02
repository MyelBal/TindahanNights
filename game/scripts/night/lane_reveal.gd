class_name LaneReveal
extends RefCounted
## Which creature paths the town shows (user: "dont lay out all paths from the very beginning it should just
## appear in animated style ... pre appearance so you know which paths will be risen then the cave"). A path is
## not in the ground until the night it first opens (LaneMap.lanes_for_night): that night its dirt rises from
## the town out to the edge, then the place the creatures come from rises at its end. From the night or day
## before, the next path to open shows as a faint ghost, so the players can plan their towers for it. Pads
## along a path come up with it.
##
## Pure rules on the game state; LanePaths draws them and TowerRules refuses a tower on a pad still in the ground.

## Where each path's creatures come from (user: "some are not cave some can be a very dense forest ... some
## are tree"): a cave in the hills, a dense thicket of dark forest, or a giant balete tree (the spirits' tree).
const ORIGIN := {"south_w": "cave", "south_e": "balete", "west": "thicket", "east": "cave", "north_w": "balete",
	"north_e": "thicket", "far_sw": "thicket", "far_se": "balete", "far_nw": "cave", "far_ne": "thicket"}
## A pad belongs to the earliest path within this distance (pads sit LaneMap.pad_candidates' 2.4 m out).
const PAD_REACH := 3.0


## The night whose paths stand open now: tonight during the night and until the next morning (dawn, the
## forest); during the day, last night's (s.day is tonight's number from the morning on: StoreRules.next_day).
static func night_of(s: Dictionary) -> int:
	var d := int(s.get("day", 1))
	return d if str(s.get("phase", "")) in ["night", "dawn", "expedition"] else d - 1


## The paths in the ground now, in LaneMap.ORDER (night 0 = the first night's two, there from the start).
static func revealed(s: Dictionary) -> Array:
	return LaneMap.lanes_for_night(maxi(0, night_of(s)))


## The paths that open on the next night: shown as ghosts until then.
static func coming(s: Dictionary) -> Array:
	var now := revealed(s)
	return LaneMap.lanes_for_night(maxi(0, night_of(s)) + 1).filter(func(l): return not now.has(l))


## How a path shows now: "open", "ghost" (opens next night) or "" (still in the ground).
static func state(s: Dictionary, lane: String) -> String:
	if revealed(s).has(lane):
		return "open"
	return "ghost" if coming(s).has(lane) else ""


static func origin(lane: String) -> String:
	return str(ORIGIN.get(lane, "cave"))


## The path a town pad at `p` belongs to: the earliest (LaneMap.ORDER) within PAD_REACH, else the nearest.
static func pad_lane(p: Vector3) -> String:
	var nearest := ""
	var best := INF
	for lane in LaneMap.ORDER:
		var d := _dist_to_lane(p, lane)
		if d <= PAD_REACH:
			return lane
		if d < best:
			best = d
			nearest = lane
	return nearest


## Is town pad `pad` (TowerRules.pad_positions) out of the ground? The store's lot and roof pads always are,
## and so is a pad that already has a tower (an old save built along every path from the first night).
static func pad_open(s: Dictionary, pad: int) -> bool:
	if s.get("towers", {}).has(str(pad)):
		return true
	var pp: PackedVector3Array = TowerRules.pad_positions
	if pad < 0 or pad >= pp.size() or pad >= TowerRules.lot_from:
		return true
	return revealed(s).has(pad_lane(pp[pad]))


static func _dist_to_lane(p: Vector3, lane: String) -> float:
	var pts: Array = LaneMap.LANES[lane]
	var best := INF
	for i in range(1, pts.size()):
		best = minf(best, LaneMap.seg_dist(Vector2(p.x, p.z), Vector2(pts[i - 1].x, pts[i - 1].z), Vector2(pts[i].x, pts[i].z)))
	return best


## Every ground cell (`cell` m squares, keyed by Vector2i) of the paths and their trails out to the hills,
## each given to the earliest path (LaneMap.ORDER) that crosses it: {lane: {Vector2i: along}}, where `along`
## is how far the cell lies along that path's own stretch, 0 where it leaves the earlier paths, 1 at the
## creatures' end of its trail (the dirt rises in that order).
static func cells(cell := 0.25) -> Dictionary:
	var taken := {}
	var out := {}
	for lane in LaneMap.ORDER:
		var pts := _full_path(lane)   # from the hills (the creatures' end) to the store
		var trail_len: float = pts[0].distance_to(pts[1])
		var best := {}   # Vector2i -> Vector2(distance to the path, metres along it from the hills)
		var run := 0.0
		for i in range(1, pts.size()):
			var a := Vector2(pts[i - 1].x, pts[i - 1].z)
			var b := Vector2(pts[i].x, pts[i].z)
			var ab := b - a
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * TRAIL_HALF
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * TRAIL_HALF
			for cx in range(floori(lo.x / cell), ceili(hi.x / cell) + 1):
				for cz in range(floori(lo.y / cell), ceili(hi.y / cell) + 1):
					var c := Vector2((cx + 0.5) * cell, (cz + 0.5) * cell)
					var k := clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
					var d := c.distance_to(a + ab * k)
					var key := Vector2i(cx, cz)
					if d <= TRAIL_HALF and (not best.has(key) or d < (best[key] as Vector2).x):
						best[key] = Vector2(d, run + ab.length() * k)
			run += ab.length()
		var own := {}
		for key in best:
			var h: Vector2 = best[key]
			if not taken.has(key) and h.x <= _half_width(h.y, trail_len):
				own[key] = h.y
		# Along this path's own stretch: 0 where it leaves the earlier paths (or at the store), 1 out at the hills.
		var far := 0.0
		for key in own:
			far = maxf(far, float(own[key]))
		for key in own:
			own[key] = clampf(1.0 - float(own[key]) / maxf(far, 0.01), 0.0, 1.0)
			taken[key] = true
		out[lane] = own
	return out


## Half the trail's width out in the hills (TerrainRules.on_trail) and on the town's paths (LaneMap.WIDTH).
const TRAIL_HALF := 1.2


static func _half_width(from_hills: float, trail_len: float) -> float:
	return TRAIL_HALF if from_hills < trail_len else LaneMap.WIDTH * 0.5


## A path from the creatures' end of its trail (LaneMap.approach_point) to the store.
static func _full_path(lane: String) -> Array:
	var pts: Array = [LaneMap.approach_point(lane)]
	pts.append_array(LaneMap.LANES[lane])
	return pts
