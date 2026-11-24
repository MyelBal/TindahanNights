extends TestCase


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	return r


func test_the_forest_has_picnics_and_carved_trees() -> void:
	var kinds := {}
	for cx in range(-8, 9):
		for cz in range(-8, 9):
			var f := ExpeditionRules.feature(1234, cx, cz)
			kinds[f.kind] = int(kinds.get(f.kind, 0)) + 1
	assert_true(int(kinds.get("picnic", 0)) >= 3, "picnic blankets to find (%s)" % kinds)
	assert_true(int(kinds.get("carving", 0)) >= 3, "carved trees to find (%s)" % kinds)
	assert_true(int(kinds.get("chest", 0)) > int(kinds.get("picnic", 0)), "chests stay the common find")


func test_a_carved_tree_always_says_the_same_thing() -> void:
	var a := ForestMoments.carving(99, 3, -2)
	assert_eq(ForestMoments.carving(99, 3, -2), a)
	assert_true(a in ForestMoments.CARVINGS)
	var seen := {}
	for cx in 30:
		seen[ForestMoments.carving(99, cx, 1)] = true
	assert_true(seen.size() >= 4, "different trees, different words")


func test_a_picnic_together_is_a_moment_once_per_blanket() -> void:
	var s := {"money": 0, "day": 1}
	ExpeditionRules.start(s)
	var r := ForestMoments.picnic(s, "2_3", true, _rng())
	assert_eq(r.result, "ok")
	assert_true(r.together and r.line in ForestMoments.PICNIC_TOGETHER)
	assert_eq(int(r.heal), ForestMoments.PICNIC_HEAL)
	assert_eq(ForestMoments.picnic(s, "2_3", true, _rng()).result, "done", "once per blanket per trip")
	var solo := ForestMoments.picnic(s, "4_1", false, _rng())
	assert_true(solo.line in ForestMoments.PICNIC_ALONE, "alone: you save them a cushion")
	ExpeditionRules.start(s)
	assert_eq(ForestMoments.picnic(s, "2_3", true, _rng()).result, "ok", "a new trip, a new picnic")


func test_one_wish_a_trip_brings_a_little_luck() -> void:
	var s := {"money": 10, "day": 1}
	ExpeditionRules.start(s)
	var r := ForestMoments.wish(s, _rng())
	assert_eq(r.result, "ok")
	assert_eq(int(s.money), 10 + ForestMoments.WISH_COINS)
	assert_eq(ForestMoments.wish(s, _rng()).result, "done")
	assert_eq(int(s.money), 10 + ForestMoments.WISH_COINS)


func test_the_lines_never_name_a_real_memory() -> void:
	for pool in [ForestMoments.PICNIC_TOGETHER, ForestMoments.PICNIC_ALONE, ForestMoments.CARVINGS, ForestMoments.WISHES, ForestMoments.WISHES_TOGETHER]:
		for line in pool:
			for word in ["remember when", "our first", "anniversary", "that night we"]:
				assert_true(not String(line).to_lower().contains(word), "made-up, forward-looking lines only: " + line)


func test_eleven_eleven_comes_once_a_day() -> void:
	var t := ForestMoments.ELEVEN_ELEVEN
	assert_true(absf(6.0 * 60.0 + t * 720.0 - (11.0 * 60.0 + 11.0)) < 0.01, "11:11 AM on the store clock")
	assert_true(ForestMoments.eleven_eleven(t - 0.001, t + 0.001))
	assert_true(not ForestMoments.eleven_eleven(t + 0.001, t + 0.002), "only as it passes")
	assert_true(not ForestMoments.eleven_eleven(0.0, t - 0.01))


func test_a_wish_alone_never_says_you_both() -> void:
	for line in ForestMoments.WISHES:
		assert_true(not String(line).to_lower().contains("both"), line)
	var s := {"money": 0, "day": 1}
	ExpeditionRules.start(s)
	assert_true(ForestMoments.wish(s, _rng(), true).line in ForestMoments.WISHES_TOGETHER)
