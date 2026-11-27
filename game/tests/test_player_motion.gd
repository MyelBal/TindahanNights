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


# ---- netcode step 2: one velocity step from one input

func _inp(move: Vector2, buttons := 0) -> Array:
	return PlayerInput.pack(1, 1, move, 0.0, 0.0, buttons)


func test_a_step_walks_along_the_input_at_the_base_speed() -> void:
	var v := PlayerMotion.step(Vector3.ZERO, _inp(Vector2(0, 1)), 6.0, true, false, 20.0, 1.0 / 60.0)
	assert_vec_almost(v, Vector3(0, 0, 6))


func test_sprint_speeds_up_and_jump_leaves_the_floor() -> void:
	var v := PlayerMotion.step(Vector3.ZERO, _inp(Vector2(1, 0), PlayerInput.SPRINT | PlayerInput.JUMP), 6.0, true, false, 20.0, 1.0 / 60.0)
	assert_almost(v.x, 6.0 * PlayerMotion.SPRINT_MULT)
	assert_almost(v.x, 11.1)   # 6 m/s walking -> 11.1 m/s sprinting (round 6: about 20% faster than 9.3)
	assert_almost(v.y, PlayerMotion.JUMP_SPEED)


func test_a_hop_jumps_like_the_button_and_the_air_only_falls() -> void:
	assert_almost(PlayerMotion.step(Vector3.ZERO, _inp(Vector2(1, 0)), 6.0, true, true, 20.0, 0.1).y, PlayerMotion.JUMP_SPEED)
	var air := PlayerMotion.step(Vector3(0, 2.0, 0), _inp(Vector2.ZERO, PlayerInput.JUMP), 6.0, false, false, 20.0, 0.1)
	assert_almost(air.y, 0.0, 0.001, "no jump in mid-air: gravity takes 2 m/s off in 0.1 s")


func test_the_same_inputs_replayed_give_the_same_path() -> void:
	# Prediction (step 4) replays inputs the host has not confirmed: the step must be a pure function of them.
	var ins := [_inp(Vector2(0.6, 0.8)), _inp(Vector2(0.6, 0.8), PlayerInput.JUMP), _inp(Vector2(-1, 0), PlayerInput.SPRINT)]
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	for i in ins.size():
		a = PlayerMotion.step(a, ins[i], 3.6, i == 0, false, 20.0, 1.0 / 60.0)
	for i in ins.size():
		b = PlayerMotion.step(b, ins[i], 3.6, i == 0, false, 20.0, 1.0 / 60.0)
	assert_vec_almost(a, b, 0.0)
