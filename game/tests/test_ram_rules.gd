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
