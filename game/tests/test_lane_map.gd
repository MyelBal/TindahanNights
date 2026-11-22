extends TestCase


func test_south_lane_opens_on_night_three() -> void:
	assert_true(not LaneMap.lanes_for_night(1).has("south"))
	assert_true(not LaneMap.lanes_for_night(2).has("south"))
	assert_true(LaneMap.lanes_for_night(3).has("south"))
	var wd: Node = load("res://scripts/wave_director.gd").new()
	var used := {}
	for w in wd.waves_for_night(3):
		for l in w.spawn_points:
			used[l] = true
	assert_true(used.has("south"), "night 3 waves use the south lane")
	for n in [1, 2]:
		for w in wd.waves_for_night(n):
			assert_true(not w.spawn_points.has("south"), "night %d stays on three lanes" % n)
	for w in wd.waves_for_night(wd.night_count() + 2):
		assert_true(w.spawn_points.has("south"), "endless nights use all four lanes")
	wd.free()


func test_south_lane_reaches_the_store_front_over_level_ground() -> void:
	var p := LaneMap.path("south")
	assert_true(p[p.size() - 1].z > -4.5 and p[p.size() - 1].z < -3.0, "ends at the store's front wall")
	var a := LaneMap.approach_point("south")
	for i in 11:
		var q := a.lerp(p[0], i / 10.0)
		assert_eq(TerrainRules.height(q.x, q.z), 0.0, "trail level at %s" % q)
	assert_true(LaneMap.length("south") > 20.0)


func test_every_lane_has_build_pads() -> void:
	var c := LaneMap.pad_candidates()
	var south := 0
	for q in c:
		if q.z > 4.0 and absf(q.x) < 6.0:
			south += 1
	assert_true(south >= 3, "pads along the south lane")
