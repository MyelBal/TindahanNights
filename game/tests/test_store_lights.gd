extends TestCase


func test_a_budget_that_covers_every_spot_keeps_them_all() -> void:
	assert_eq(LightBudget.pick_spread(3, 4), [0, 1, 2])
	assert_eq(LightBudget.pick_spread(3, 3), [0, 1, 2])


func test_a_smaller_budget_keeps_evenly_spread_spots() -> void:
	assert_eq(LightBudget.pick_spread(8, 2), [2, 6])
	assert_eq(LightBudget.pick_spread(8, 4), [1, 3, 5, 7])
	assert_eq(LightBudget.pick_spread(3, 1), [1])


func test_picks_are_unique_in_range_and_as_many_as_the_budget() -> void:
	for n in range(1, 20):
		for b in range(1, 12):
			var got := LightBudget.pick_spread(n, b)
			assert_eq(got.size(), mini(n, b))
			var seen := {}
			for i in got:
				assert_true(i >= 0 and i < n)
				seen[i] = true
			assert_eq(seen.size(), got.size())


func test_no_spots_or_no_budget_keeps_nothing() -> void:
	assert_eq(LightBudget.pick_spread(0, 4).size(), 0)
	assert_eq(LightBudget.pick_spread(5, 0).size(), 0)


func test_light_budget_per_level() -> void:
	assert_eq(LightBudget.budget(GraphicsQuality.SMOOTH), 4)
	assert_eq(LightBudget.budget(GraphicsQuality.MEDIUM), 8)
	assert_true(LightBudget.budget(GraphicsQuality.HIGH) >= 100)
	assert_true(LightBudget.budget(GraphicsQuality.ULTRA) >= 100)
