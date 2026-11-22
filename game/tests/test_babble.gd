extends TestCase


func test_longer_lines_babble_longer() -> void:
	assert_true(Babble.duration("Thank you!") < Babble.duration("Good morning! I'd like to buy some pandesal."))
	assert_true(Babble.duration("Hi") >= Babble.MIN_SEC)
	assert_true(Babble.duration("x".repeat(400)) <= Babble.MAX_SEC)


func test_plan_fills_the_line_and_ends_in_time() -> void:
	for line in ["Hmph.", "Is the pandesal still warm?", "List it first, I'll pay Friday."]:
		var p := Babble.plan(line, 42)
		assert_true(p.size() >= 1, "has syllables")
		var last: Dictionary = p[p.size() - 1]
		assert_true(float(last.t) + float(last.len) <= Babble.duration(line) + 0.001, "ends with the subtitle typing")
		assert_eq(Babble.plan(line, 42), p, "same voice, same babble on every peer")


func test_aswang_speaks_lower_and_slower() -> void:
	assert_true(Babble.base_hz(7, true) < Babble.base_hz(7, false))
	assert_true(Babble.duration("Hehe. Hehehe.", true) > Babble.duration("Hehe. Hehehe.", false))
