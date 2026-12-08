extends TestCase
## HapticRules: what the phone's motor does.


func test_every_pattern_is_short_and_in_range() -> void:
	for name: String in HapticRules.PATTERNS:
		for pulse: Array in HapticRules.pattern(name):
			assert_eq(pulse.size(), 3, name)
			assert_true(int(pulse[0]) >= 0, name)
			assert_true(int(pulse[1]) >= 1 and int(pulse[1]) <= 420, name)
			assert_true(float(pulse[2]) > 0.0 and float(pulse[2]) <= 1.0, name)
	assert_eq(HapticRules.pattern("nonsense"), [])


func test_only_my_own_moments_buzz_my_phone() -> void:
	assert_eq(HapticRules.for_event("kill", {"by": 7}, 7), "kill")
	assert_eq(HapticRules.for_event("kill", {"by": 1}, 7), "")
	assert_eq(HapticRules.for_event("result", {"peer": 1, "action": "cash", "result": "ok"}, 7), "")


func test_each_event_picks_its_pattern() -> void:
	for pair: Array in [["cash", "ok", "sale"], ["ewallet", "ok", "sale"], ["cash", "over", ""], ["ewallet", "caught", ""],
			["cash", "short", "wrong"], ["handover", "wrong", "wrong"], ["handover", "ok", ""], ["pet", "bond_up", "love"],
			["cash", "refused", ""]]:
		var data := {"peer": 7, "action": pair[0], "result": pair[1]}
		assert_eq(HapticRules.for_event("result", data, 7), pair[2], str(pair))
	assert_eq(HapticRules.for_event("boss_arrive", {}, 7), "boss")
	assert_eq(HapticRules.for_event("final_boss", {}, 7), "boss")
	assert_eq(HapticRules.for_event("dawn", {}, 7), "dawn")
	assert_eq(HapticRules.for_event("arrive", {}, 7), "")
	assert_eq(HapticRules.for_event("result", {}, 7), "", "a result with no fields")
