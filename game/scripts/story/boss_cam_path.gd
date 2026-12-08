class_name BossCamPath
extends RefCounted
## The pure math of the boss entrance camera (BossEntranceCam): its clock, the route it flies, the spline through
## that route and the blend into the gameplay camera. No nodes, so it is all tested.

## An entrance is a slow showcase of the boss, then the way back to the player: the lane flight, or for Sitan the
## decay wave. Each ends BLEND seconds into the gameplay camera.
const FLIGHT := 4.2
const WAVE := 7.2
const BLEND := 1.0
const HANDOVER := 0.9      # from the showcase's last frame onto the flight's path
const SKIP_BLEND := 0.25
const START_FOV := 60.0
const RUSH_FOV := 77.0
const STEP_OUT := 4.5      # a boss is born inside its cave: it is held this far out, where it can be seen
const LOW := 0.75          # lens height over the boss's ground in the opening shot
const HIGH := 8.0          # and in flight, over the fences and the crowns of the trees
const SAMPLES := 12        # spline samples per route leg
const MIN_LEGS := 3        # lane points flown even when the player stands next to the cave
## Every boss with an entrance: its name card and its English title. A type not listed here never gets one.
const CARDS := {
	"boss": ["TIKBALANG KING", "The Horse Who Steals the Road"],
	"boss_kapre": ["KAPRE LORD", "The Smoking Giant of the Balete"],
	"boss_aswang": ["ASWANG MATRIARCH", "The Mother Who Hunts by Scent"],
	"boss_jiangshi": ["JIANGSHI ELDER", "The Hopping Magistrate"],
	"boss_penanggalan": ["PENANGGALAN MOTHER", "The Head That Flies by Night"],
	"boss_pontianak": ["PONTIANAK QUEEN", "The Weeper in White"],
	"boss_sitan": ["SITAN", "Lord of the Underworld"],
}


static func show_sec(type: String) -> float:
	return 4.4 if type in ["boss_kapre", "boss_sitan"] else 3.8


## Seconds from the showcase's end to the gameplay camera.
static func return_sec(type: String) -> float:
	return WAVE if type == "boss_sitan" else FLIGHT


## Seconds a boss's whole entrance lasts (the host holds the final boss this long).
static func total(type: String) -> float:
	return show_sec(type) + return_sec(type)


## Whatever happens, the player has control back by now.
static func timeout(type: String) -> float:
	return maxf(11.0, total(type) + 1.5)


## Eased 0..1 with no jerk at either end.
static func smooth(k: float) -> float:
	var x := clampf(k, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## How far along the route the camera is, `u` seconds into the flight: slow, fast, slow.
static func travel(u: float) -> float:
	return smooth(u / FLIGHT)


## The flight's speed at `u` as 0..1 of its peak (the middle): drives the fov rush.
static func rush(u: float) -> float:
	var x := clampf(u / FLIGHT, 0.0, 1.0)
	return 16.0 * x * x * (1.0 - x) * (1.0 - x)


## How much of the gameplay camera is in the picture, `u` seconds into a return `sec` long.
static func blend_weight(u: float, sec: float) -> float:
	if u >= sec:   # (the division below lands a hair under 1)
		return 1.0
	return smooth((u - (sec - BLEND)) / BLEND)


## The camera between pose `a` and pose `b`. At w = 1 it is exactly `b`: the hand over must not pop.
static func blend(a: Transform3D, b: Transform3D, w: float) -> Transform3D:
	if w >= 1.0:
		return b
	if w <= 0.0:
		return a
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), w)
	return Transform3D(Basis(q), a.origin.lerp(b.origin, w))


## The lane a creature that stands at `pos` has just come out of.
static func lane_of(pos: Vector3) -> String:
	var best := ""
	var best_d := INF
	for lane in LaneMap.ORDER:
		var p := LaneMap.approach_point(lane)
		var d := Vector2(p.x - pos.x, p.z - pos.z).length_squared()
		if d < best_d:
			best = lane
			best_d = d
	return best


## The points the camera flies: from `from`, down the lane, as far as the lane point nearest the player. Never to
## the lane's last point: that one is against the store's wall, and the flight would end nose first into it.
static func route(from: Vector3, lane_path: PackedVector3Array, player: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(from.x, 0.0, from.z)])
	if lane_path.size() < 2:
		return out
	var cut := 0
	var best_d := INF
	var legs := lane_path.size() - 1
	for i in legs:
		var d := Vector2(lane_path[i].x - player.x, lane_path[i].z - player.z).length_squared()
		if d < best_d:
			cut = i
			best_d = d
	cut = maxi(cut, mini(MIN_LEGS, legs) - 1)
	for i in cut + 1:
		out.append(Vector3(lane_path[i].x, 0.0, lane_path[i].z))
	return out


## A smooth line through every point of `pts` (centripetal Catmull-Rom: no loops or overshoot where a long leg
## meets a short one).
static func spline(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 2:
		return pts
	var out := PackedVector3Array([pts[0]])
	var last := pts.size() - 1
	for i in last:
		var a := pts[i]
		var b := pts[i + 1]
		var pre := pts[i - 1] if i > 0 else a * 2.0 - b
		var post := pts[i + 2] if i + 2 <= last else b * 2.0 - a
		var tb := maxf(sqrt(a.distance_to(b)), 0.001)
		var tpre := -maxf(sqrt(pre.distance_to(a)), 0.001)
		var tpost := tb + maxf(sqrt(b.distance_to(post)), 0.001)
		for s in range(1, SAMPLES + 1):
			out.append(a.cubic_interpolate_in_time(b, pre, post, float(s) / SAMPLES, tb, tpre, tpost))
	return out


## Metres from the start to each point of the line.
static func lengths(line: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var sum := 0.0
	for i in line.size():
		if i > 0:
			sum += line[i - 1].distance_to(line[i])
		out.append(sum)
	return out


## The point `dist` metres along the line; past either end it runs on straight, so a look-ahead never stops.
static func along(line: PackedVector3Array, cum: PackedFloat32Array, dist: float) -> Vector3:
	if line.size() < 2:
		return line[0] if line.size() == 1 else Vector3.ZERO
	var i := clampi(cum.bsearch(dist), 1, line.size() - 1)
	var span := cum[i] - cum[i - 1]
	if span <= 0.0001:
		return line[i]
	return line[i - 1] + (line[i] - line[i - 1]) * ((dist - cum[i - 1]) / span)


## Yaw and pitch (radians, no roll) of a camera that looks along `dir`.
static func aim(dir: Vector3) -> Vector2:
	var d := dir.normalized()
	return Vector2(atan2(-d.x, -d.z), asin(clampf(d.y, -1.0, 1.0)))
