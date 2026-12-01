extends TestCase
## End to end over every store tier (1 sari-sari .. 5): as the building grows, the creature lanes, the
## trunk to the front door, the neighbors' houses, the creatures' keep-out box and the tower pads on the lot
## must all still fit together.


func _front(r: Rect2) -> float:
	return r.end.y   # the street side (+z)


func test_every_tier_keeps_the_lanes_clear_of_the_building() -> void:
	for tier in range(1, 6):
		var r := StoreLayout.footprint(tier).grow(LaneMap.WIDTH * 0.5)
		for lane in LaneMap.LANES:
			var p := LaneMap.path(lane)
			for i in range(1, p.size() - 1):   # the last leg walks up to the front door
				for k in 21:
					var q: Vector3 = p[i - 1].lerp(p[i], k / 20.0)
					assert_true(not r.has_point(Vector2(q.x, q.z)), "tier %d: %s leg %d runs through the store at %s" % [tier, lane, i, q])


func test_every_tier_fronts_the_street_where_the_trunk_ends() -> void:
	var end: Vector3 = LaneMap.TRUNK[LaneMap.TRUNK.size() - 1]
	for tier in range(1, 6):
		var r := StoreLayout.footprint(tier)
		assert_true(absf(_front(r) - StoreLayout.FRONT_Z) < 0.3, "tier %d front wall stays on the street (%.2f)" % [tier, _front(r)])
		assert_true(end.x > r.position.x + 1.0 and end.x < r.end.x - 1.0, "tier %d: the trunk meets the front, not a corner" % tier)
		var keep := r.grow(0.45)   # NightDirector's keep_out for creatures
		assert_true(not keep.has_point(Vector2(end.x, end.z)), "tier %d: the lane's end stays outside the keep-out" % tier)
		assert_true(end.z - _front(r) < 1.6, "tier %d: creatures at the lane's end reach the front wall" % tier)


func test_footprints_only_grow_inside_the_lot_and_off_the_houses() -> void:
	var last := Rect2()
	for tier in range(1, 6):
		var r := StoreLayout.footprint(tier)
		assert_true(StoreLayout.MAX_RECT.grow(0.3).encloses(r), "tier %d fits the cleared lot" % tier)
		if tier > 1:
			assert_true(r.get_area() > last.get_area(), "tier %d is bigger than tier %d" % [tier, tier - 1])
		for h in HouseRules.HOUSES:
			assert_true(not r.intersects(h.rect), "tier %d overlaps %s" % [tier, h.name])
		last = r


func test_tower_pads_move_from_the_lot_to_the_roof_as_the_store_grows() -> void:
	var pads := StoreLayout.lot_pads()
	var roof := StoreLayout.roof_pads()
	var prev_lot := pads.size() + 1
	var prev_roof := -1
	for tier in range(1, 6):
		var lot := 0
		for p in pads:
			if StoreLayout.pad_open(p, tier):
				lot += 1
				assert_true(LaneMap.dist_to_lanes(p) <= StoreLayout.PAD_REACH + 0.01, "an open pad guards a lane")
				assert_true(not StoreLayout.footprint(tier).has_point(Vector2(p.x, p.z)), "no pad inside the building")
		var up := 0
		for i in roof.size():
			if StoreLayout.roof_open(i, tier):
				up += 1
				assert_true(StoreLayout.footprint(tier).grow(-1.0).has_point(Vector2(roof[i].x, roof[i].z)), "roof pad %d sits on tier %d's roof" % [i, tier])
		assert_true(lot <= prev_lot, "tier %d leaves no more lot pads than tier %d" % [tier, tier - 1])
		assert_true(up >= prev_roof, "tier %d keeps every roof pad of tier %d" % [tier, tier - 1])
		assert_true(lot + up >= 4, "tier %d still has room for towers by the store (%d lot, %d roof)" % [tier, lot, up])
		if tier == 1:
			assert_eq(up, 0, "no roof pads on the sari-sari store")
		prev_lot = lot
		prev_roof = up


func test_roof_pads_keep_a_lane_in_reach_and_apart() -> void:
	var roof := StoreLayout.roof_pads()
	for i in roof.size():
		var flat := Vector3(roof[i].x, 0, roof[i].z)
		assert_true(LaneMap.dist_to_lanes(flat) <= StoreLayout.PAD_REACH, "roof pad %d reaches a lane" % i)
		for k in range(i + 1, roof.size()):
			assert_true(Vector2(roof[i].x, roof[i].z).distance_to(Vector2(roof[k].x, roof[k].z)) >= 2.4, "roof pads %d and %d apart" % [i, k])


func test_ground_unit_towers_stay_off_the_roof() -> void:
	var keep := [TowerRules.pad_positions, TowerRules.lot_from, TowerRules.roof_from]
	var all := PackedVector3Array([Vector3(20, 0.25, 0)])
	all.append_array(StoreLayout.roof_pads())
	TowerRules.pad_positions = all
	TowerRules.lot_from = 1
	TowerRules.roof_from = 1
	var s := {"store_tier": 2, "towers": {}, "money": 99999, "loadout": TowerRules.ALL.duplicate(), "tower_owned": TowerRules.ALL.duplicate()}
	s.store_tier = 1
	assert_eq(TowerRules.build(s, 1, "turret"), "closed", "no roof pads on the sari-sari store")
	s.store_tier = 3
	assert_true(TowerRules.fits(1, "turret") and not TowerRules.fits(1, "barracks") and TowerRules.fits(0, "barracks"))
	assert_eq(TowerRules.build(s, 1, "garage"), "roof")
	assert_eq(TowerRules.build(s, 2, "bakod"), "roof")
	assert_eq(TowerRules.build(s, 3, "cannon"), "closed", "tier 4's roof pads wait")
	TowerRules.pad_positions = keep[0]
	TowerRules.lot_from = keep[1]
	TowerRules.roof_from = keep[2]


func test_the_town_pads_never_sit_under_any_tier() -> void:
	var big := StoreLayout.footprint(5).grow(0.6)
	for p in LaneMap.pad_candidates():
		if StoreLayout.MAX_RECT.grow(1.6).has_point(Vector2(p.x, p.z)):
			continue   # TownBuilder skips candidates on the lot (lot pads take over there)
		assert_true(not big.has_point(Vector2(p.x, p.z)), "town pad %s sits under the grown store" % p)
