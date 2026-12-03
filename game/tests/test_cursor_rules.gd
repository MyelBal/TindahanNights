extends TestCase
## CursorRules: one answer for the mouse and the crosshair, whatever changed last.


func test_a_first_person_fight_captures_the_mouse_and_shows_the_centred_crosshair() -> void:
	# User test 2026-11-27 round 6: the first-person crosshair was missing at night, in the forest and at dawn.
	var d := CursorRules.decide(false, false, false, false, true)
	assert_eq(d.mouse, Input.MOUSE_MODE_CAPTURED)
	assert_eq(d.reticle, true)


func test_the_store_first_person_keeps_its_own_dot() -> void:
	var d := CursorRules.decide(false, false, false, true, false)
	assert_eq(d.mouse, Input.MOUSE_MODE_CAPTURED)
	assert_eq(d.reticle, false)


func test_third_person_aims_with_the_crosshair() -> void:
	var d := CursorRules.decide(false, false, false, false, false)
	assert_eq(d.mouse, Input.MOUSE_MODE_HIDDEN)
	assert_eq(d.reticle, true)


func test_anything_to_click_gives_the_pointer() -> void:
	for args in [[true, false, false, false, true], [false, true, false, false, true], [false, false, true, false, false],
			[true, false, false, true, false], [false, true, false, true, false]]:
		var d := CursorRules.decide(args[0], args[1], args[2], args[3], args[4])
		assert_eq(d.mouse, Input.MOUSE_MODE_VISIBLE, str(args))
		assert_eq(d.reticle, false, str(args))


func test_the_store_by_point_and_click_keeps_the_mouse_free() -> void:
	var d := CursorRules.decide(false, false, false, true, false, true)
	assert_eq(d.mouse, Input.MOUSE_MODE_VISIBLE)
	assert_eq(d.reticle, false)
	var fight := CursorRules.decide(false, false, false, false, true, true)
	assert_eq(fight.mouse, Input.MOUSE_MODE_CAPTURED, "a fight in first person still aims with the mouse")
