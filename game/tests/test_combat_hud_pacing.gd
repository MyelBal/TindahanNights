extends TestCase


func test_quantize_steps_a_fraction() -> void:
	assert_eq(HudPacing.quantize(0.0, 30), 0)
	assert_eq(HudPacing.quantize(0.5, 30), 15)
	assert_eq(HudPacing.quantize(1.0, 30), 30)
	assert_eq(HudPacing.quantize(2.0, 30), 30)
	assert_eq(HudPacing.quantize(-1.0, 30), 0)


func test_redraw_waits_for_the_frame_budget_when_nothing_changed() -> void:
	var sig := [100, 5]
	assert_true(not HudPacing.redraw_due(sig, [100, 5], 0.01, 30.0))
	assert_true(HudPacing.redraw_due(sig, [100, 5], 0.04, 30.0))


func test_redraw_is_immediate_when_a_number_changes() -> void:
	assert_true(HudPacing.redraw_due([100, 5], [100, 4], 0.0, 30.0))
