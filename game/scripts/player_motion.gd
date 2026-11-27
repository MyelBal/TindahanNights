class_name PlayerMotion
extends RefCounted
## Pure movement/aim math. No scene access, so it is unit-tested headless.


const JUMP_SPEED := 6.8        # about 1.15 m high with gravity 20
const SPRINT_MULT := 1.85       # user test 2026-11-27 round 6: "sprint a bit faster" (+20% on 1.55)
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


## A body's velocity after one physics step on one PlayerInput (netcode step 2): walk (or sprint) along its
## world-space move, jump on its jump button or an automatic `hop` over a small step, fall otherwise. The one
## rule for the owner, the host and replays, so they all agree.
static func step(vel: Vector3, inp: Array, base_speed: float, on_floor: bool, hop: bool, gravity: float, delta: float) -> Vector3:
	var b := PlayerInput.buttons_of(inp)
	var h := compute_velocity(PlayerInput.move_of(inp), base_speed * (SPRINT_MULT if (b & PlayerInput.SPRINT) != 0 else 1.0))
	var vy := vertical(vel.y, on_floor, (b & PlayerInput.JUMP) != 0 or hop, gravity, delta)
	return Vector3(h.x, vy, h.z)


## Flat (y = 0) unit direction from `from` to `target`; `fallback` when they overlap on the ground plane.
static func aim_direction(from: Vector3, target: Vector3, fallback: Vector3) -> Vector3:
	var d := Vector3(target.x - from.x, 0.0, target.z - from.z)
	if d.length() < 0.01:
		return fallback
	return d.normalized()
