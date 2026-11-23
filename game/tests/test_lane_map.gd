extends TestCase


func test_more_entry_points_open_night_by_night() -> void:
	assert_eq(LaneMap.lanes_for_night(1).size(), 2)
	assert_eq(LaneMap.lanes_for_night(2).size(), 4)
	assert_eq(LaneMap.lanes_for_night(4).size(), 6)
	assert_eq(LaneMap.lanes_for_night(6).size(), 10)
	assert_eq(LaneMap.lanes_for_night(30).size(), 10)
	var wd: Node = load("res://scripts/wave_director.gd").new()
	for n in [1, 3, 5, wd.night_count() + 2]:
		for w in wd.waves_for_night(n):
			assert_eq(w.spawn_points, LaneMap.lanes_for_night(n), "night %d waves use its open entry points" % n)
	wd.free()


func test_every_lane_ends_on_the_one_trunk_to_the_store_front() -> void:
	for lane in LaneMap.LANES:
		var p := LaneMap.path(lane)
		var tail := p.slice(p.size() - 3)
		for i in 3:
			assert_vec_almost(tail[i], LaneMap.TRUNK[i], 0.001, lane + " joins the trunk")
		assert_true(p[p.size() - 1].z > -4.5 and p[p.size() - 1].z < -3.0, "ends at the store's front wall")
		var e: Vector3 = p[0]
		assert_true(absf(e.x) >= 21.5 or absf(e.z) >= 21.5, lane + " starts at the town edge")
		assert_true(LaneMap.length(lane) > 20.0)
	assert_eq(LaneMap.ORDER.size(), LaneMap.LANES.size())


func test_lanes_keep_clear_of_houses_and_the_store() -> void:
	var blocks: Array = [Rect2(-5.0, -12.0, 10.0, 8.6), Rect2(-9.4, -12.1, 4.5, 7.7)]   # the store (front wall) and its west wing
	for h in HouseRules.HOUSES:
		blocks.append(h.rect)
	for lane in LaneMap.LANES:
		var p := LaneMap.path(lane)
		for i in range(1, p.size()):
			for k in 21:
				var q: Vector3 = p[i - 1].lerp(p[i], k / 20.0)
				for b in blocks:
					var r: Rect2 = b.grow(LaneMap.WIDTH * 0.5)
					if b == blocks[0] and i == p.size() - 1:
						continue   # the last leg walks up to the store's front
					assert_true(not r.has_point(Vector2(q.x, q.z)), "%s leg %d crosses %s at %s" % [lane, i, b, q])


func test_entry_trails_are_level_ground() -> void:
	for lane in LaneMap.ORDER:
		var p := LaneMap.path(lane)
		var a := LaneMap.approach_point(lane)
		for i in 11:
			var q := a.lerp(p[0], i / 10.0)
			assert_eq(TerrainRules.height(q.x, q.z), 0.0, "%s trail level at %s" % [lane, q])


func test_build_pads_line_the_trunk() -> void:
	var c := LaneMap.pad_candidates()
	var trunk := 0
	for q in c:
		if q.z > -2.0 and q.z < 8.0 and absf(q.x) < 4.0:
			trunk += 1
	assert_true(trunk >= 3, "pads along the trunk")
