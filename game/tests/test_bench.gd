extends TestCase


func test_one_slow_frame_in_a_hundred_sets_the_one_percent_low_and_max() -> void:
	var d := PackedFloat32Array()
	for i in 99:
		d.append(1.0 / 60.0)
	d.append(1.0 / 20.0)
	var s := Bench.summarize(d)
	assert_almost(s.avg_fps, 58.8, 0.5)
	assert_almost(s.p1_low_fps, 20.0, 0.1)
	assert_almost(s.max_ms, 50.0, 0.1)


func test_steady_frames_report_the_same_rate_everywhere() -> void:
	var d := PackedFloat32Array()
	for i in 50:
		d.append(0.01)
	var s := Bench.summarize(d)
	assert_almost(s.avg_fps, 100.0, 0.1)
	assert_almost(s.p1_low_fps, 100.0, 0.1)
	assert_almost(s.max_ms, 10.0, 0.01)


func test_no_frames_is_all_zeros_and_never_divides_by_zero() -> void:
	var s := Bench.summarize(PackedFloat32Array())
	assert_eq(s.avg_fps, 0.0)
	assert_eq(s.p1_low_fps, 0.0)
	assert_eq(s.max_ms, 0.0)
	var z := Bench.summarize(PackedFloat32Array([0.0, 0.0]))
	assert_eq(z.avg_fps, 0.0)
	assert_eq(z.p1_low_fps, 0.0)
