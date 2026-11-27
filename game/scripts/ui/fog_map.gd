class_name FogMap
extends RefCounted
## The forest map's fog of war: which ground the two of you have walked near on this trip.
## User test 2026-11-27: "make the map HUD dark as we move and set foot on land it will paint it little by little
## so we know which ways we have not explored". The forest is endless, so this is a sparse set of CELL-sized
## squares (forest coordinates, ExpeditionRules.ORIGIN at 0) rather than a picture; it starts dark every trip.

const CELL := 3.0      # meters per fog square
const REVEAL := 12.0   # meters around a player that count as seen

var _seen := {}        # Vector2i cell -> true


## Mark the ground around `world_pos` as seen. Returns how many squares were new.
func reveal(world_pos: Vector3) -> int:
	var p := Vector2(world_pos.x - ExpeditionRules.ORIGIN.x, world_pos.z - ExpeditionRules.ORIGIN.z)
	var r := int(ceil(REVEAL / CELL))
	var c := cell_of(p)
	var added := 0
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := c + Vector2i(dx, dz)
			if _seen.has(k) or center(k).distance_squared_to(p) > REVEAL * REVEAL:
				continue
			_seen[k] = true
			added += 1
	return added


## Has the square holding `world_pos` been seen?
func is_seen(world_pos: Vector3) -> bool:
	return _seen.has(cell_of(Vector2(world_pos.x - ExpeditionRules.ORIGIN.x, world_pos.z - ExpeditionRules.ORIGIN.z)))


func has_cell(k: Vector2i) -> bool:
	return _seen.has(k)


func size() -> int:
	return _seen.size()


## A new trip: all dark again.
func clear() -> void:
	_seen.clear()


## The square holding forest point `p` (meters from ExpeditionRules.ORIGIN, XZ).
static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))


## The middle of square `k`, in forest meters.
static func center(k: Vector2i) -> Vector2:
	return (Vector2(k) + Vector2(0.5, 0.5)) * CELL
