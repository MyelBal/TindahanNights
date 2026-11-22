extends TestCase


func test_distance_improves_rarity_odds() -> void:
	var near := LootRules.weights(0.0)
	var far := LootRules.weights(24.0)
	var share := func(w: Array, i: int) -> float:
		var t := 0.0
		for x in w:
			t += float(x)
		return float(w[i]) / t
	assert_true(share.call(far, 3) > share.call(near, 3) * 3.0, "legendary much likelier far out")
	assert_true(share.call(far, 0) < share.call(near, 0))
	assert_eq(LootRules.roll_rarity(0.0, 0.0), "common")
	assert_eq(LootRules.roll_rarity(0.0, 0.9999), "mythical")


func test_chest_drops_never_repeat_blueprints() -> void:
	var s := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var got := {}
	for i in 3000:
		var d := LootRules.chest_drop(s, 30.0, rng)
		if d.kind == "blueprint":
			assert_true(not got.has(d.id), "blueprint dropped twice")
			got[d.id] = true
	assert_true(got.size() >= 6, "most blueprints found eventually")
	assert_true(int(s.materials.get("scrap", 0)) > 0)


func test_vehicle_shop_needs_memory_blueprint_materials_money() -> void:
	var s := {"money": 10000, "memories": []}
	assert_eq(VehicleRules.buy(s, "bike"), "shop")
	s.memories = [1]
	assert_eq(VehicleRules.buy(s, "bike"), "ok")
	assert_eq(VehicleRules.buy(s, "bike"), "owned")
	assert_eq(VehicleRules.buy(s, "motor"), "blueprint")
	s.blueprints = {"bp_motor": true}
	assert_eq(VehicleRules.buy(s, "motor"), "materials")
	s.materials = {"scrap": 3}
	assert_eq(VehicleRules.buy(s, "motor"), "ok")
	assert_eq(int(s.materials.scrap), 0)
	assert_eq(VehicleRules.best(s), "motor")
	assert_true(VehicleRules.speed("motor") > VehicleRules.speed("bike"))
	assert_eq(VehicleRules.speed(""), 1.0)
