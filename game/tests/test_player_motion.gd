extends TestCase


func test_velocity_straight() -> void:
	assert_vec_almost(PlayerMotion.compute_velocity(Vector2(1, 0), 5.0), Vector3(5, 0, 0))


func test_velocity_diagonal_normalized() -> void:
	var v := PlayerMotion.compute_velocity(Vector2(1, 1), 5.0)
	assert_almost(v.length(), 5.0)
	assert_almost(v.x, v.z)


func test_velocity_small_input_kept() -> void:
	assert_almost(PlayerMotion.compute_velocity(Vector2(0.5, 0), 4.0).length(), 2.0)


func test_aim_direction_basic() -> void:
	var d := PlayerMotion.aim_direction(Vector3.ZERO, Vector3(3, 7, 4), Vector3.FORWARD)
	assert_vec_almost(d, Vector3(0.6, 0, 0.8))


func test_aim_direction_degenerate() -> void:
	var d := PlayerMotion.aim_direction(Vector3(1, 0, 1), Vector3(1, 5, 1), Vector3(0, 0, -1))
	assert_vec_almost(d, Vector3(0, 0, -1))


func test_camera_relative_input() -> void:
	var rig := CameraRig.new()
	rig.yaw = 90.0
	# Camera turned 90 deg left: pressing "up" (screen -y) should move along world -x.
	var w := rig.to_world(Vector2(0, -1))
	assert_almost(w.x, -1.0)
	assert_almost(w.y, 0.0)
	rig.free()



func test_jump_and_fall() -> void:
	assert_eq(PlayerMotion.vertical(0.0, true, true, 20.0, 0.016), PlayerMotion.JUMP_SPEED)
	assert_eq(PlayerMotion.vertical(-3.0, true, false, 20.0, 0.016), 0.0)
	assert_almost(PlayerMotion.vertical(2.0, false, true, 20.0, 0.1), 0.0, 0.0001)
	var h := PlayerMotion.JUMP_SPEED * PlayerMotion.JUMP_SPEED / (2.0 * 20.0)
	assert_true(h > 1.0 and h < 1.4, "jump height about a meter")


func test_auto_jump_only_over_low_steps() -> void:
	assert_true(PlayerMotion.should_auto_jump(true, true, true, true))
	assert_true(not PlayerMotion.should_auto_jump(true, true, true, false), "a wall is not a step")
	assert_true(not PlayerMotion.should_auto_jump(false, true, true, true), "not in the air")
	assert_true(not PlayerMotion.should_auto_jump(true, false, true, true), "only while walking")
