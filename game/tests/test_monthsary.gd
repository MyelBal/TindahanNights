extends TestCase

const NINTH := {"year": 2026, "month": 12, "day": 9}


func _town(night: int, town := "barangay") -> Dictionary:
	return {"town": town, "day": night, "town_day0": 1, "phase": "day"}


func test_only_the_ninth_counts() -> void:
	assert_true(not MonthsaryRules.is_ninth({"year": 2026, "month": 12, "day": 8}))
	assert_true(MonthsaryRules.is_ninth(NINTH))
	assert_true(not MonthsaryRules.is_ninth({"year": 2026, "month": 12, "day": 10}))
	assert_true(not MonthsaryRules.is_ninth({}), "no date, no celebration")


func test_alone_then_together_in_one_month() -> void:
	var s := _town(3)
	assert_eq(MonthsaryRules.due(s, NINTH, false), ["2026-12"])
	assert_true(MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_eq(MonthsaryRules.due(s, NINTH, false), [], "alone twice: nothing")
	assert_eq(MonthsaryRules.due(s, NINTH, true), ["2026-12", "2026-12+"], "together still plays once")
	assert_true(MonthsaryRules.celebrate(s, ["2026-12", "2026-12+"]))
	assert_eq(MonthsaryRules.due(s, NINTH, true), [])


func test_together_first_then_alone_is_nothing() -> void:
	var s := _town(3)
	MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, true))
	assert_eq(MonthsaryRules.due(s, NINTH, false), [])
	assert_eq(MonthsaryRules.due(s, NINTH, true), [])


func test_twice_in_a_row_and_the_next_month() -> void:
	var s := _town(3)
	assert_true(MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, false)))
	assert_true(not MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, false)), "nothing new the second time")
	assert_eq(MonthsaryRules.due(s, {"year": 2027, "month": 1, "day": 9}, false), ["2027-01"])
	assert_eq(MonthsaryRules.due(s, {"year": 2027, "month": 1, "day": 9}, true), ["2027-01", "2027-01+"])


func test_the_games_own_ninth_is_the_barangays() -> void:
	var s := _town(9)
	assert_eq(MonthsaryRules.due(s, {}, false), ["game"])
	assert_eq(MonthsaryRules.due(s, {}, true), ["game", "game+"])
	assert_eq(MonthsaryRules.due(_town(9, "harbor"), {}, true), [], "night 9 in the harbor is not it")
	assert_eq(MonthsaryRules.due(_town(8), {}, true), [])
	var menu := _town(9)
	menu.phase = "menu"
	assert_eq(MonthsaryRules.due(menu, {}, false), [], "not on the title")


func test_an_old_save_with_none_of_the_keys() -> void:
	var s := {"day": 9}
	assert_eq(MonthsaryRules.due(s, NINTH, false), ["2026-12"])
	s.monthsary_seen = "broken"
	assert_eq(MonthsaryRules.due(s, NINTH, false), ["2026-12"], "a wrong type counts as none")
	assert_true(MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_eq(s.monthsary_seen, ["2026-12"])


func test_celebrate_hangs_one_lantern_only() -> void:
	var s := {}
	assert_true(MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_true(not MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_true(MonthsaryRules.celebrate(s, ["2026-12", "2026-12+"]))
	assert_eq(s.story_keepsakes, ["lantern"])
	assert_true(not MonthsaryRules.celebrate({}, []), "no keys, no lantern")


func test_together_means_two_peers() -> void:
	assert_true(not MonthsaryRules.is_together({}))
	assert_true(not MonthsaryRules.is_together({"peers": [1]}))
	assert_true(MonthsaryRules.is_together({"peers": [1, 2]}))


func test_nine_heart_points_make_a_heart() -> void:
	var seen := []
	for i in 9:
		var p := MonthsaryRules.heart_point(i)
		assert_true(p.length() <= 1.1, "point %d is inside the unit heart" % i)
		for q in seen:
			assert_true(p.distance_to(q) > 0.25, "points are apart (readable lanterns)")
		seen.append(p)
	var tip := MonthsaryRules.heart_point(0)
	assert_true(tip.y < -0.8 and absf(tip.x) < 0.05, "the first lantern is the bottom tip")
	assert_almost(MonthsaryRules.heart_point(1).x, -MonthsaryRules.heart_point(2).x, 0.01, "pairs mirror")
	assert_almost(MonthsaryRules.heart_point(1).y, MonthsaryRules.heart_point(2).y, 0.01)
