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
