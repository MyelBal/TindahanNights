class_name RamRules
extends RefCounted
## The Jeepney Garage tower's vehicles, as pure rules. A vehicle comes up out of the hatch in front of the
## store and drives a random open lane against the creatures' flow, all the way out to their cave (sortie). Each creature it rams takes
## damage equal to what is left of the vehicle's health (up to the creature's own health), and the vehicle
## loses that creature's health: a 30-health car clears three 10-health creatures, then it is spent and
## EXPLODES (splash damage and knockback around it). It also explodes when it reaches the entrance.
## The tank also fires shells at creatures ahead as it drives.


## Ram a creature: returns {"dealt": damage to the creature, "left": vehicle health afterwards}.
static func ram(vehicle_hp: int, creature_hp: int) -> Dictionary:
	var dealt := mini(vehicle_hp, creature_hp)
	return {"dealt": dealt, "left": maxi(0, vehicle_hp - creature_hp)}


## Where a vehicle starts on a lane (the lane point nearest the garage) and the points it drives through
## after that, toward the entrance (index 0). `path` is the lane from the entrance to the store.
static func route(path: PackedVector3Array, garage: Vector3) -> PackedVector3Array:
	var best_i := 0
	var best_t := 0.0
	var bd := INF
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var ab := b - a
		var t := clampf((garage - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var p := a + ab * t
		var d := Vector2(p.x - garage.x, p.z - garage.z).length()
		if d < bd:
			bd = d
			best_i = i
			best_t = t
	var out := PackedVector3Array()
	out.append(path[best_i - 1].lerp(path[best_i], best_t))
	for k in range(best_i - 1, -1, -1):
		out.append(path[k])
	return out


## Where the garage's vehicles come up at night: a hatch in the ground right in front of the store's door,
## on the trunk path (every lane ends at the store's front door).
const HATCH := Vector3(0.15, 0, -1.2)


## A sortie: from the hatch by the store, out along the whole lane against the creatures' flow (its points
## from the store end back to its entry point), and on to `cave`, where the creatures come from.
## `path` runs from the entry point to the store's door (its last point, which is behind the hatch).
static func sortie(path: PackedVector3Array, cave: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([HATCH])
	for k in range(path.size() - 2, -1, -1):
		out.append(path[k])
	out.append(cave)
	return out


## Where a Bakod fence or the Tanod Outpost's tanods hold the lane for a tower at `at`: the nearest point of
## any open lane within `reach` m, and the lane's direction there toward its entrance. {"pos": Vector3.INF}
## when no lane is in reach.
static func rally(lanes: Array, at: Vector3, reach: float) -> Dictionary:
	var best := {"pos": Vector3.INF, "dir": Vector3.FORWARD}
	var bd := reach
	for lane in lanes:
		var r := route(LaneMap.path(lane), at)
		var d := Vector2(r[0].x - at.x, r[0].z - at.z).length()
		if d < bd:
			bd = d
			var dir := (r[1] - r[0]) if r.size() > 1 else Vector3.FORWARD
			dir.y = 0.0
			best = {"pos": r[0], "dir": dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD}
	return best


## Distance from `p` to the nearest point of `path` (ground plane).
static func dist_to_path(path: PackedVector3Array, p: Vector3) -> float:
	var bd := INF
	for i in range(1, path.size()):
		var a := Vector2(path[i - 1].x, path[i - 1].z)
		var b := Vector2(path[i].x, path[i].z)
		var q := Vector2(p.x, p.z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		bd = minf(bd, q.distance_to(a + ab * t))
	return bd
