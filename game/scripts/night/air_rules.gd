class_name AirRules
extends RefCounted
## The Air Base tower's jets fly a figure-eight (a lemniscate of Bernoulli) over the base: two loops, each
## `a` meters out on either side, crossing above the tower. Pure math for the flight path.

const ALTITUDE := 5.5
const STRAFE := 3.4   # the jet hits creatures within this many meters of the point under it (wide: it soaks the lane)


## The point on the figure-eight at parameter `t` (radians), `a` = half-width, around the origin (y = 0).
static func lemniscate(t: float, a: float) -> Vector3:
	var s := sin(t)
	var d := 1.0 + s * s
	return Vector3(a * cos(t) / d, 0.0, a * s * cos(t) / d)


## How fast `t` runs for a jet at `speed` m/s on a figure-eight of half-width `a` (its length is ~5.24 a).
static func rate(speed: float, a: float) -> float:
	return TAU * speed / (5.244 * maxf(a, 0.5))
