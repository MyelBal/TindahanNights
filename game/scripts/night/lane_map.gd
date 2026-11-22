class_name LaneMap
extends RefCounted
## Enemy paths (world meters, y = 0) from the map edge to a store wall. Creatures walk these waypoints;
## the terrain is carved so nothing blocks them, and tower build pads sit beside them.

const WIDTH := 1.7  # path width in meters

const LANES := {
	"north": [Vector3(-8.0, 0, -21.6), Vector3(-6.0, 0, -18.6), Vector3(-1.0, 0, -19.4), Vector3(2.6, 0, -16.6), Vector3(0.6, 0, -13.4)],
	"east": [Vector3(21.6, 0, -1.2), Vector3(16.0, 0, -1.6), Vector3(11.0, 0, -2.8), Vector3(7.6, 0, -1.6), Vector3(6.2, 0, -3.4), Vector3(5.9, 0, -6.9)],
	"west": [Vector3(-21.6, 0, -3.2), Vector3(-17.0, 0, -2.2), Vector3(-12.5, 0, -1.0), Vector3(-8.0, 0, -2.0), Vector3(-6.4, 0, -3.8), Vector3(-5.9, 0, -6.9)],
	# From night 3: up from the rice fields, between the south houses, to the store's front.
	"south": [Vector3(2.0, 0, 21.6), Vector3(1.5, 0, 17.0), Vector3(-2.0, 0, 12.5), Vector3(0.8, 0, 8.0), Vector3(0.0, 0, 3.0), Vector3(0.3, 0, -3.4)],
}
## Lanes in use on a night (the south lane opens on night 3).
static func lanes_for_night(n: int) -> Array:
	return ["north", "east", "west", "south"] if n >= SOUTH_FROM else ["north", "east", "west"]


const SOUTH_FROM := 3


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
	return PackedVector3Array(LANES.get(lane, LANES["north"]))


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
