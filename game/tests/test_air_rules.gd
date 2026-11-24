extends TestCase


func test_the_jet_flies_a_figure_eight_over_the_base() -> void:
	var a := 7.0
	assert_true(AirRules.lemniscate(0.0, a).is_equal_approx(Vector3(a, 0, 0)), "one loop out east")
	assert_true(AirRules.lemniscate(PI, a).is_equal_approx(Vector3(-a, 0, 0)), "the other out west")
	assert_true(AirRules.lemniscate(PI * 0.5, a).length() < 0.01, "crossing right over the base")
	var far := 0.0
	var last := AirRules.lemniscate(0.0, a)
	var travelled := 0.0
	for i in range(1, 721):
		var p := AirRules.lemniscate(TAU * i / 720.0, a)
		far = maxf(far, p.length())
		travelled += p.distance_to(last)
		last = p
	assert_true(far <= a + 0.01, "never beyond its range")
	assert_almost(travelled / a, 5.244, 0.05)
	assert_almost(AirRules.rate(10.0, a) * travelled / TAU, 10.0, 0.3)
