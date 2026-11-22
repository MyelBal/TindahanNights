extends TestCase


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


func test_max_tier() -> void:
	var s := {"store_tier": 4, "rep": 100, "money": 99999}
	assert_eq(StoreTiers.upgrade(s), "max")
	assert_true(StoreTiers.next_tier(s).is_empty())


func test_higher_tier_means_higher_prices_and_busier() -> void:
	for i in range(1, StoreTiers.TIERS.size()):
		assert_true(StoreTiers.TIERS[i].price > StoreTiers.TIERS[i - 1].price)
		assert_true(StoreTiers.TIERS[i].pace < StoreTiers.TIERS[i - 1].pace)
