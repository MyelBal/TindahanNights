extends TestCase
## The daily gift: due once a real day, paid once however many taps, the weekly cycle, the ninth, old saves.


func _s(tier := 1) -> Dictionary:
	var s := StoreRules.new_game()
	s.store_tier = tier
	return s


func test_due_only_on_a_later_day() -> void:
	var s := _s()
	assert_true(GiftRules.due(s, "2026-12-08"), "an old save with no gift is due")
	s.gift = {"last": "2026-12-08", "n": 1}
	assert_true(not GiftRules.due(s, "2026-12-08"), "same day")
	assert_true(not GiftRules.due(s, "2026-12-07"), "clock wound back")
	assert_true(GiftRules.due(s, "2026-12-09"), "next day")
	assert_true(GiftRules.due(s, "2027-01-01"), "next year")


func test_a_bad_date_is_never_due() -> void:
	var s := _s()
	for bad in ["", "tomorrow", "2026-13-01", "2026-12-00", "26-12-08", "2026/12/08", "2026-1x-08"]:
		assert_true(not GiftRules.due(s, bad), "bad today %s" % bad)
		assert_eq(GiftRules.open(s, 0, bad).result, "none", "open on %s" % bad)
	s.gift = {"last": "garbage", "n": 2}
	assert_true(GiftRules.due(s, "2026-12-08"), "an unreadable last day does not lock the gift away")


func test_double_open_pays_once() -> void:
	var s := _s()
	var before := int(s.money)
	var a := GiftRules.open(s, 0, "2026-12-08")
	assert_eq(a.result, "ok")
	assert_eq(int(s.money), before + 150)
	assert_eq(GiftRules.open(s, 0, "2026-12-08").result, "stale", "a second tap with the old count")
	assert_eq(GiftRules.open(s, 1, "2026-12-08").result, "none", "even with the new count, today is spent")
	assert_eq(int(s.money), before + 150)


func test_cycle_one_to_seven_and_back() -> void:
	var s := _s()
	var day := 10
	var got: Array = []
	for i in 8:
		var r := GiftRules.open(s, i, "2026-12-%02d" % day)
		assert_eq(r.result, "ok")
		got.append(r.pesos)
		day += 1
	assert_eq(got, [150, 0, 250, 300, 0, 400, 700, 150])
	var s2 := _s()
	s2.gift = {"last": "2026-12-01", "n": 1}
	var two := GiftRules.open(s2, 1, "2026-12-10")
	assert_eq(two.treats, {"dog_treat": 3, "cat_treat": 3, "chick_feed": 3})
	assert_eq(PetRules.treats(s2, "cat_treat"), 3)
	s2.gift = {"last": "2026-12-01", "n": 4}
	assert_eq(GiftRules.open(s2, 4, "2026-12-10").treats["chick_feed"], 5, "the fifth gift: 5 of each")


func test_seventh_fills_the_fever_bar() -> void:
	var s := _s()
	s.gift = {"last": "2026-12-01", "n": 6}
	assert_true(GiftRules.open(s, 6, "2026-12-10").fever)
	s.gift = {"last": "2026-12-01", "n": 0}
	assert_true(not GiftRules.open(s, 0, "2026-12-10").fever)


func test_missing_a_week_continues_the_count() -> void:
	var s := _s()
	GiftRules.open(s, 0, "2026-12-10")
	var r := GiftRules.open(s, 1, "2026-12-24")
	assert_eq(r.n, 2, "two weeks later it is the second gift, not the first")


func test_the_ninth_is_999_for_any_month_and_the_count_moves_on() -> void:
	var s := _s(3)
	var before := int(s.money)
	var r := GiftRules.open(s, 0, "2027-03-09")
	assert_eq(r.pesos, 999, "not multiplied by the tier")
	assert_true(r.ninth)
	assert_eq(int(s.money), before + 999)
	assert_eq(int(s.gift.n), 1)
	assert_true(r.treats.is_empty())
	assert_true(not r.fever, "a ninth never reads as a seventh")


func test_tier_multiplier() -> void:
	assert_eq(GiftRules.open(_s(1), 0, "2026-12-10").pesos, 150)
	assert_eq(GiftRules.open(_s(3), 0, "2026-12-10").pesos, 300, "tier 3: x2")
	assert_eq(GiftRules.open(_s(2), 0, "2026-12-10").pesos, 225, "tier 2: x1.5")


func test_an_old_save_with_no_gift_or_treats() -> void:
	var s := _s()
	s.erase("treats")
	s.erase("gift")
	assert_eq(GiftRules.count(s), 0)
	assert_eq(GiftRules.open(s, 0, "2026-12-10").result, "ok")
	assert_eq(GiftRules.open(_s(), -1, "2026-12-10").result, "stale", "a negative seen is refused")
