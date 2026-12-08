extends TestCase
## The Bakunawa night's pure rules: when it comes, what it pays, where it flies, the pots, the request.


func test_it_never_comes_on_a_finale_boss_night_or_night_one() -> void:
	assert_true(not BakunawaRules.due({}, "finale", 5, "2026-12-01"))
	assert_true(not BakunawaRules.due({}, "boss", 5, "2026-12-01"))
	assert_true(not BakunawaRules.due({}, "normal", 1, "2026-12-01"))
	assert_true(not BakunawaRules.due({}, "bogus", 5, "2026-12-01"), "an unknown kind fails closed")


func test_the_first_eligible_night_of_a_save_always_has_it() -> void:
	assert_true(BakunawaRules.due({}, "normal", 2, "2026-12-01"))
	assert_true(BakunawaRules.due({"bakunawa_seen": 0}, "advent", 3, "2026-12-01"))


func test_the_ninth_of_any_real_month_has_it_once() -> void:
	var seen := {"bakunawa_seen": 1, "day": 3}
	assert_true(BakunawaRules.due(seen, "normal", 3, "2027-01-09"))
	assert_true(BakunawaRules.due(seen, "normal", 3, "2026-12-09"))
	var done := {"bakunawa_seen": 2, "day": 3, "bakunawa_date": "2026-12-09"}
	# the same ninth again falls back to the day's fixed chance, which does not depend on the date
	assert_eq(BakunawaRules.due(done, "normal", 3, "2026-12-09"), BakunawaRules.due({"bakunawa_seen": 2, "day": 3}, "normal", 3, "2026-12-10"))


func test_otherwise_a_fixed_chance_that_a_retry_does_not_reroll() -> void:
	var s := {"bakunawa_seen": 1, "day": 7}
	assert_eq(BakunawaRules.due(s, "normal", 4, "2026-12-01"), BakunawaRules.due(s, "normal", 4, "2026-12-02"))
	var hits := 0
	for d in 200:
		if BakunawaRules.due({"bakunawa_seen": 1, "day": d}, "normal", 4, "2026-12-01"):
			hits += 1
	assert_true(hits > 10 and hits < 45, "about 12 in 100 nights, got %d of 200" % hits)


func test_an_unknown_stage_reads_as_none() -> void:
	assert_eq(BakunawaRules.stage({"night": {"bakunawa": {"st": "exploding"}}}), "")
	assert_eq(BakunawaRules.stage({}), "")
	assert_eq(BakunawaRules.stage({"night": {"bakunawa": {"st": "fly"}}}), "fly")
	assert_eq(BakunawaRules.stage({"night": {"bakunawa": {"st": "won"}}}), "won")
	assert_true(not BakunawaRules.live({"phase": "day", "night": {"bakunawa": {"st": "fly"}}}))
	assert_true(BakunawaRules.live({"phase": "night", "night": {"bakunawa": {"st": "stun"}}}))
	assert_true(not BakunawaRules.live({"phase": "night", "night": {"bakunawa": {"st": "won"}}}))


func test_the_reward_grows_with_the_night_and_is_capped() -> void:
	assert_eq(BakunawaRules.reward(2), 620)
	assert_eq(BakunawaRules.reward(5), 800)
	assert_eq(BakunawaRules.reward(500), 1500)
	assert_eq(BakunawaRules.reward(0), 560, "a night below 1 counts as 1")


func test_alone_it_has_less_health() -> void:
	assert_almost(BakunawaRules.hp_mult(2.0, 1), 1.3)
	assert_almost(BakunawaRules.hp_mult(2.0, 2), 2.0)


func test_it_circles_low_enough_to_shoot_and_high_enough_to_dodge() -> void:
	for i in 200:
		var p := BakunawaRules.circle(i * 0.5)
		assert_true(p.y >= 2.5 and p.y <= 4.0, "height %.2f at %.1f s" % [p.y, i * 0.5])
		assert_true(Vector2(p.x - BakunawaRules.CENTER.x, p.z - BakunawaRules.CENTER.z).length() <= BakunawaRules.RADIUS + 0.01)


func test_the_pots_work_only_while_it_is_out_and_not_stunned() -> void:
	var pot: Vector3 = BakunawaRules.POTS[0]
	var live := {"phase": "night", "night": {"bakunawa": {"st": "fly"}}}
	assert_true(BakunawaRules.pot_near(live, pot))
	assert_true(BakunawaRules.pot_near(live, pot + Vector3(2.5, 0, 0)), "2.5 m is within reach")
	assert_true(not BakunawaRules.pot_near(live, pot + Vector3(2.7, 0, 0)), "2.7 m is not")
	assert_true(not BakunawaRules.pot_near({"phase": "day", "night": {"bakunawa": {"st": "fly"}}}, pot), "not by day")
	assert_true(not BakunawaRules.pot_near({"phase": "night", "night": {"bakunawa": {"st": "stun"}}}, pot), "not while stunned")
	assert_true(not BakunawaRules.pot_near({"phase": "night", "night": {}}, pot), "not before it comes")


func test_the_pots_are_apart_and_by_the_store_front() -> void:
	var a: Vector3 = BakunawaRules.POTS[0]
	var b: Vector3 = BakunawaRules.POTS[1]
	assert_true(absf(a.x - b.x) > 2.0 * BakunawaRules.POT_REACH * 0.5, "two pots, not one")
	assert_true(a.z < 3.0 and b.z < 3.0, "by the store front, not out in the street")


func test_the_request_is_taken_only_at_night_with_no_arguments() -> void:
	assert_eq(RequestRules.refusal("bakunawa_bang", [], "night"), "")
	assert_eq(RequestRules.refusal("bakunawa_bang", [], "day"), "phase")
	assert_eq(RequestRules.refusal("bakunawa_bang", [1], "night"), "args", "an extra argument is refused")
	assert_eq(RequestRules.refusal("bakunawa_bang", [], "menu"), "phase")


func test_it_rises_early_but_never_with_the_first_wave() -> void:
	assert_eq(BakunawaRules.wave(10), 4)
	for k in range(1, 11):
		assert_true(BakunawaRules.wave(k) >= 2, "wave %d of %d" % [BakunawaRules.wave(k), k])
