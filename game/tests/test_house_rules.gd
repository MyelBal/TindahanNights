extends TestCase


func _s() -> Dictionary:
	var s := StoreRules.new_game()
	StoreRules.night_start(s, 3)
	return s


func test_raids_start_on_night_two_and_grow() -> void:
	assert_eq(HouseRules.raid_chance(1), 0.0)
	assert_true(HouseRules.raid_chance(2) > 0.0)
	assert_true(HouseRules.raid_chance(6) > HouseRules.raid_chance(2))
	assert_true(HouseRules.raid_chance(40) <= 0.3, "never more than 30% of a night")


func test_house_falls_costs_rep_and_is_repaired_at_dawn() -> void:
	var s := _s()
	var rep := int(s.rep)
	assert_eq(HouseRules.hit(s, 0, 100), "hit")
	assert_eq(HouseRules.hit(s, 0, 100), "fell")
	assert_eq(HouseRules.hit(s, 0, 10), "none", "a fallen house takes no more hits")
	assert_eq(int(s.rep), rep - HouseRules.FALL_REP)
	assert_eq(int(s.night.houses_lost), 1)
	var m := int(s.money)
	var paid := int(HouseRules.night_end(s).paid)
	assert_eq(paid, HouseRules.HP * HouseRules.REPAIR_PER_HP)
	assert_eq(int(s.money), m - paid)
	assert_eq(HouseRules.hp(s, 0), HouseRules.HP, "rebuilt by morning")


func test_repairs_never_put_the_store_in_debt() -> void:
	var s := _s()
	s.money = 20
	HouseRules.hit(s, 1, 120)
	HouseRules.night_end(s)
	assert_eq(int(s.money), 0)


func test_store_dawn_repairs_houses_too() -> void:
	var s := _s()
	HouseRules.hit(s, 2, 40)
	StoreRules.night_end(s)
	assert_eq(HouseRules.hp(s, 2), HouseRules.HP)
	assert_eq(int(s.night.house_repair), 40)


func test_each_side_lane_has_a_house_to_raid_and_points_are_outside_walls() -> void:
	var s := _s()
	for lane in ["east", "west", "north_w", "north_e"]:
		var t := HouseRules.target_for_lane(s, lane)
		assert_true(not t.is_empty(), lane + " passes a house")
		var r: Rect2 = HouseRules.HOUSES[t.id].rect
		assert_true(not r.has_point(Vector2(t.point.x, t.point.z)), "attack point is outside the walls")
	# Fallen houses are not targets.
	var t0 := HouseRules.target_for_lane(s, "west")
	HouseRules.hit(s, t0.id, 999)
	var t1 := HouseRules.target_for_lane(s, "west")
	assert_true(t1.is_empty() or t1.id != t0.id)
