extends TestCase


func test_a_car_clears_creatures_until_its_health_runs_out() -> void:
	# The user's example: a 30-health car meets three 10-health creatures: all cleared, the car is spent.
	var hp := 30
	var cleared := 0
	for i in 3:
		var r := RamRules.ram(hp, 10)
		assert_eq(int(r.dealt), 10)
		hp = int(r.left)
		cleared += 1
	assert_eq(cleared, 3)
	assert_eq(hp, 0, "spent: it explodes")
	var big := RamRules.ram(30, 50)
	assert_eq(int(big.dealt), 30, "a tough creature takes what the car has left")
	assert_eq(int(big.left), 0)


func test_vehicles_drive_from_the_garage_toward_the_entrance() -> void:
	var path := LaneMap.path("south_w")
	var garage := Vector3(2.0, 0, 5.0)
	var r := RamRules.route(path, garage)
	assert_true(r.size() >= 2)
	assert_true(RamRules.dist_to_path(path, r[0]) < 0.01, "starts on the lane")
	assert_true(r[r.size() - 1].is_equal_approx(path[0]), "ends at the entrance")
	var start_store := r[0].distance_to(path[path.size() - 1])
	var end_store := r[r.size() - 1].distance_to(path[path.size() - 1])
	assert_true(end_store > start_store, "against the creatures' flow")


func test_sortie_starts_at_the_store_hatch_and_ends_at_the_cave() -> void:
	var path := LaneMap.path("west")
	var cave := CaveMouth.spawn_point("west")
	var r := RamRules.sortie(path, cave)
	assert_eq(r[0], RamRules.HATCH, "up out of the hatch by the store")
	assert_eq(r[1], path[path.size() - 2], "then out along the trunk (the door point is behind the hatch)")
	assert_eq(r[r.size() - 2], path[0], "the whole lane to its entry point")
	assert_eq(r[r.size() - 1], cave, "and on to the cave")
	assert_eq(r.size(), path.size() + 1)
	assert_true(RamRules.HATCH.distance_to(path[path.size() - 1]) < 3.0, "the hatch is right at the store's door")


func test_cave_mouths_sit_where_creatures_spawn() -> void:
	for lane in LaneMap.LANES:
		var out := CaveMouth.out_dir(lane)
		var to_town := LaneMap.path(lane)[0] - CaveMouth.spawn_point(lane)
		assert_true(out.dot(to_town.normalized()) < -0.99, "the cave faces its lane")
	assert_true(CaveMouth.is_opening(0, 2, 3), "a creature-sized opening")
	assert_true(not CaveMouth.is_opening(10, 2, 3), "rock at the sides")
	assert_true(not CaveMouth.is_opening(0, 15, 3), "rock overhead")


func test_rally_is_the_nearest_lane_point_in_reach() -> void:
	var near := RamRules.rally(["south_w"], Vector3(-8.0, 0, 13.0), 8.0)
	assert_true(near.pos != Vector3.INF, "a lane within reach")
	assert_true(RamRules.dist_to_path(LaneMap.path("south_w"), near.pos) < 0.05, "on the lane itself")
	assert_true((near.dir as Vector3).length() > 0.99)
	assert_true(RamRules.rally(["south_w"], Vector3(40, 0, -40), 8.0).pos == Vector3.INF, "too far: none")
