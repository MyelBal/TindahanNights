class_name TerrainRules
extends RefCounted
## The barangay outskirts: a ring of rolling hills around the flat town, with a lake to the south-west.
## Heights are in 0.5 m steps (one voxel), so players walk up with the auto-jump. The town stays flat;
## the ground eases up from the town edge, and the outer edge is far enough to stay hidden in the haze.

const TOWN_HALF := 22.0
const OUTER := 62.0
const STEP := 0.5
const BLEND := 7.0
const MAX_HILL := 3.5
const LAKE_C := Vector2(-38.0, 34.0)
const LAKE_R := 12.0
const LAKE_BED := -1.5
const WATER_Y := -0.35

static var _noise: FastNoiseLite


static func _n() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1225
		_noise.frequency = 0.035
		_noise.fractal_octaves = 3
	return _noise


## Distance outside the town square (0 inside it).
static func outside(x: float, z: float) -> float:
	return maxf(0.0, maxf(absf(x), absf(z)) - TOWN_HALF)


static func in_lake(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(LAKE_C) < LAKE_R


## Ground height (meters, multiple of STEP) at world x, z.
static func height(x: float, z: float) -> float:
	var o := outside(x, z)
	if o <= 0.0:
		return 0.0
	# Creature trails stay level so they can walk in from the hills.
	var trail := LaneMap.dist_to_trails(Vector3(x, 0, z))
	if trail < 2.0:
		return 0.0
	var lake := Vector2(x, z).distance_to(LAKE_C)
	if lake < LAKE_R:
		var depth := clampf((LAKE_R - lake) / 4.0, 0.0, 1.0)
		return snappedf(lerpf(-STEP, LAKE_BED, depth), STEP)
	var ramp := clampf(o / BLEND, 0.0, 1.0)
	var shore := clampf((lake - LAKE_R) / 6.0, 0.0, 1.0)   # flatten near the lake
	var n := (_n().get_noise_2d(x, z) * 0.5 + 0.5)
	var trail_ease := clampf((trail - 2.0) / 5.0, 0.0, 1.0)
	var h := n * MAX_HILL * ramp * ramp * shore * trail_ease
	return snappedf(h, STEP)


static func on_trail(x: float, z: float) -> bool:
	return outside(x, z) > 0.0 and LaneMap.dist_to_trails(Vector3(x, 0, z)) < 1.2


static func in_ring(x: float, z: float) -> bool:
	return outside(x, z) > 0.0 and maxf(absf(x), absf(z)) <= OUTER
