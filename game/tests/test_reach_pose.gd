extends TestCase
## ReachPose: the third-person arm the partner sees when this player uses something.


func test_the_reach_rises_holds_and_falls_back() -> void:
	assert_eq(ReachPose.weight(-0.1, 0.55), 0.0)
	assert_eq(ReachPose.weight(0.0, 0.55), 0.0)
	assert_eq(ReachPose.weight(0.3, 0.55), 1.0, "held in the middle")
	assert_true(ReachPose.weight(0.06, 0.55) > 0.4 and ReachPose.weight(0.06, 0.55) < 0.6, "half way out")
	assert_eq(ReachPose.weight(0.55, 0.55), 0.0, "back at the end")
	assert_eq(ReachPose.weight(0.9, 0.55), 0.0)


func test_the_arm_points_at_what_was_used() -> void:
	assert_almost(ReachPose.arm_pitch(Vector3(0, 0, 1)), -PI * 0.5, 0.001, "level: straight ahead")
	assert_almost(ReachPose.arm_pitch(Vector3(0, 1, 1)), -PI * 0.75, 0.001, "a high shelf: up at 45 degrees")
	assert_almost(ReachPose.arm_pitch(Vector3(0, -1, 1)), -PI * 0.25, 0.001, "the counter below: down at 45")
	assert_almost(ReachPose.arm_pitch(Vector3(0, 1, 0)), -PI, 0.001, "straight up")


func test_each_rider_has_their_bike_color() -> void:
	assert_eq(VehicleModels.bike_color("her"), Color("ff6fa3"), "hers pink")
	assert_eq(VehicleModels.bike_color("him"), Color("3f8fe0"), "his blue")
	assert_eq(VehicleModels.bike_color(""), VehicleModels.BIKE_GREY, "no rider: grey")
	assert_eq(VehicleModels.bike_color("someone"), VehicleModels.BIKE_GREY, "an unknown look: grey (fail closed)")
