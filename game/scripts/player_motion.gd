class_name PlayerMotion
extends RefCounted
## Pure movement/aim math. No scene access, so it is unit-tested headless.


## Input x maps to world x, input y to world z. Length clamped to 1 so diagonals are not faster.
static func compute_velocity(input: Vector2, speed: float) -> Vector3:
	var v := input.limit_length(1.0)
	return Vector3(v.x, 0.0, v.y) * speed


## Flat (y = 0) unit direction from `from` to `target`; `fallback` when they overlap on the ground plane.
static func aim_direction(from: Vector3, target: Vector3, fallback: Vector3) -> Vector3:
	var d := Vector3(target.x - from.x, 0.0, target.z - from.z)
	if d.length() < 0.01:
		return fallback
	return d.normalized()
