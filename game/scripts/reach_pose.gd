class_name ReachPose
extends RefCounted
## The third-person "reach out to what you used" arm (Player.reach_anim), as pure math.

const RISE := 0.12   # seconds to get the arm out
const FALL := 0.18   # seconds to bring it back at the end


## How far into the pose at `t` seconds of a `length`-second reach: 0 -> 1 over RISE, held, 1 -> 0 over FALL.
static func weight(t: float, length: float) -> float:
	if t < 0.0 or t > length:
		return 0.0
	return clampf(t / RISE, 0.0, 1.0) * clampf((length - t) / FALL, 0.0, 1.0)


## The arm's rotation.x that points it along `to` (from the shoulder, the body already turned to face it).
## Arms hang down at 0; -PI/2 is straight ahead and level; -PI is straight up.
static func arm_pitch(to: Vector3) -> float:
	var flat := Vector2(to.x, to.z).length()
	return -(PI * 0.5 + atan2(to.y, maxf(flat, 0.001)))
