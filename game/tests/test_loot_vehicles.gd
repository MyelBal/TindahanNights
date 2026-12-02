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


func test_angkas_hop_on_and_off() -> void:
	var s := {"money": 0, "vehicles": {"motor": true}, "riding": {"1": true}}
	# Not near: X just rides your own.
	assert_eq(VehicleRules.toggle(s, "2", "1", false), {"riding": true})
	VehicleRules.toggle(s, "2", "1", false)   # off again
	# Near the riding partner: hop on behind.
	assert_eq(VehicleRules.toggle(s, "2", "1", true), {"angkas": true})
	assert_eq(VehicleRules.driver_of(s, "2"), "1")
	# The driver stops: the passenger is dropped.
	assert_eq(VehicleRules.toggle(s, "1", "2", true), {"riding": false})
	assert_eq(VehicleRules.driver_of(s, "2"), "")
	# X while a passenger hops off.
	s.riding["1"] = true
	VehicleRules.toggle(s, "2", "1", true)
	assert_eq(VehicleRules.toggle(s, "2", "1", true), {"angkas": false})


func test_every_ride_has_wheels_and_a_back_seat() -> void:
	for id in VehicleRules.ORDER:
		var r := VehicleModels.build(id)
		assert_true(VehicleModels.wheels(r).size() >= 2, id)
		assert_true(r.has_meta("back") and r.has_meta("seat_y"), id)
		r.free()


func test_the_inventory_lists_finds_rarest_first_with_counts() -> void:
	var s := {"materials": {"scrap": 3, "moonstone": 1, "bamboo": 0}, "blueprints": {"bp_rifle": true, "bp_cluster": true, "bp_nope": true}}
	var inv := LootRules.inventory(s)
	var ids := inv.map(func(r): return r.id)
	assert_eq(ids, ["bp_cluster", "moonstone", "bp_rifle", "scrap"])   # legendary, epic, rare, common
	assert_eq(int(inv[3].count), 3)
	assert_eq(str(inv[0].text), LootRules.BLUEPRINTS.bp_cluster.unlocks)
	assert_eq(LootRules.inventory({}).size(), 0)


func test_every_find_has_a_picture() -> void:
	for id in LootRules.MATERIALS:
		assert_eq(LootIcon.kind_of(id), id)
	for id in LootRules.BLUEPRINTS:
		assert_true(LootIcon.kind_of(id).begins_with("bp_"), id)
	assert_eq(LootIcon.kind_of("bp_motor"), "bp_ride")
	assert_eq(LootIcon.kind_of("bp_rifle"), "bp_gun")
	assert_eq(LootIcon.kind_of("kape"), "")


# User: "check the vehicle equip stays even after exploration, it still be equipped by the morning". The ride
# is a choice the player made with X: no phase change takes it away (it hides in first person in the store).
func test_the_ride_stays_on_through_the_forest_the_morning_and_the_next_night() -> void:
	var s := StoreRules.new_game()
	s.vehicles = {"bike": true}
	s.memories = [1]
	VehicleRules.toggle(s, "1", "", false)
	assert_true(bool(s.riding["1"]))
	ExpeditionRules.start(s)
	s.phase = "dawn"   # home through the portal (GameState "go_home")
	StoreRules.next_day(s)
	assert_eq(s.phase, "day")
	StoreRules.night_start(s, 5)
	assert_true(bool(s.riding.get("1", false)), "still on the bike the next night")
	assert_eq(VehicleRules.best(s), "bike")
