extends TestCase
## The suki combo: the result table, multipliers, tag teams, the fever, halving, and that nothing unknown counts.

const DAY := StoreRules.DAY_SECONDS


func _s() -> Dictionary:
	var s := StoreRules.new_game()
	s.phase = "day"
	s.log = {"sales": 0, "tips": 0}
	s.money = 600
	return s


func _climb(s: Dictionary, n: int, seat := "1") -> void:
	for i in n:
		ComboRules.score(s, "good", seat)


func test_the_result_table() -> void:
	var rows := [
		["cash", {"result": "ok"}, "good"], ["cash", {"result": "ok", "tip": 5}, "fast"],
		["cash", {"result": "short"}, "bad"], ["cash", {"result": "over"}, "bad"], ["cash", {"result": "till"}, ""],
		["handover", {"result": "exact"}, "fast"], ["handover", {"result": "wrong"}, "bad"],
		["handover", {"result": "revealed"}, "bad"], ["handover", {"result": "paying"}, ""],
		["ewallet", {"result": "ok"}, "good"], ["ewallet", {"result": "ok", "tip": 2}, "fast"],
		["ewallet", {"result": "caught"}, "good"], ["ewallet", {"result": "scammed"}, "bad"],
		["ewallet", {"result": "wrongly_refused"}, "bad"],
		["utang", {"result": "listed"}, "good"], ["utang", {"result": "refused"}, ""], ["utang", {"result": "sorry"}, ""],
	]
	for row in rows:
		assert_eq(ComboRules.judge(row[0], row[1]), row[2], "%s %s" % [row[0], str(row[1])])


func test_unknown_things_change_nothing() -> void:
	var s := _s()
	assert_eq(ComboRules.judge("dance", {"result": "ok"}), "")
	assert_eq(ComboRules.judge("buy", {"result": true}), "", "a bool result")
	assert_eq(ComboRules.judge("cash", {}), "")
	assert_eq(ComboRules.score(s, "weird", "1"), {})
	assert_true(not s.has("combo"), "an unknown verdict does not even make a combo")


func test_multiplier_steps() -> void:
	var want := {0: 1, 2: 1, 3: 2, 5: 2, 6: 3, 9: 3, 10: 4, 14: 4, 15: 5, 99: 5, -4: 1}
	for n in want:
		assert_eq(ComboRules.mult(n), want[n], "streak %d" % n)


func test_a_good_sale_pays_by_multiplier_and_tier() -> void:
	var s := _s()
	var seats := ["1", "1", "1"]
	var res := {}
	for i in 3:
		res = ComboRules.score(s, "good", seats[i])
	assert_eq(res.n, 3)
	assert_eq(res.mult, 2)
	assert_eq(res.pesos, 3, "x2 pays 3")
	var before_money := int(s.money)
	var before_tips := int(s.log.tips)
	_climb(s, 3)   # to 6: x3
	assert_eq(int(s.money) - before_money, 3 + 3 + 6, "the 4th and 5th at x2, the 6th at x3")
	assert_eq(int(s.log.tips) - before_tips, int(s.money) - before_money, "money and tips move together")
	var t2 := _s()
	t2.store_tier = 3
	_climb(t2, 2)
	var r2 := ComboRules.score(t2, "good", "1")
	assert_eq(r2.pesos, int(roundf(3.0 * float(StoreTiers.tier(t2).price))), "scaled by the tier's price")


func test_tag_team_inside_and_outside_twelve_seconds() -> void:
	var s := _s()
	ComboRules.score(s, "good", "1")
	s.clock = 11.0 / DAY
	var tag := ComboRules.score(s, "good", "2")
	assert_true(tag.tag, "the other player within 12 s")
	assert_eq(tag.n, 3, "+1 and +1 more")
	var late := _s()
	ComboRules.score(late, "good", "1")
	late.clock = 13.0 / DAY
	assert_true(not ComboRules.score(late, "good", "2").tag, "13 s is too late")
	var same := _s()
	ComboRules.score(same, "good", "1")
	same.clock = 1.0 / DAY
	assert_true(not ComboRules.score(same, "good", "1").tag, "the same seat")
	var nobody := _s()
	ComboRules.score(nobody, "good", "")
	nobody.clock = 1.0 / DAY
	assert_true(not ComboRules.score(nobody, "good", "2").tag, "an aswang shooed by nobody is never a tag team")


func test_a_mistake_breaks_the_streak_and_nothing_else_does() -> void:
	var s := _s()
	_climb(s, 7)
	var res := ComboRules.score(s, "bad", "1")
	assert_eq(res.broke, 7)
	assert_eq(res.n, 0)
	assert_eq(ComboRules.score(s, "bad", "1"), {}, "nothing left to break")


func test_halving_rounds_down() -> void:
	var s := _s()
	_climb(s, 7)
	assert_eq(ComboRules.halve(s).n, 3)
	var one := _s()
	_climb(one, 1)
	assert_eq(ComboRules.halve(one).n, 0)
	assert_eq(ComboRules.halve(one), {}, "at zero nothing happens")


func test_eight_fast_sales_start_the_fever_which_pays_triple_and_protects() -> void:
	var s := _s()
	var started := {}
	for i in 8:
		started = ComboRules.score(s, "fast", "1")
	assert_true(started.fever, "the eighth pip starts it")
	assert_true(ComboRules.fever(s))
	assert_eq(started.pesos, 6, "the sale that starts it is paid at the normal rate (x3: 6)")
	var paid := ComboRules.score(s, "good", "1")
	assert_eq(paid.pesos, 18, "tripled in fever: 6 x 3")
	assert_eq(ComboRules.score(s, "bad", "1"), {}, "a mistake does not break it")
	assert_eq(ComboRules.halve(s), {}, "nor does an angry leaver")
	var low := _s()
	low.combo = {"day": 1, "n": 0, "best": 0, "pips": 0, "last_seat": "", "last_clock": -1.0, "fever_until": 0.5}
	assert_eq(ComboRules.score(low, "good", "1").pesos, 3, "at least 3 in fever")
	s.clock = s.combo.fever_until + 0.001
	assert_true(not ComboRules.fever(s), "it ends on time")
	assert_eq(int(s.combo.pips), 0, "the bar starts again")


func test_tag_team_fills_pips_and_a_full_bar_starts_it_on_the_next_sale() -> void:
	var s := _s()
	ComboRules.fill_bar(s)
	assert_true(not ComboRules.fever(s))
	assert_true(ComboRules.score(s, "good", "1").fever, "the next good sale starts it")
	var t := _s()
	ComboRules.score(t, "good", "1")
	t.clock = 0.001
	ComboRules.score(t, "good", "2")
	assert_eq(int(t.combo.pips), 1, "a tag team is one pip")


func test_a_new_day_resets_the_line_and_keeps_the_bar() -> void:
	var s := _s()
	_climb(s, 5)
	ComboRules.fill_bar(s)
	s.day = 2
	var c := ComboRules.state(s)
	assert_eq(int(c.n), 0)
	assert_eq(int(c.pips), ComboRules.FEVER_PIPS, "a gift's full bar is still there in the morning")
	assert_eq(int(c.best), 5)


func test_the_combo_is_part_of_dayfun_and_players_only() -> void:
	var s := _s()
	assert_eq(DayFun.on_result(s, "cash", {"result": "ok"}, 1)[0][0], "combo_step")
	assert_eq(DayFun.on_result(s, "cash", {"result": "tindera"}, 1), [])
	assert_eq(DayFun.on_result(s, "cash", {"result": "ok"}, 0), [], "no peer, no combo")
	s.phase = "night"
	assert_eq(DayFun.on_result(s, "cash", {"result": "ok"}, 1), [])
	s.phase = "day"
	for i in 6:
		DayFun.on_result(s, "utang", {"result": "listed"}, 1)
	var ev := DayFun.on_tick_event(s, "angry")
	assert_eq(ev[0][0], "combo_break")
	assert_eq(ev[0][1].n, 3)
	assert_eq(DayFun.on_tick_event(s, "closed"), [])
