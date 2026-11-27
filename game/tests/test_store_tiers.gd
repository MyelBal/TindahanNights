extends TestCase


func test_the_tier_path_ends_in_walkermart_coming_soon() -> void:
	var names := []
	for t in StoreTiers.TIERS:
		names.append(t.name)
	assert_eq(names, ["Sari-sari Store", "Dale", "Osev", "PureG", "SN Save No", "WalkerMart"])
	var s := {"store_tier": 5, "money": 999999, "rep": 100}
	assert_eq(StoreTiers.next_tier(s).name, "WalkerMart")
	assert_eq(StoreTiers.upgrade(s), "soon", "WalkerMart cannot be bought yet")
	assert_eq(int(s.store_tier), 5)


func test_each_tier_costs_more_and_sells_higher() -> void:
	for i in range(1, StoreTiers.TIERS.size() - 1):
		var a: Dictionary = StoreTiers.TIERS[i - 1]
		var b: Dictionary = StoreTiers.TIERS[i]
		assert_true(int(b.cost) > int(a.cost) and float(b.price) > float(a.price), b.name + " is a step up")


func test_a_bigger_store_draws_tougher_creatures() -> void:
	assert_eq(StoreTiers.night_mult({"store_tier": 1}), 1.0)
	assert_true(StoreTiers.night_mult({"store_tier": 5}) > StoreTiers.night_mult({"store_tier": 3}))


func test_upgrade_needs_rep_and_money() -> void:
	var s := {"store_tier": 1, "rep": 50, "money": 5000}
	assert_eq(StoreTiers.upgrade(s), "rep")
	s.rep = 60
	assert_eq(StoreTiers.upgrade(s), "ok")
	assert_eq(StoreTiers.tier(s).name, "Dale")
	assert_eq(s.money, 3500)
	assert_eq(StoreTiers.upgrade(s), "rep")
	s.rep = 99
	s.money = 3000
	assert_eq(StoreTiers.upgrade(s), "money")


func test_last_buyable_tier_is_sn_save_no() -> void:
	var s := {"store_tier": 6, "rep": 100, "money": 99999}
	assert_eq(StoreTiers.upgrade(s), "max")
	assert_true(StoreTiers.next_tier(s).is_empty())


func test_higher_tier_means_higher_prices_and_busier() -> void:
	for i in range(1, StoreTiers.TIERS.size()):
		assert_true(StoreTiers.TIERS[i].price > StoreTiers.TIERS[i - 1].price)
		assert_true(StoreTiers.TIERS[i].pace < StoreTiers.TIERS[i - 1].pace)



func test_shelves_hold_more_in_a_bigger_store() -> void:
	assert_eq(StoreTiers.shelf_max({"store_tier": 1}), Catalog.SHELF_MAX)
	assert_eq(StoreTiers.shelf_max({"store_tier": 2}), Catalog.SHELF_MAX + 4)
	assert_true(not StoreTiers.has_wing({"store_tier": 1}) and StoreTiers.has_wing({"store_tier": 2}), "the wing opens at Dale")
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.store_tier = 3
	s.shelf.kape = 0
	s.bodega.kape = 40
	s.carrying = {"1": "kape"}
	assert_eq(StoreRules.stock_shelf(s, 1, "kape"), StoreTiers.shelf_max(s), "a full box fills the bigger shelf")


# Round 6: SN Save No opens on day 22 (StoreTiers.TIERS "day").
func test_the_top_store_opens_on_its_day() -> void:
	var s := StoreRules.new_game()
	s.store_tier = 4
	s.rep = 100
	s.money = 100000
	s.day = 21
	assert_eq(StoreTiers.upgrade(s, 4), "day")
	assert_eq(int(s.money), 100000, "nothing paid")
	s.day = 22
	assert_eq(StoreTiers.upgrade(s, 4), "ok")
	assert_eq(int(s.store_tier), 5)


# A double click on Upgrade: both requests carry the tier seen (Dale), only one buys.
func test_a_double_click_buys_one_tier_sequential() -> void:
	var s := StoreRules.new_game()
	s.store_tier = 2
	s.rep = 100
	s.money = 100000
	assert_eq(StoreTiers.upgrade(s, 2), "ok")
	assert_eq(StoreTiers.upgrade(s, 2), "stale")
	assert_eq(int(s.store_tier), 3)
	assert_eq(int(s.money), 100000 - int(StoreTiers.TIERS[2].cost))


func test_two_requests_in_flight_buy_one_tier_concurrent() -> void:
	# Both left the client before either answer came back: the host handles them one after the other.
	var s := StoreRules.new_game()
	s.store_tier = 2
	s.rep = 100
	s.money = 100000
	var results := [StoreTiers.upgrade(s, 2), StoreTiers.upgrade(s, 2)]
	assert_eq(results.count("ok"), 1)
	assert_eq(results.count("stale"), 1)
	assert_eq(int(s.store_tier), 3)
