extends TestCase


func test_the_sari_sari_store_keeps_its_own_layout() -> void:
	assert_true(StoreLayout.build(1).is_empty())
	assert_eq(StoreLayout.windows(1), 1)


func test_each_tier_is_bigger_with_more_shelves_and_windows() -> void:
	var last_area := 9.5 * 7.25
	var last_faces := 0
	var last_win := 1
	for t in [2, 3, 4, 5]:
		var L := StoreLayout.build(t)
		var area: float = (L.rect as Rect2).get_area()
		assert_true(area > last_area, "tier %d is bigger" % t)
		assert_true(L.faces.size() >= last_faces, "tier %d has at least as many shelf faces" % t)
		assert_true(L.windows.size() >= last_win, "tier %d has at least as many windows" % t)
		assert_eq(L.windows.size(), StoreLayout.windows(t))
		assert_true(float(L.gondola_len) >= 3.0, "gondolas at least 3 m long at tier %d" % t)
		last_area = area
		last_faces = L.faces.size()
		last_win = L.windows.size()
	assert_eq([StoreLayout.windows(1), StoreLayout.windows(2), StoreLayout.windows(3), StoreLayout.windows(4), StoreLayout.windows(5)],
		[1, 2, 4, 6, 8], "sari-sari 1, Dale 2, Osev 4, then 6 and 8")
	for t in range(2, 6):   # the openings never touch: a post of at least 0.4 m between windows
		var L := StoreLayout.build(t)
		var xs: Array = (L.windows as Array).duplicate()
		xs.sort()
		for i in range(1, xs.size()):
			assert_true(float(xs[i]) - float(xs[i - 1]) - StoreLayout.window_w(t) >= 0.39, "tier %d windows %d-%d" % [t, i - 1, i])
	assert_true(StoreLayout.restockers(5) > StoreLayout.restockers(2))


func test_aisles_let_two_people_pass() -> void:
	for t in [2, 3, 4, 5]:
		var L := StoreLayout.build(t)
		assert_true(float(L.aisle) >= StoreLayout.AISLE_MIN, "tier %d aisle %.2f m" % [t, L.aisle])
		assert_true(int(L.gondolas) >= 3, "tier %d has gondolas" % t)
		assert_true(StoreLayout.MAX_RECT.grow(0.01).encloses(L.rect), "tier %d within the biggest footprint" % t)
		assert_true((L.rect as Rect2).end.x < 7.8 - 1.4 and (L.rect as Rect2).position.x > -10.6 + 1.0, "clear of the north lanes")


func test_everything_is_inside_the_building() -> void:
	for t in [2, 3, 4, 5]:
		var L := StoreLayout.build(t)
		var r: Rect2 = L.rect
		for s: Rect2 in L.solids:
			assert_true(r.grow(0.01).encloses(s), "tier %d solid %s inside" % [t, s])
		for k in L.nodes:
			var p: Vector3 = L.nodes[k]
			assert_true(r.has_point(Vector2(p.x, p.z)), "tier %d node %s inside" % [t, k])


func test_walkways_are_clear_of_shelves_and_connected() -> void:
	for t in [2, 3, 4, 5]:
		var L := StoreLayout.build(t)
		for k in L.nodes:
			assert_true(not StoreLayout.blocked(L, L.nodes[k], StoreLayout.CLEAR), "tier %d node %s is clear" % [t, k])
		for e in L.edges:
			var a: Vector3 = L.nodes[e[0]]
			var b: Vector3 = L.nodes[e[1]]
			for i in 21:
				var p := a.lerp(b, i / 20.0)
				assert_true(not StoreLayout.blocked(L, p, StoreLayout.CLEAR), "tier %d edge %s-%s clear at %s" % [t, e[0], e[1], p])
		# Connected: a flood from the first window reaches every node.
		var adj := {}
		for e in L.edges:
			adj.get_or_add(e[0], []).append(e[1])
			adj.get_or_add(e[1], []).append(e[0])
		var seen := {"w0": true}
		var todo := ["w0"]
		while not todo.is_empty():
			var k = todo.pop_back()
			for nb in adj.get(k, []):
				if not seen.has(nb):
					seen[nb] = true
					todo.append(nb)
		assert_eq(seen.size(), L.nodes.size(), "tier %d: every walkway point is reachable" % t)


func test_shelf_stands_are_in_the_aisles() -> void:
	for t in [2, 5]:
		var L := StoreLayout.build(t)
		for f in L.faces:
			for u in [0.1, 0.5, 0.9]:
				var p := StoreLayout.stand(f, u)
				assert_true(not StoreLayout.blocked(L, p, 0.2), "tier %d stand %s clear" % [t, p])



func test_every_product_fits_on_its_category_shelf() -> void:
	for t in [2, 3, 4, 5]:
		var L := StoreLayout.build(t)
		var slots := StoreLayout.product_slots(L, StoreLayout.PRODUCT_CAT, Catalog.for_tier(t))
		assert_eq(slots.size(), Catalog.for_tier(t).size())
		for pid in slots:
			var sl: Dictionary = slots[pid]
			var f: Dictionary = L.faces[sl.face_i]
			assert_eq(StoreLayout.CATEGORIES[int(sl.face_i) % StoreLayout.CATEGORIES.size()], StoreLayout.PRODUCT_CAT[pid], pid + " on its category's shelf")
			var last_unit: Vector3 = sl.pos + sl.dir * (0.1 + 3 * 0.34)
			assert_true((f.rect as Rect2).grow(0.01).has_point(Vector2(f.rect.get_center().x, last_unit.z)), "tier %d %s fits on the shelf" % [t, pid])
			assert_true(not StoreLayout.blocked(L, sl.stand, 0.2), "tier %d %s: staff can stand there" % [t, pid])



func test_a_bigger_store_sells_more_each_on_its_category_shelf() -> void:
	assert_eq(Catalog.for_tier(1).size(), 8, "the sari-sari store's eight")
	for t in [2, 3, 4, 5]:
		assert_eq(Catalog.new_at(t).size(), 3, "three new products at tier %d" % t)
		assert_true(Catalog.for_tier(t).size() > Catalog.for_tier(t - 1).size())
	for pid in Catalog.ORDER:
		assert_true(StoreLayout.PRODUCT_CAT.has(pid), pid + " has a shelf category")
		var cat: String = StoreLayout.PRODUCT_CAT[pid]
		var t := Catalog.tier_of(pid)
		var faces: int = (StoreLayout.build(maxi(t, 2)).faces as Array).size()
		assert_true(StoreLayout.CATEGORIES.find(cat) < faces, "%s's shelf (%s) exists at tier %d" % [pid, cat, t])
	assert_true(not Catalog.unlocked(9).has("corned"), "not in the sari-sari store")
	assert_true(Catalog.unlocked(9, 2).has("corned"), "on sale at Dale")


func test_growing_brings_starter_crates_of_the_new_goods() -> void:
	var s := StoreRules.new_game()
	s.day = 9
	StoreRules.start_day(s)
	s.money = 99999
	s.rep = 100
	assert_eq(StoreTiers.upgrade(s), "ok")
	for pid in Catalog.new_at(2):
		assert_true(int(s.bodega[pid]) > 0 and int(s.shelf[pid]) > 0, pid + " arrives stocked")
	assert_true(StoreRules.in_stock(s).has("chicharon"), "customers can order it")


func test_lot_pads_guard_the_back_until_the_store_grows_over_them() -> void:
	var pads := StoreLayout.lot_pads()
	assert_true(pads.size() >= 4, "towers can stand behind the sari-sari store (%d pads)" % pads.size())
	for i in pads.size():
		assert_true(LaneMap.dist_to_lanes(pads[i]) >= 1.6, "off the creature lanes")
		assert_true(LaneMap.dist_to_lanes(pads[i]) <= StoreLayout.PAD_REACH, "but within a tower's reach of one")
		assert_true(StoreLayout.MAX_RECT.has_point(Vector2(pads[i].x, pads[i].z)), "on the lot")
		for j in range(i + 1, pads.size()):
			assert_true(Vector2(pads[i].x - pads[j].x, pads[i].z - pads[j].z).length() >= 2.4, "spaced out")
	var last := 999
	for t in [1, 2, 3, 4, 5]:
		var open := 0
		for p in pads:
			if StoreLayout.pad_open(p, t):
				open += 1
				assert_true(not StoreLayout.footprint(t).has_point(Vector2(p.x, p.z)), "never inside the building")
		assert_true(open <= last, "a bigger store leaves fewer (tier %d: %d)" % [t, open])
		last = open
	assert_eq(last, 0, "SN Save No fills the whole lot")


func test_growing_over_a_tower_packs_it_up_with_a_full_refund() -> void:
	var pads := PackedVector3Array([Vector3(30, 0.25, 30)])
	pads.append_array(StoreLayout.lot_pads())
	TowerRules.pad_positions = pads
	TowerRules.lot_from = 1
	var covered := -1
	for i in range(1, pads.size()):
		if StoreLayout.pad_open(pads[i], 1) and not StoreLayout.pad_open(pads[i], 2):
			covered = i
			break
	assert_true(covered > 0, "some pad is covered at Dale")
	var s := StoreRules.new_game()
	s.day = 9
	StoreRules.start_day(s)
	s.money = 10000
	s.rep = 100
	assert_eq(TowerRules.build(s, covered, "turret"), "ok")
	assert_eq(TowerRules.build(s, 0, "turret"), "ok")
	var spent := int(s.towers[str(covered)].spent)
	var before := int(s.money)
	assert_eq(StoreTiers.upgrade(s), "ok")
	assert_true(not s.towers.has(str(covered)), "packed up")
	assert_true(s.towers.has("0"), "a town pad keeps its tower")
	assert_eq(int(s.money), before - int(StoreTiers.TIERS[1].cost) + spent, "full refund")
	assert_eq(TowerRules.build(s, covered, "turret"), "closed", "the building stands there now")
	TowerRules.pad_positions = PackedVector3Array()
	TowerRules.lot_from = 1 << 30
