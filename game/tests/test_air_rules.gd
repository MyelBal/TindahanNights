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


## User: "make sure that airplanes shoot most of the time within range": a jet reaches well past the strip
## under it, so over its loop the lane below stays in reach.
func test_a_jet_reaches_far_beside_its_path() -> void:
	var jet := Vector3(0, AirRules.ALTITUDE, 0)
	assert_true(AirRules.ENGAGE > AirRules.STRAFE)
	assert_true(AirRules.in_reach(jet, Vector3(AirRules.ENGAGE - 0.1, 0, 0)), "altitude does not count")
	assert_true(not AirRules.in_reach(jet, Vector3(AirRules.ENGAGE + 0.1, 0, 0)))
	# A 10 m loop: from anywhere on it some point of a lane through the base (the x axis) is in reach.
	for i in 72:
		var p := AirRules.lemniscate(TAU * i / 72.0, 10.0)
		assert_true(AirRules.in_reach(p, Vector3(p.x, 0, 0)), "loop point %d has the lane in reach" % i)
