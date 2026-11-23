extends TestCase
## Money balance over a two-week playthrough (the gift is played over many evenings): a careful couple who
## restocks, upgrades the store when they can, keeps a few towers and a branch. Prints the trajectory and
## checks the milestones land at sensible days.

const Econ := preload("res://tests/test_economy.gd")


func _restock(s: Dictionary) -> void:
	for pid in Catalog.unlocked(int(s.day) + 1):
		while int(s.bodega.get(pid, 0)) + int(s.shelf.get(pid, 0)) < StoreTiers.shelf_max(s) and int(s.money) > 400:
			if not StoreRules.buy_crates(s, pid, 1):
				break


func _night(s: Dictionary) -> void:
	StoreRules.night_start(s, 3)
	for i in 8 + 2 * int(s.day):
		StoreRules.night_kill(s, "walker")
	StoreRules.night_store_hit(s, 30)
	StoreRules.night_end(s)


func test_three_weeks_of_business_reach_every_tier() -> void:
	var s := StoreRules.new_game()
	var tier_day := {}
	var line := PackedStringArray()
	for day in 24:
		if day > 0:
			StoreRules.next_day(s)
		Econ.simulate_day(s, 300 + day)
		_restock(s)
		if StoreTiers.upgrade(s) == "ok":
			tier_day[int(s.store_tier)] = int(s.day)
		if BranchRules.list(s).is_empty():
			BranchRules.buy(s, "lot_a", Vector3(40, 0, 12))
		_night(s)
		ExpeditionRules.start(s)
		s.phase = "dawn"
		line.append("d%d:%d/r%d/t%d" % [s.day, s.money, s.rep, s.store_tier])
		assert_true(int(s.money) >= 0, "never in debt")
	print("BALANCE ", " ".join(line), " | tiers on days ", tier_day)
	assert_true(tier_day.has(2) and int(tier_day[2]) <= 6, "Dale within the first week")
	assert_true(tier_day.has(3) and int(tier_day[3]) <= 10, "Osev by day 10")
	assert_true(tier_day.has(4) and int(tier_day[4]) <= 15, "PureG within about two weeks")
	assert_true(tier_day.has(5) and int(tier_day[5]) <= 23, "SN Save No in about three weeks")
