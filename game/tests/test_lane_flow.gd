extends TestCase


func test_new_paths_are_the_ones_opened_tonight() -> void:
	assert_eq(LaneFlow.new_lanes(1), LaneMap.lanes_for_night(1), "the first night: all new")
	for n in [2, 3, 4, 6]:
		for l in LaneFlow.new_lanes(n):
			assert_true(not LaneMap.lanes_for_night(n - 1).has(l), "%s was not open the night before" % l)
			assert_true(LaneMap.lanes_for_night(n).has(l))


func test_chevrons_cover_whole_paths_in_step() -> void:
	var lanes := LaneMap.lanes_for_night(6)
	var fresh := LaneFlow.new_lanes(6)
	var a := LaneFlow.chevrons(lanes, fresh, 0.0, 1.8)
	assert_true(a.size() > 40, "chevrons along every path (%d)" % a.size())
	var keys := {}
	for m in a:
		var k := Vector2i(roundi(m.pos.x * 2.0), roundi(m.pos.z * 2.0))
		assert_true(not keys.has(k), "no doubles")
		keys[k] = true
		assert_true(LaneMap.dist_to_lanes(m.pos) < 0.2, "on a path")
	var store: Vector3 = LaneMap.TRUNK[LaneMap.TRUNK.size() - 1]
	var near0 := INF
	for m in LaneFlow.chevrons(["south_w"], [], 0.0, 1.8):
		near0 = minf(near0, (m.pos as Vector3).distance_to(store))
	var near1 := INF
	for m in LaneFlow.chevrons(["south_w"], [], 0.5, 1.8):
		near1 = minf(near1, (m.pos as Vector3).distance_to(store))
	assert_true(near1 < near0 or near0 < 0.6, "gliding to the store")
	var one := LaneFlow.chevrons(["south_w"], [], 0.3, 1.8)
	var two := LaneFlow.chevrons(["south_e"], [], 0.3, 1.8)
	var hits := 0
	for m in one:
		for q in two:
			if (m.pos as Vector3).distance_to(q.pos) < 0.05:
				hits += 1
	assert_true(hits >= 3, "in step on the shared trunk (%d)" % hits)
	var red := false
	for m in a:
		red = red or bool(m.fresh)
	assert_eq(red, not fresh.is_empty(), "new paths drawn red")
