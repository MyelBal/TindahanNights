class_name TerrainRules
extends RefCounted
## The barangay mainland: the flat town in the middle, rolling hills around it and biomes further out:
## a lake (south-west), a river (east), rice paddies (south), a bamboo grove (north-west) and coconut
## palms (north-east). Heights are in 0.5 m steps (one voxel), so players walk up with the auto-jump.
## The ground eases up from the town edge, and the outer edge is far enough to stay hidden in the haze.

const TOWN_HALF := 26.0
const OUTER := 96.0
const STEP := 0.5
const BLEND := 7.0
const MAX_HILL := 3.5
const LAKE_C := Vector2(-38.0, 34.0)
const LAKE_R := 12.0
const LAKE_BED := -1.5
const WATER_Y := -0.35
## River: winds north-south east of town (centre x = RIVER_X + RIVER_SWAY * sin(z * RIVER_FREQ)).
const RIVER_X := 60.0
const RIVER_SWAY := 7.0
const RIVER_FREQ := 0.045
const RIVER_HALF := 2.6
const RIVER_BED := -1.0
const BANK := 2.5
## Rice paddies south of town: 6 m paddies, flooded one step down, ringed by level dikes (pilapil).
const RICE := Rect2(-24.0, 34.0, 68.0, 62.0)
const PADDY := 6.0
const DIKE := 0.75
## Bamboo grove (north-west) and coconut palms (north-east).
const BAMBOO := Rect2(-96.0, -96.0, 70.0, 76.0)
const PALMS := Rect2(28.0, -96.0, 40.0, 68.0)
const BIOMES := ["town", "hills", "lake", "river", "bank", "rice", "bamboo", "palms"]

static var _noise: FastNoiseLite
## One grass palette for the whole mainland (town and outskirts), with the town's own noise in world
## meters, so the ground color runs on across the town's edge without a seam.
const GRASS := [Color("4f7d34"), Color("5b8a3a"), Color("679644"), Color("74a24b"), Color("86ad55")]
const TINT_FADE := 8.0   # biome moods fade in over this many meters past their borders
static var _gn: FastNoiseLite
static var _gn2: FastNoiseLite


## How strongly the bamboo (x) and palm (y) moods tint the grass at (x, z): 1 inside, fading to 0 over
## TINT_FADE meters outside.
static func biome_tint(x: float, z: float) -> Vector2:
	return Vector2(1.0 - clampf(_rect_dist(BAMBOO, x, z) / TINT_FADE, 0.0, 1.0),
		1.0 - clampf(_rect_dist(PALMS, x, z) / TINT_FADE, 0.0, 1.0))


## The grass color at (x, z) meters: the town's patches (noise per 0.25 m), deepened toward the bamboo
## groves and sunnier toward palm country, blended smoothly across those borders.
static func grass_color(x: float, z: float) -> Color:
	if _gn == null:
		_gn = FastNoiseLite.new()
		_gn.seed = 1225
		_gn.frequency = 0.03
		_gn2 = FastNoiseLite.new()
		_gn2.seed = 1226
		_gn2.frequency = 0.12
	var vx := x / 0.25
	var vz := z / 0.25
	var n := (_gn.get_noise_2d(vx, vz) + 1.0) * 0.5
	var n2 := _gn2.get_noise_2d(vx, vz) * 0.12
	var c: Color = GRASS[clampi(int((n + n2) * GRASS.size()), 0, GRASS.size() - 1)]
	var tint := biome_tint(x, z)
	var bam := tint.x
	var pal := tint.y
	if bam > 0.0:
		c = c.lerp(Color(c.r * 0.8, c.g * 0.92, c.b * 0.88), bam)
	if pal > 0.0:
		c = c.lerp(Color(c.r * 1.14, c.g * 1.06, c.b * 0.84), pal)
	return c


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


static func river_x(z: float) -> float:
	return RIVER_X + RIVER_SWAY * sin(z * RIVER_FREQ)


static func in_river(x: float, z: float) -> bool:
	return outside(x, z) > 0.0 and absf(x - river_x(z)) < RIVER_HALF


## Dike (raised path between paddies) or flooded paddy, inside the rice field.
static func is_dike(x: float, z: float) -> bool:
	var px := fposmod(x - RICE.position.x, PADDY)
	var pz := fposmod(z - RICE.position.y, PADDY)
	return px < DIKE or pz < DIKE


## Is (x, z) a paddy of the rice field? The field is RICE, but its outer paddies are planted or left as meadow
## paddy by paddy, so it ends in a ragged, stepped edge instead of one long straight line against the town's
## ground (user: "not look like instant cut off ... not limited to straight line"). Left paddies stay flat.
static func in_rice(x: float, z: float) -> bool:
	if not RICE.has_point(Vector2(x, z)):
		return false
	var cx := floori((x - RICE.position.x) / PADDY)
	var cz := floori((z - RICE.position.y) / PADDY)
	var nx := ceili(RICE.size.x / PADDY)
	var nz := ceili(RICE.size.y / PADDY)
	var ring := mini(mini(cx, nx - 1 - cx), mini(cz, nz - 1 - cz))   # 0: the outer paddies
	if ring >= RICE_RAGGED.size():
		return true
	var roll := float(hash(Vector2i(cx, cz)) % 1000) / 1000.0
	return roll < float(RICE_RAGGED[ring])


## The chance a paddy is planted, by how far in from the field's edge it is (0 = the outer row).
const RICE_RAGGED := [0.45, 0.8]


## Biome at world x, z (one of BIOMES).
static func biome(x: float, z: float) -> String:
	if outside(x, z) <= 0.0:
		return "town"
	if in_lake(x, z):
		return "lake"
	var rd := absf(x - river_x(z))
	if rd < RIVER_HALF:
		return "river"
	if rd < RIVER_HALF + BANK:
		return "bank"
	if in_rice(x, z):
		return "rice"
	if BAMBOO.has_point(Vector2(x, z)):
		return "bamboo"
	if PALMS.has_point(Vector2(x, z)) and x < river_x(z) - RIVER_HALF - BANK - 2.0:
		return "palms"
	return "hills"


## Distance from (x, z) to a rectangle (0 inside).
static func _rect_dist(r: Rect2, x: float, z: float) -> float:
	var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
	var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
	return Vector2(dx, dz).length()


## Ground height (meters, multiple of STEP) at world x, z.
static func height(x: float, z: float) -> float:
	var o := outside(x, z)
	if o <= 0.0:
		return 0.0
	# Creature trails stay level so they can walk in from the hills.
	var trail := LaneMap.dist_to_trails(Vector3(x, 0, z))
	if trail < 2.0:
		return 0.0
	match biome(x, z):
		"river":
			return RIVER_BED
		"bank":
			return 0.0
		"rice":
			return 0.0 if is_dike(x, z) else -STEP
	var lake := Vector2(x, z).distance_to(LAKE_C)
	if lake < LAKE_R:
		var depth := clampf((LAKE_R - lake) / 4.0, 0.0, 1.0)
		return snappedf(lerpf(-STEP, LAKE_BED, depth), STEP)
	var ramp := clampf(o / BLEND, 0.0, 1.0)
	var shore := clampf((lake - LAKE_R) / 6.0, 0.0, 1.0)   # flatten near the lake
	var n := (_n().get_noise_2d(x, z) * 0.5 + 0.5)
	var trail_ease := clampf((trail - 2.0) / 5.0, 0.0, 1.0)
	# Hills ease down to the river banks and the rice field so neither sits under a cliff.
	var river_ease := clampf((absf(x - river_x(z)) - RIVER_HALF - BANK) / 6.0, 0.0, 1.0)
	var rice_ease := clampf(_rect_dist(RICE, x, z) / 6.0, 0.0, 1.0)
	var h := n * MAX_HILL * ramp * ramp * shore * trail_ease * river_ease * rice_ease
	return snappedf(h, STEP)


static func on_trail(x: float, z: float) -> bool:
	return outside(x, z) > 0.0 and LaneMap.dist_to_trails(Vector3(x, 0, z)) < 1.2


static func in_ring(x: float, z: float) -> bool:
	return outside(x, z) > 0.0 and maxf(absf(x), absf(z)) <= OUTER
