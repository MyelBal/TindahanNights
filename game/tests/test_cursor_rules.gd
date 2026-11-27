extends TestCase
## CursorRules: one answer for the mouse and the crosshair, whatever changed last.


func test_a_first_person_fight_keeps_the_mouse_captured_and_no_free_crosshair() -> void:
	var d := CursorRules.decide(false, false, false, true)
	assert_eq(d.mouse, Input.MOUSE_MODE_CAPTURED)
	assert_eq(d.reticle, false)


func test_third_person_aims_with_the_crosshair() -> void:
	var d := CursorRules.decide(false, false, false, false)
	assert_eq(d.mouse, Input.MOUSE_MODE_HIDDEN)
	assert_eq(d.reticle, true)


func test_anything_to_click_gives_the_pointer() -> void:
	for args in [[true, false, false, true], [false, true, false, true], [false, false, true, false], [true, false, false, false]]:
		var d := CursorRules.decide(args[0], args[1], args[2], args[3])
		assert_eq(d.mouse, Input.MOUSE_MODE_VISIBLE, str(args))
		assert_eq(d.reticle, false, str(args))
