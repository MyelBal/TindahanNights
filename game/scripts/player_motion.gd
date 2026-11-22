class_name PlayerMotion
extends RefCounted
## Pure movement/aim math. No scene access, so it is unit-tested headless.


const JUMP_SPEED := 6.8        # about 1.15 m high with gravity 20
const SPRINT_MULT := 1.55
const STEP_MAX := 0.55          # auto-jump only over things lower than this


## Vertical velocity after one physics step: jump from the floor, otherwise fall with gravity.
static func vertical(vy: float, on_floor: bool, jump: bool, gravity: float, delta: float) -> float:
	if on_floor:
		return JUMP_SPEED if jump else 0.0
	return vy - gravity * delta


## Auto-jump: walking into something at foot height (blocked low) with free space above it (clear high).
static func should_auto_jump(on_floor: bool, moving: bool, blocked_low: bool, clear_high: bool) -> bool:
	return on_floor and moving and blocked_low and clear_high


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
