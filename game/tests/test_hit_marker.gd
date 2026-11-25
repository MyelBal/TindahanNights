extends TestCase


func test_kind_priority() -> void:
	assert_eq(HitMarker.kind_for("body", false), "body")
	assert_eq(HitMarker.kind_for("legs", false), "body")
	assert_eq(HitMarker.kind_for("head", false), "head")
	assert_eq(HitMarker.kind_for("head", true), "kill")
	assert_eq(HitMarker.kind_for("", true), "kill")


func test_fades_out_in_a_tenth_of_a_second_or_so() -> void:
	assert_almost(HitMarker.alpha(0.0), 1.0)
	assert_true(HitMarker.alpha(0.06) > 0.4 and HitMarker.alpha(0.06) < 0.6)
	assert_almost(HitMarker.alpha(HitMarker.FADE), 0.0)
	assert_almost(HitMarker.alpha(1.0), 0.0)


func test_head_and_kill_are_bigger_and_colored() -> void:
	assert_true(HitMarker.scale_of("head") > HitMarker.scale_of("body"))
	assert_eq(HitMarker.color_of("head"), Color("ffd166"))
	assert_eq(HitMarker.color_of("kill"), Color("ff4d4d"))
	assert_true(HitMarker.color_of("body") != HitMarker.color_of("kill"))
