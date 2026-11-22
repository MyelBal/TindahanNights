extends TestCase
## End-to-end business run: eight in-game days through the pure rules, the way GameState drives them
## (day, summary shop, night, dawn expedition, morning). A careful player restocks, buys a branch lot,
## upgrades it, climbs a store tier and evolves a tower with a blueprint from a chest.

const Econ := preload("res://tests/test_economy.gd")


func _restock(s: Dictionary) -> void:
	for pid in Catalog.unlocked(int(s.day) + 1):
		if int(s.bodega.get(pid, 0)) + int(s.shelf.get(pid, 0)) < Catalog.CRATE_UNITS and int(s.money) > 600:
			StoreRules.buy_crates(s, pid, 1)


func _night(s: Dictionary) -> void:
	StoreRules.night_start(s, 3)
	for i in 8 + 2 * int(s.day):
		StoreRules.night_kill(s, "walker")
	StoreRules.night_store_hit(s, 30)
	StoreRules.night_end(s)


func test_eight_days_of_business() -> void:
	var s := StoreRules.new_game()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bought_lot := false
	var tower_built := false
	var notes := []
	for day in 8:
		if day > 0:
			var before := int(s.money)
			var expected := BranchRules.daily_income(s)
			StoreRules.next_day(s)
			assert_eq(int(s.log.branch_income), expected, "day %d branch payout logged" % s.day)
			assert_true(int(s.money) >= before + expected - 400, "day %d payout reached the wallet (wages aside)" % s.day)
		Econ.simulate_day(s, 100 + day)
		assert_eq(s.phase, "summary", "day %d closes" % s.day)
		assert_true(StoreRules.net_today(s) > 0, "day %d makes money" % s.day)
		# Summary shop.
		_restock(s)
		if StoreTiers.upgrade(s) == "ok":
			notes.append("tier %d on day %d" % [s.store_tier, s.day])
		if not tower_built and TowerRules.build(s, 0, "turret") == "ok":
			tower_built = true
		_night(s)
		assert_true(int(s.money) >= 0, "never in debt")
		# Dawn expedition: buy a lot as soon as it is affordable, then level it.
		ExpeditionRules.start(s)
		if not bought_lot and BranchRules.buy(s, "lot_a", Vector3(40, 0, 12)) == "ok":
			bought_lot = true
			notes.append("branch on day %d" % s.day)
		elif bought_lot and BranchRules.upgrade(s, "lot_a") == "ok":
			notes.append("branch level %d on day %d" % [BranchRules.find(s, "lot_a").level, s.day])
		for i in 6:
			var drop := LootRules.chest_drop(s, 4.0 + i, rng)
			if drop.get("kind", "") == "blueprint":
				if not s.has("blueprints"):
					s.blueprints = {}
				s.blueprints[drop.id] = true
		s.phase = "dawn"
	print("E2E money %d tier %d branches %s blueprints %s | %s" % [s.money, s.store_tier, BranchRules.list(s).size(),
		s.get("blueprints", {}).keys(), "; ".join(notes)])
	assert_true(bought_lot, "a branch was affordable within 8 days")
	assert_true(int(s.store_tier) >= 2, "reached Dale within 8 days")
	# Tower evolution B: gated by the blueprint, works once found.
	var t: Dictionary = s.towers["0"]
	s.money = int(s.money) + 5000
	while int(t.level) < 2:
		TowerRules.upgrade(s, 0)
	s.blueprints = {}
	assert_eq(TowerRules.upgrade(s, 0, "b"), "blueprint")
	s.blueprints = {"bp_sniper": true}
	assert_eq(TowerRules.upgrade(s, 0, "b"), "evolved")


func test_memory_morning_pays_branches_too() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.money = 5000
	BranchRules.buy(s, "lot_a", Vector3.ZERO)
	var m := int(s.money)
	StoreRules.next_day(s)  # the same call the memory chapter's end uses
	assert_eq(int(s.log.branch_income), BranchRules.income(1))
	assert_true(int(s.money) >= m + BranchRules.income(1) - 0, "branch income paid")


func test_save_keeps_the_business() -> void:
	var s := StoreRules.new_game()
	s.money = 9000
	s.rep = 80
	StoreTiers.upgrade(s)
	BranchRules.buy(s, "lot_a", Vector3(3, 0, 4))
	s.blueprints = {"bp_rifle": true}
	var back = bytes_to_var(var_to_bytes(s))
	assert_eq(int(back.store_tier), 2)
	assert_eq(BranchRules.list(back).size(), 1)
	assert_true(LootRules.has_bp(back, "bp_rifle"))
