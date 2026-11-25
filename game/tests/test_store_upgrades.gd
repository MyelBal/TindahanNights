extends TestCase


func _s() -> Dictionary:
	var s := StoreRules.new_game()
	s.money = 10000
	return s


func test_levels_cost_money_and_need_a_bigger_store() -> void:
	var s := _s()
	assert_eq(StoreUpgrades.level(s, "fan"), 0)
	assert_eq(StoreUpgrades.buy(s, "fan", 0), "ok")
	assert_eq(int(s.money), 10000 - 200)
	assert_eq(StoreUpgrades.buy(s, "fan", 1), "tier", "level 2 needs Dale")
	s.store_tier = 2
	assert_eq(StoreUpgrades.buy(s, "fan", 1), "ok")
	s.store_tier = 3
	assert_eq(StoreUpgrades.buy(s, "fan", 2), "ok")
	assert_eq(StoreUpgrades.buy(s, "fan", 3), "max")
	assert_eq(StoreUpgrades.cost(s, "fan"), -1)
	s.money = 10
	assert_eq(StoreUpgrades.buy(s, "tipjar", 0), "money")
	assert_eq(StoreUpgrades.level(s, "tipjar"), 0)


func test_a_double_click_pays_once() -> void:
	var s := _s()
	assert_eq(StoreUpgrades.buy(s, "shelves", 0), "ok")
	var after := int(s.money)
	assert_eq(StoreUpgrades.buy(s, "shelves", 0), "stale", "the same intent again: nothing")
	assert_eq(int(s.money), after)
	assert_eq(StoreUpgrades.level(s, "shelves"), 1)
	assert_eq(StoreUpgrades.buy(s, "nope", 0), "bad", "unknown line refused")


func test_each_line_changes_its_rule() -> void:
	var s := _s()
	s.money = 20000   # every line to the top
	s.store_tier = 3
	var shelf0 := StoreTiers.shelf_max(s)
	var hp0 := StoreRules.store_hp_max(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var gap0 := StoreRules.spawn_interval(s, rng)
	for id in StoreUpgrades.ORDER:
		for lv in 3:
			assert_eq(StoreUpgrades.buy(s, id, lv), "ok", id)
	assert_eq(StoreTiers.shelf_max(s), shelf0 + 12, "deeper shelves")
	assert_eq(StoreRules.store_hp_max(s), hp0 + 180, "grills")
	assert_eq(int(s.store_hp), hp0 + 180, "bought by day: the store has the new HP tonight")
	assert_almost(StoreUpgrades.patience_mult(s), 1.45, 0.001)
	assert_eq(StoreUpgrades.tip_bonus(s), 6)
	rng.seed = 4
	assert_almost(StoreRules.spawn_interval(s, rng), gap0 / 1.3, 0.01, "signboard: more customers")
	var c := StoreRules.make_customer(s, rng)
	assert_true(float(c.max_patience) >= 40.0 * 1.45 - 0.01, "the fan: customers wait longer")
	s.store_hp = 10
	s.night = {"damage": 0, "destroyed": false, "repair": 0}
	StoreRules.night_end(s)
	assert_eq(int(s.store_hp), hp0 + 180, "repaired to the upgraded maximum at dawn")


func test_describe() -> void:
	assert_eq(StoreUpgrades.describe("tipjar", 2), "+₱4 on every tip")
	assert_eq(StoreUpgrades.describe("fan", 1), "Customers wait 15% longer before they leave")


func test_barbed_wire_hits_back_harder_each_level() -> void:
	var s := _s()
	s.store_tier = 3
	assert_eq(StoreUpgrades.wire_damage(s), 0, "no wire: no damage back")
	var last := 0
	for lv in 3:
		assert_eq(StoreUpgrades.buy(s, "wire", lv), "ok")
		assert_true(StoreUpgrades.wire_damage(s) > last, "level %d hits harder" % (lv + 1))
		last = StoreUpgrades.wire_damage(s)
	assert_eq(StoreUpgrades.describe("wire", 2), "A creature takes 12 damage per hit on the store")
