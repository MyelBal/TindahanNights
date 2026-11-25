class_name LaneMap
extends RefCounted
## Enemy paths (world meters, y = 0) from the map edge to a store wall. Creatures walk these waypoints;
## the terrain is carved so nothing blocks them, and tower build pads sit beside them.

const WIDTH := 1.7  # path width in meters

## Classic tower defense: ONE path reaches the store (the trunk, up to its front door). Out in the town it
## branches, and branches again, toward ten entry points at the town's edge (26 m out); each night opens more
## of them (2, 4, 6, then all 10). Every lane below is the full walk from its entry point to the store, so
## lanes share their inner points (the junctions and the trunk). Routes go around the neighbors' houses and
## the biggest store any tier grows into (StoreLayout.MAX_RECT, x -9.3..6.2, z -20.5..-4.5): the north lanes
## run 3 m clear of it (x -12.3 and 9.3), so no upgrade ever reaches a lane and the roof pads stay in reach.
## Junctions: J0 trunk top (0.4, 8.5); J1W (-6.5, 10.5), J1E (7.0, 10.5); J2W (-9.5, 4.0), J2E (9.5, 4.0).
const E := 25.6   # entry points sit on this edge (the town is 26 m to a side)
const LANES := {
	"south_w": [Vector3(-5.0, 0, E), Vector3(-6.5, 0, 16.0), Vector3(-6.5, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"south_e": [Vector3(6.0, 0, E), Vector3(7.5, 0, 16.0), Vector3(7.0, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"west": [Vector3(-E, 0, 2.0), Vector3(-15.0, 0, 3.0), Vector3(-9.5, 0, 4.0), Vector3(-6.5, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"east": [Vector3(E, 0, 2.5), Vector3(15.0, 0, 3.5), Vector3(9.5, 0, 4.0), Vector3(7.0, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"north_w": [Vector3(-12.3, 0, -E), Vector3(-12.3, 0, -14.0), Vector3(-12.3, 0, -4.0), Vector3(-11.8, 0, 0.5), Vector3(-9.5, 0, 4.0), Vector3(-6.5, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"north_e": [Vector3(9.3, 0, -E), Vector3(9.3, 0, -15.5), Vector3(9.3, 0, -6.0), Vector3(9.3, 0, 0.0), Vector3(9.5, 0, 4.0), Vector3(7.0, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"far_sw": [Vector3(-E, 0, 16.5), Vector3(-15.5, 0, 15.5), Vector3(-10.0, 0, 14.0), Vector3(-6.5, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"far_se": [Vector3(E, 0, 16.5), Vector3(15.5, 0, 15.5), Vector3(10.0, 0, 14.6), Vector3(7.0, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"far_nw": [Vector3(-E, 0, -17.0), Vector3(-18.0, 0, -17.0), Vector3(-12.3, 0, -14.0), Vector3(-12.3, 0, -4.0), Vector3(-11.8, 0, 0.5), Vector3(-9.5, 0, 4.0), Vector3(-6.5, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
	"far_ne": [Vector3(E, 0, -17.5), Vector3(17.0, 0, -17.5), Vector3(9.3, 0, -15.5), Vector3(9.3, 0, -6.0), Vector3(9.3, 0, 0.0), Vector3(9.5, 0, 4.0), Vector3(7.0, 0, 10.5), Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
}
## The order entry points open in.
const ORDER := ["south_w", "south_e", "west", "east", "north_w", "north_e", "far_sw", "far_se", "far_nw", "far_ne"]
## Where the single path begins: every lane ends with these points (trunk top, then the store's front).
const TRUNK := [Vector3(0.4, 0, 8.5), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)]
const NAMES := {"south_w": "south-west", "south_e": "south-east", "west": "west", "east": "east", "north_w": "north-west",
	"north_e": "north-east", "far_sw": "far south-west", "far_se": "far south-east", "far_nw": "far north-west", "far_ne": "far north-east"}


## How many entry points are open on night `n`: 2, then 4 (night 2), 6 (night 4), 10 (night 6 on).
static func open_count(n: int) -> int:
	if n >= 6:
		return 10
	if n >= 4:
		return 6
	if n >= 2:
		return 4
	return 2


## Lanes (entry points) in use on a night.
static func lanes_for_night(n: int) -> Array:
	return ORDER.slice(0, open_count(n))


## A short "from ..." text for the lanes of a night.
static func describe(lanes: Array) -> String:
	return "%d entry points" % lanes.size() if lanes.size() > 3 else ", ".join(lanes.map(func(l): return str(NAMES.get(l, l))))


## How far out in the hills creatures start before walking down to a lane's first point.
const APPROACH := 18.0


## The trail start for a lane: out beyond the town edge, in line with the lane's first leg.
static func approach_point(lane: String) -> Vector3:
	var p := path(lane)
	var out := (p[0] - p[1])
	out.y = 0.0
	return p[0] + out.normalized() * APPROACH


## Distance (XZ) from `pos` to the nearest approach trail (hill start to lane start).
static func dist_to_trails(pos: Vector3) -> float:
	var best := INF
	for lane in LANES:
		var a := approach_point(lane)
		var b: Vector3 = path(lane)[0]
		best = minf(best, seg_dist(Vector2(pos.x, pos.z), Vector2(a.x, a.z), Vector2(b.x, b.z)))
	return best


static func path(lane: String) -> PackedVector3Array:
	return PackedVector3Array(LANES.get(lane, LANES["south_w"]))


static func length(lane: String) -> float:
	var p := path(lane)
	var total := 0.0
	for i in range(1, p.size()):
		total += p[i - 1].distance_to(p[i])
	return total


## Shortest distance from `pos` (XZ) to any lane segment.
static func dist_to_lanes(pos: Vector3) -> float:
	var best := INF
	for lane in LANES:
		var p: Array = LANES[lane]
		for i in range(1, p.size()):
			best = minf(best, seg_dist(Vector2(pos.x, pos.z), Vector2(p[i - 1].x, p[i - 1].z), Vector2(p[i].x, p[i].z)))
	return best


static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Candidate build pads: every `step` meters along each lane, alternating sides, `offset` meters out.
## The town builder filters these against buildings, trees and other pads.
static func pad_candidates(step := 3.2, offset := 2.4) -> PackedVector3Array:
	var out := PackedVector3Array()
	for lane in LANES:
		var p: Array = LANES[lane]
		var travelled := step * 0.6
		var side := 1.0
		for i in range(1, p.size()):
			var a: Vector3 = p[i - 1]
			var b: Vector3 = p[i]
			var seg := a.distance_to(b)
			var dir := (b - a).normalized()
			var normal := Vector3(-dir.z, 0, dir.x)
			while travelled <= seg:
				out.append(a + dir * travelled + normal * offset * side)
				side = -side
				travelled += step
			travelled -= seg
	return out
