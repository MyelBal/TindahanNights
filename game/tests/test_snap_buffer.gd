extends TestCase
## Netcode step 4b (docs/NETCODE.md): drawing the partner between real updates.


func _walk() -> SnapBuffer:
	var b := SnapBuffer.new()
	for i in 5:
		b.push(i * 0.1, Vector3(i, 0, 0))   # 10 m/s along x, an update every 0.1 s
	return b


func test_between_two_updates_it_blends_them() -> void:
	assert_vec_almost(_walk().sample(0.25), Vector3(2.5, 0, 0))
	assert_vec_almost(_walk().sample(0.1), Vector3(1, 0, 0), 0.001, "exactly on an update")


func test_before_and_after_the_path_it_holds_the_ends() -> void:
	assert_vec_almost(_walk().sample(-1.0), Vector3.ZERO)
	assert_vec_almost(_walk().sample(9.0), Vector3(4, 0, 0), 0.001, "never guessed ahead")
	assert_true(not SnapBuffer.new().sample(0.0).is_finite(), "empty: nothing to draw")


func test_late_and_repeated_updates_are_ignored() -> void:
	var b := _walk()
	b.push(0.25, Vector3(99, 0, 0))
	b.push(0.4, Vector3(99, 0, 0))
	assert_eq(b.size(), 5)
	assert_vec_almost(b.sample(0.25), Vector3(2.5, 0, 0))


func test_a_teleport_starts_the_path_over() -> void:
	var b := _walk()
	b.push(0.5, Vector3(40, 0, 0))
	assert_eq(b.size(), 1)
	assert_vec_almost(b.sample(0.45), Vector3(40, 0, 0), 0.001, "no slide across the map")


func test_after_standing_still_the_walk_starts_when_the_update_came() -> void:
	var b := SnapBuffer.new()
	b.push(0.0, Vector3.ZERO)
	b.push(5.0, Vector3(0.3, 0, 0))   # five seconds standing, then a step
	assert_vec_almost(b.sample(4.9), Vector3.ZERO, 0.001, "still standing 0.1 s before the update")
	assert_true(b.sample(5.0 - SnapBuffer.STEP * 0.5).x < 0.3, "the step is drawn, not jumped")


func test_old_history_is_dropped_and_broken_positions_never_enter() -> void:
	var b := SnapBuffer.new()
	for i in 100:
		b.push(i * 0.05, Vector3(i * 0.01, 0, 0))
	assert_true(b.size() <= int(SnapBuffer.KEEP / 0.05) + 2, "about KEEP seconds kept")
	b.push(10.0, Vector3(NAN, 0, 0))
	assert_true(b.sample(10.0).is_finite())
