extends TestCase


func test_town_is_flat_and_outskirts_roll() -> void:
	for p in [Vector2(0, 0), Vector2(21, -21), Vector2(-15, 10)]:
		assert_eq(TerrainRules.height(p.x, p.y), 0.0)
	var hi := 0.0
	for x in range(-60, 61, 3):
		for z in [-58.0, 50.0]:
			hi = maxf(hi, TerrainRules.height(x, z))
	assert_true(hi >= 1.0, "there are real hills out there")
	assert_true(hi <= TerrainRules.MAX_HILL, "but not mountains")


func test_heights_step_by_half_meters_and_ease_from_town() -> void:
	for x in range(23, 60, 2):
		var h := TerrainRules.height(x, 5.0)
		assert_almost(fmod(absf(h), TerrainRules.STEP), 0.0, 0.001)
	assert_true(TerrainRules.height(23.0, 0.0) <= 0.5, "no cliff at the town edge")


func test_lake_is_below_water() -> void:
	var c := TerrainRules.LAKE_C
	assert_true(TerrainRules.in_lake(c.x, c.y))
	assert_true(TerrainRules.height(c.x, c.y) < TerrainRules.WATER_Y)
	assert_true(not TerrainRules.in_lake(0, 0))



func test_trails_from_the_hills_are_level() -> void:
	for lane in LaneMap.LANES:
		var a := LaneMap.approach_point(lane)
		assert_true(TerrainRules.outside(a.x, a.z) > 10.0, lane + " starts out in the hills")
		var mid := a.lerp(LaneMap.path(lane)[0], 0.5)
		assert_eq(TerrainRules.height(mid.x, mid.z), 0.0)
		assert_true(TerrainRules.on_trail(mid.x, mid.z))


func test_mainland_has_every_biome() -> void:
	var seen := {}
	for x in range(-95, 96, 3):
		for z in range(-95, 96, 3):
			seen[TerrainRules.biome(x, z)] = true
	for b in TerrainRules.BIOMES:
		assert_true(seen.has(b), "biome %s exists" % b)
	assert_true(TerrainRules.in_ring(90, 0), "the mainland reaches past 90 m")


func test_river_runs_below_its_banks() -> void:
	for z in [-80.0, -30.0, 0.0, 40.0, 85.0]:
		var rx := TerrainRules.river_x(z)
		assert_eq(TerrainRules.biome(rx, z), "river")
		assert_eq(TerrainRules.height(rx, z), TerrainRules.RIVER_BED)
		assert_eq(TerrainRules.height(rx + TerrainRules.RIVER_HALF + 1.0, z), 0.0, "level bank")


func test_rice_paddies_are_flooded_between_dikes() -> void:
	var r := TerrainRules.RICE
	var dike := r.position + Vector2(0.3, 3.0)
	var paddy := r.position + Vector2(3.0, 3.0)
	assert_true(TerrainRules.is_dike(dike.x, dike.y))
	assert_eq(TerrainRules.height(dike.x, dike.y), 0.0)
	assert_eq(TerrainRules.height(paddy.x, paddy.y), -TerrainRules.STEP)


func test_biomes_keep_out_of_town_and_lanes() -> void:
	for lane in LaneMap.LANES:
		var a := LaneMap.approach_point(lane)
		assert_eq(TerrainRules.height(a.x, a.z), 0.0, lane + " starts on a level trail")
		assert_true(not TerrainRules.in_river(a.x, a.z) and not TerrainRules.in_lake(a.x, a.z), lane + " starts on dry land")
	assert_eq(TerrainRules.biome(0, 0), "town")


func test_no_cliffs_into_the_river_or_paddies() -> void:
	for z in range(-90, 91, 5):
		var x0 := TerrainRules.river_x(z) - TerrainRules.RIVER_HALF - TerrainRules.BANK
		for d in range(0, 6):
			var a := TerrainRules.height(x0 - d, z)
			var b := TerrainRules.height(x0 - d - 1, z)
			assert_true(absf(a - b) <= 1.0, "gentle slope to the river at z %d" % z)
