extends TestCase
## FpsGovernor: a phone that cannot hold 60 is asked for a steady 30, and tries 60 again later.


func _run(g: FpsGovernor, ms: float, sec: float) -> void:
	var t := 0.0
	while t < sec:
		g.feed(ms)
		t += ms / 1000.0


func test_a_phone_keeping_60_stays_at_60() -> void:
	var g := FpsGovernor.new()
	_run(g, 16.7, 10.0)
	assert_true(not g.steady)
	assert_eq(g.cap(60), 60)


func test_a_phone_under_50_fps_is_held_at_a_steady_30() -> void:
	var g := FpsGovernor.new()
	_run(g, 24.0, FpsGovernor.WINDOW_SEC + 0.1)
	assert_true(g.steady, "about 42 fps: flat out, uneven, heating")
	assert_eq(g.cap(60), 30)


func test_a_few_long_frames_are_not_a_slow_phone() -> void:
	var g := FpsGovernor.new()
	for i in 3:
		g.feed(400.0)   # a scene loading: enough to lift the mean over SLOW_MS, not the median
	_run(g, 16.7, FpsGovernor.WINDOW_SEC + 0.1)
	assert_true(not g.steady, "the median frame is fast")


func test_it_tries_60_again_after_a_while() -> void:
	var g := FpsGovernor.new()
	_run(g, 30.0, FpsGovernor.WINDOW_SEC + 0.1)
	assert_true(g.steady)
	g.wait(FpsGovernor.RETRY_SEC - 1.0)
	assert_true(g.steady, "not yet")
	g.wait(1.0)
	assert_true(not g.steady, "60 is tried again")
	_run(g, 16.7, FpsGovernor.WINDOW_SEC + 0.1)
	assert_true(not g.steady, "and kept when the phone keeps up")


func test_frames_not_drawn_at_60_start_the_judgement_again() -> void:
	var g := FpsGovernor.new()
	_run(g, 30.0, FpsGovernor.WINDOW_SEC - 0.5)
	g.reset_window()   # an idle menu at 30: those frames say nothing
	_run(g, 16.7, FpsGovernor.WINDOW_SEC + 0.1)
	assert_true(not g.steady, "judged on the fresh frames only")


func test_the_players_30_stays_30() -> void:
	var g := FpsGovernor.new()
	assert_eq(g.cap(30), 30)
