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
	assert_eq(StoreLayout.windows(5), 4)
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
		var slots := StoreLayout.product_slots(L, StoreLayout.PRODUCT_CAT, Catalog.ORDER)
		assert_eq(slots.size(), Catalog.ORDER.size())
		for pid in slots:
			var sl: Dictionary = slots[pid]
			var f: Dictionary = L.faces[sl.face_i]
			assert_eq(StoreLayout.CATEGORIES[int(sl.face_i) % StoreLayout.CATEGORIES.size()], StoreLayout.PRODUCT_CAT[pid], pid + " on its category's shelf")
			var last_unit: Vector3 = sl.pos + sl.dir * (0.1 + 3 * 0.34)
			assert_true((f.rect as Rect2).grow(0.01).has_point(Vector2(f.rect.get_center().x, last_unit.z)), "tier %d %s fits on the shelf" % [t, pid])
			assert_true(not StoreLayout.blocked(L, sl.stand, 0.2), "tier %d %s: staff can stand there" % [t, pid])
