class_name RamRules
extends RefCounted
## The Jeepney Garage tower's vehicles, as pure rules. A vehicle drives down the creature lane nearest its
## garage, against the creatures' flow (from the store end toward the entrance). Each creature it rams takes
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
