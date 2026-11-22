extends TestCase


func test_moods_follow_the_moment() -> void:
	assert_eq(ReactionRules.mood(1, 0.2, 0.0, 0.5), "worried")
	assert_eq(ReactionRules.mood(6, 1.0, 0.0, 0.5), "lovey")
	assert_eq(ReactionRules.mood(4, 1.0, 0.0, 0.5), "clingy")
	assert_eq(ReactionRules.mood(1, 1.0, 0.0, 0.05), "teary")
	assert_eq(ReactionRules.mood(1, 1.0, 30.0, 0.5), "resting")
	assert_eq(ReactionRules.mood(2, 1.0, 0.0, 0.5), "excited")
	assert_eq(ReactionRules.mood(1, 1.0, 0.0, 0.5), "happy")


func test_lines_differ_for_him_and_her() -> void:
	for m in ReactionRules.LINES.her:
		assert_true(ReactionRules.LINES.him.has(m), m)
		assert_true(ReactionRules.line("her", m, 0.0) != "")
	assert_true(ReactionRules.line("her", "lovey", 0.99) != ReactionRules.line("him", "lovey", 0.99))


func test_reach() -> void:
	assert_true(ReactionRules.in_reach(Vector3.ZERO, Vector3(1.0, 0, 1.0)))
	assert_true(not ReactionRules.in_reach(Vector3.ZERO, Vector3(2.0, 0, 1.0)))
