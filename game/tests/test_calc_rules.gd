extends TestCase


func test_change_math() -> void:
	assert_eq(CalcRules.evaluate("100-56"), 44)
	assert_eq(CalcRules.evaluate("2x28+5"), 61, "times before plus")
	assert_eq(CalcRules.evaluate("500-3x25"), 425)
	assert_eq(CalcRules.evaluate("20-"), 20, "trailing operator ignored")
	assert_eq(CalcRules.evaluate(""), 0)


func test_typing_rules() -> void:
	var e := ""
	for k in ["+", "1", "0", "0", "-", "+", "5", "6"]:
		e = CalcRules.press(e, k)
	assert_eq(e, "100+56", "no leading +, a second operator replaces the first")
	assert_eq(CalcRules.press(e, "back"), "100+5")
	assert_eq(CalcRules.press(e, "clear"), "")
	assert_eq(CalcRules.display("2x28"), "2 × 28")


func test_exact_cash_needs_no_change_panel() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	var c := {"id": 1, "seed": 0, "name": "Ate Joy", "order": {"kape": 2}, "total": 20, "paid": 20,
		"pay": "cash", "state": "waiting", "patience": 50.0, "max_patience": 50.0, "served_at": 0.0}
	s.queue.append(c)
	StoreRules.take_item(s, "kape")
	StoreRules.take_item(s, "kape")
	assert_eq(StoreRules.handover(s, 1), "exact")
	assert_true(s.queue.is_empty(), "served at once")
	assert_eq(int(s.log.sales), 20)
