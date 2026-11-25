extends TestCase
## Static layout checks for the 26 m town: houses, lanes and the store lot (no town is built here).


## A house footprint in meters, grown by `pad`.
func _house_rect(h: Dictionary, pad: float) -> Rect2:
	var s := TownBuilder.S
	return Rect2(h.origin.x * s, h.origin.z * s, h.size.x * s, h.size.z * s).grow(pad)


## Shortest distance from point `p` to the rectangle `r` (0 inside).
func _dist_to_rect(p: Vector2, r: Rect2) -> float:
	var dx := maxf(maxf(r.position.x - p.x, 0.0), p.x - r.end.x)
	var dy := maxf(maxf(r.position.y - p.y, 0.0), p.y - r.end.y)
	return Vector2(dx, dy).length()


## Smallest distance from any lane segment (sampled every 0.25 m) to the rectangle.
func _lanes_to_rect(r: Rect2) -> float:
	var best := INF
	for lane in LaneMap.LANES:
		var p: Array = LaneMap.LANES[lane]
		for i in range(1, p.size()):
			var a := Vector2(p[i - 1].x, p[i - 1].z)
			var b := Vector2(p[i].x, p[i].z)
			var n := maxi(1, ceili(a.distance_to(b) / 0.25))
			for k in n + 1:
				best = minf(best, _dist_to_rect(a.lerp(b, float(k) / n), r))
	return best


func test_houses_clear_of_lanes_and_lot_and_inside_town() -> void:
	var half := TerrainRules.TOWN_HALF - 0.5
	for i in TownBuilder.HOUSES.size():
		var r := _house_rect(TownBuilder.HOUSES[i], 0.9)
		assert_true(_lanes_to_rect(r) >= 1.5, "house %d keeps 1.5 m from every lane" % i)
		assert_true(not r.intersects(StoreLayout.MAX_RECT.grow(1.6)), "house %d stays off the store lot" % i)
		assert_true(absf(r.position.x) < half and absf(r.end.x) < half and absf(r.position.y) < half and absf(r.end.y) < half, "house %d inside the town" % i)


func test_house_footprints_match_house_rules() -> void:
	assert_eq(TownBuilder.HOUSES.size(), HouseRules.HOUSES.size())
	for i in TownBuilder.HOUSES.size():
		var a := _house_rect(TownBuilder.HOUSES[i], 0.0)
		var b: Rect2 = HouseRules.HOUSES[i].rect
		assert_true(a.position.distance_to(b.position) < 0.01 and a.size.distance_to(b.size) < 0.01, "house %d: builder %s vs rules %s" % [i, a, b])


func test_lane_entries_sit_on_the_edge_and_stay_inside() -> void:
	var edge := TerrainRules.TOWN_HALF - 0.4
	for lane in LaneMap.LANES:
		var p: Array = LaneMap.LANES[lane]
		var e: Vector3 = p[0]
		assert_true(absf(maxf(absf(e.x), absf(e.z)) - edge) <= 0.5, "%s entry on the town edge" % lane)
		for i in p.size():
			assert_true(absf(p[i].x) <= TerrainRules.TOWN_HALF and absf(p[i].z) <= TerrainRules.TOWN_HALF, "%s point %d inside the town" % [lane, i])


func test_north_lanes_keep_clear_of_the_store_lot() -> void:
	for lane in ["north_w", "north_e", "far_nw", "far_ne"]:
		var p: Array = LaneMap.LANES[lane]
		if lane.begins_with("far"):
			continue   # far lanes join a north lane before they get near the lot
		for i in range(1, p.size()):
			var a := Vector2(p[i - 1].x, p[i - 1].z)
			var b := Vector2(p[i].x, p[i].z)
			if a.y > -4.5:
				break
			var n := maxi(1, ceili(a.distance_to(b) / 0.25))
			for k in n + 1:
				var q := a.lerp(b, float(k) / n)
				if q.y > -4.5:
					continue
				assert_true(_dist_to_rect(q, StoreLayout.MAX_RECT) >= 2.9, "%s at %s is 3 m from the lot" % [lane, q])


func test_every_tree_and_rock_survives_the_build_checks() -> void:
	for t in TownBuilder.TREES:
		var m := Vector3(t.x, 0, t.y) * TownBuilder.S
		assert_true(LaneMap.dist_to_lanes(m) > 2.2, "tree %s clear of lanes" % t)
		assert_true(not TownBuilder._on_lot(Vector2(m.x, m.z), 1.5), "tree %s off the lot" % t)
		assert_true(TownBuilder._entrance_clear(t), "tree %s leaves the entrances open" % t)
		assert_true(not TownBuilder._on_plaza(t), "tree %s off the plaza" % t)
	for r in TownBuilder.ROCKS:
		var m := Vector3(r.x, 0, r.y) * TownBuilder.S
		assert_true(LaneMap.dist_to_lanes(m) > 2.4, "rock %s clear of lanes" % r)
		assert_true(not TownBuilder._on_lot(Vector2(m.x, m.z), 1.0), "rock %s off the lot" % r)
		assert_true(TownBuilder._entrance_clear(r), "rock %s leaves the entrances open" % r)
		assert_true(not TownBuilder._on_plaza(r), "rock %s off the plaza" % r)


func test_laundry_line_clear_of_lanes_and_lot() -> void:
	var o := TownBuilder.LAUNDRY_ORIGIN
	var s := TownBuilder.S
	var r := Rect2(o.x * s, o.z * s, (TownBuilder.LAUNDRY_LENGTH + 1) * s, s)
	assert_true(_lanes_to_rect(r) >= 2.0, "laundry keeps 2 m from every lane")
	assert_true(not r.intersects(StoreLayout.MAX_RECT), "laundry off the lot")


## Smallest distance from any approach trail (hill start to lane entry, sampled every 0.25 m) to the rectangle.
func _trails_to_rect(r: Rect2) -> float:
	var best := INF
	for lane in LaneMap.LANES:
		var a := LaneMap.approach_point(lane)
		var b: Vector3 = LaneMap.path(lane)[0]
		var n := ceili(a.distance_to(b) / 0.25)
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			best = minf(best, _dist_to_rect(Vector2(q.x, q.z), r))
	return best


func test_fence_runs_keep_clear_of_lanes_and_trails() -> void:
	var runs := TownBuilder.fence_runs()
	assert_true(runs.size() >= 8, "the fence has several runs")
	for r in runs:
		assert_true(_lanes_to_rect(r) >= 1.5, "fence run %s keeps 1.5 m from every lane" % r)
		assert_true(_trails_to_rect(r) >= 1.5, "fence run %s keeps 1.5 m from every trail" % r)
		assert_true(absf(r.position.x) <= TerrainRules.TOWN_HALF and absf(r.end.x) <= TerrainRules.TOWN_HALF and absf(r.position.y) <= TerrainRules.TOWN_HALF and absf(r.end.y) <= TerrainRules.TOWN_HALF, "fence run %s inside the town" % r)


func test_every_lane_entry_and_the_road_have_a_gate() -> void:
	var runs := TownBuilder.fence_runs()
	for lane in LaneMap.LANES:
		var e: Vector3 = LaneMap.LANES[lane][0]
		for r in runs:
			assert_true(_dist_to_rect(Vector2(e.x, e.z), r) >= 2.0, "%s entry has an opening in the fence %s" % [lane, r])
	for sx in [-1.0, 1.0]:
		var edge: float = sx * (TerrainRules.TOWN_HALF - 0.5)
		var c := Vector2(edge, TownBuilder.road_z(edge))
		for r in runs:
			assert_true(_dist_to_rect(c, r) >= 2.0, "the road leaves the town through a gate at %s" % c)


func test_waiting_shed_passes_the_placement_checks() -> void:
	var r := TownBuilder.shed_rect()
	assert_true(_lanes_to_rect(r) >= 2.5, "shed 2.5 m from every lane")
	assert_true(_trails_to_rect(r) >= 2.5, "shed 2.5 m from every trail")
	for lane in LaneMap.LANES:
		var e: Vector3 = LaneMap.LANES[lane][0]
		assert_true(_dist_to_rect(Vector2(e.x, e.z), r) >= 2.5, "shed 2.5 m from the %s entry" % lane)
	assert_true(not r.intersects(StoreLayout.PLAZA.grow(1.0)), "shed off the plaza")
	assert_true(not r.intersects(StoreLayout.MAX_RECT.grow(1.0)), "shed off the lot")
	for h in TownBuilder.HOUSES:
		assert_true(not r.intersects(_house_rect(h, 0.5)), "shed clear of the houses")
	for t in TownBuilder.TREES:
		assert_true(_dist_to_rect(Vector2(t.x, t.y) * TownBuilder.S, r) >= 1.0, "shed clear of tree %s" % t)
	for k in TownBuilder.ROCKS:
		assert_true(_dist_to_rect(Vector2(k.x, k.y) * TownBuilder.S, r) >= 2.0, "shed clear of rock %s" % k)
