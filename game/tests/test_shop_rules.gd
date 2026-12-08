extends TestCase
## ShopRules: the walk-in shops in the four neighbors' houses (user test 2026-11-27 round 6).


func test_every_house_has_one_shop_and_every_shop_its_own_kind() -> void:
	var houses := {}
	var ids := {}
	for sh in ShopRules.SHOPS:
		assert_true(int(sh.house) >= 0 and int(sh.house) < HouseRules.HOUSES.size(), str(sh))
		houses[int(sh.house)] = true
		ids[str(sh.id)] = true
		assert_true(ShopRules.MAP_LABEL.has(sh.id), "map label for " + str(sh.id))
		assert_eq(ShopRules.by_id(str(sh.id)), sh)
	assert_eq(houses.size(), HouseRules.HOUSES.size(), "one shop per house")
	assert_eq(ids.keys().size(), ShopRules.SHOPS.size(), "ids unique")
	for id in ["towers", "vehicles", "guns", "pets"]:
		assert_true(ids.has(id), id + " has a shop")
	assert_eq(ShopRules.by_id("walkermart"), {}, "an unknown id is no shop")


func test_each_door_is_just_outside_its_house_on_the_store_side() -> void:
	for i in ShopRules.SHOPS.size():
		var d := ShopRules.door(i)
		var p := Vector2(d.x, d.z)
		for h in HouseRules.HOUSES:
			assert_true(not (h.rect as Rect2).grow(0.3).has_point(p), "door %d is outside every house" % i)
		var c := HouseRules.center(int(ShopRules.SHOPS[i].house))
		assert_true(p.length() < Vector2(c.x, c.z).length(), "door %d faces the store" % i)
		var r: Rect2 = HouseRules.HOUSES[int(ShopRules.SHOPS[i].house)].rect
		assert_true(r.grow(ShopRules.DOOR_OUT + 0.01).has_point(p), "door %d stands at its own wall" % i)


func test_each_door_faces_straight_out_of_its_wall() -> void:
	for i in ShopRules.SHOPS.size():
		var f := ShopRules.facing(i)
		assert_almost(f.length(), 1.0, 0.001, "unit")
		assert_true(absf(f.x) == 1.0 or absf(f.z) == 1.0, "along an axis: %s" % f)
		var r: Rect2 = HouseRules.HOUSES[int(ShopRules.SHOPS[i].house)].rect
		var back := ShopRules.door(i) - f * ShopRules.DOOR_OUT
		assert_true(r.grow(0.01).has_point(Vector2(back.x, back.z)), "one DOOR_OUT back is the wall")


func test_near_finds_the_door_you_stand_at_and_nothing_elsewhere() -> void:
	for i in ShopRules.SHOPS.size():
		assert_eq(ShopRules.near(ShopRules.door(i)), i)
		assert_eq(ShopRules.near(ShopRules.door(i) + Vector3(ShopRules.DOOR_RANGE - 0.2, 0, 0)), i, "a step aside")
		for j in ShopRules.SHOPS.size():
			if j != i:
				assert_true(ShopRules.door(i).distance_to(ShopRules.door(j)) > 2.0 * ShopRules.DOOR_RANGE, "doors %d and %d apart" % [i, j])
	assert_eq(ShopRules.near(Vector3.ZERO), -1, "the store is no shop's door")
	assert_eq(ShopRules.near(Vector3(0, 0, 12)), -1)


func test_open_by_day_and_dawn_closed_at_night_and_in_anything_unknown() -> void:
	for ph in ["day", "summary", "dawn"]:
		assert_true(ShopRules.is_open(ph), ph)
	for ph in ["night", "expedition", "memory", "menu", "", "Day", "bogus"]:
		assert_true(not ShopRules.is_open(ph), "closed in '%s' (fail closed)" % ph)


func test_prompt_and_sign_say_what_you_can_do() -> void:
	var p := ShopRules.prompt(3, "day")
	assert_true(p.begins_with("[F] Enter ") and p.contains(ShopRules.SHOPS[3].name), p)
	var c := ShopRules.prompt(3, "night")
	assert_true(not c.contains("[F]") and c.contains("closed"), c)
	assert_true(ShopRules.sign_text(0, "day").ends_with("OPEN"))
	assert_true(ShopRules.sign_text(0, "night").ends_with("CLOSED"))


func test_the_sign_hangs_under_every_house_eave() -> void:
	for h in TownBuilder.HOUSES:
		assert_true(ShopRules.SIGN_Y + ShopRules.SIGN_H * 0.5 < float((h.size as Vector3i).y) * TownBuilder.S, "under a %d-voxel wall" % h.size.y)
	assert_true(ShopRules.SIGN_Y - ShopRules.SIGN_H * 0.5 > ShopRules.DOOR_SIZE.y, "over the door and a player's head")


func test_a_tap_on_the_door_goes_in_and_a_tap_beside_it_does_not() -> void:
	for i in ShopRules.SHOPS.size():
		var out := ShopRules.facing(i)
		var eye := ShopRules.door(i) + out * 1.5 + Vector3(0, 1.5, 0)
		var wall := ShopRules.door(i) - out * ShopRules.DOOR_OUT
		var side := out.cross(Vector3.UP)
		assert_true(ShopRules.ray_hits_door(i, eye, (wall + Vector3(0, 1.0, 0) - eye).normalized()), "the door of shop %d" % i)
		assert_true(ShopRules.ray_hits_door(i, eye, (wall + Vector3(0, ShopRules.SIGN_Y, 0) - eye).normalized()), "its sign")
		assert_true(not ShopRules.ray_hits_door(i, eye, (wall + side * 2.5 + Vector3(0, 1.0, 0) - eye).normalized()), "the wall beside it")
		assert_true(not ShopRules.ray_hits_door(i, eye, out), "looking away")
		assert_true(not ShopRules.ray_hits_door(i, eye, Vector3.UP), "the sky")


func test_an_empty_pet_shop_says_what_unlocks_it_from_the_real_rules() -> void:
	var e := ShopRules.empty_state("pets", {"pets": {}, "day": 1})
	assert_eq(str(e.title), "No pets yet")
	assert_true(str(e.body).contains("Queenchie") and str(e.body).contains("day 2"), str(e.body))
	assert_eq(ShopRules.empty_state("pets", {"pets": {"dog": {"bond": 0}}}), {}, "a pet at home: stock")
	assert_eq(ShopRules.empty_state("guns", {"pets": {}}), {}, "other shops are not this empty")
