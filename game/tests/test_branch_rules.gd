extends TestCase


func test_buy_lots_get_dearer_and_cap_at_three() -> void:
	var s := {"money": 10000}
	assert_eq(BranchRules.lot_price(s), 700)
	assert_eq(BranchRules.buy(s, "1_2", Vector3(20, 0, 36)), "ok")
	assert_eq(s.money, 9300)
	assert_eq(BranchRules.buy(s, "1_2", Vector3(20, 0, 36)), "owned")
	assert_eq(BranchRules.lot_price(s), 1200)
	assert_eq(BranchRules.buy(s, "3_0", Vector3(50, 0, 8)), "ok")
	assert_eq(BranchRules.buy(s, "-2_1", Vector3(-30, 0, 20)), "ok")
	assert_eq(BranchRules.buy(s, "5_5", Vector3(88, 0, 88)), "max")
	assert_eq(s.branches[0].name, "Kanto Branch")
	assert_eq(BranchRules.chunk_of(s.branches[2]), Vector2i(-2, 1))


func test_buy_needs_money() -> void:
	var s := {"money": 100}
	assert_eq(BranchRules.buy(s, "1_1", Vector3.ZERO), "money")
	assert_eq(BranchRules.list(s).size(), 0)


func test_upgrade_and_daily_payout() -> void:
	var s := {"money": 1500}
	BranchRules.buy(s, "1_1", Vector3(24, 0, 24))
	assert_eq(BranchRules.daily_income(s), 90)
	assert_eq(BranchRules.upgrade(s, "1_1"), "ok")
	assert_eq(s.money, 1500 - 700 - 450)
	assert_eq(BranchRules.upgrade(s, "1_1"), "money")
	s.money = 5000
	assert_eq(BranchRules.upgrade(s, "1_1"), "ok")
	assert_eq(BranchRules.upgrade(s, "1_1"), "max")
	assert_eq(BranchRules.upgrade(s, "nope"), "none")
	assert_eq(BranchRules.payout(s), 260)
	assert_eq(s.money, 5000 - 800 + 260)
