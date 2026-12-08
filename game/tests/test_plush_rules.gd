extends TestCase
## The Sungkit Machine and Flan's plate: PlushRules, and what RequestRules lets reach it.


func _game(money := 500) -> Dictionary:
	var s := StoreRules.new_game()
	s.money = money
	return s


func _rng(seed_value := 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## The rarity of slot i in the starting five, so a test can aim just inside or outside its window.
func _width(slot: int) -> float:
	return float(PlushRules.WIDTH[PlushRules.FRIENDS[PlushRules.START_LINE[slot]].rarity])


func test_a_save_without_the_key_reads_as_nothing_and_reading_adds_none() -> void:
	var s := _game()
	s.erase("plush")
	assert_eq(PlushRules.found(s), 0)
	assert_eq(PlushRules.plays(s, "host"), 0)
	assert_eq(PlushRules.hearts(s, "guest"), 0)
	assert_eq(PlushRules.fav(s, "host"), "")
	assert_eq(PlushRules.line(s, "host"), PlushRules.START_LINE)
	assert_eq(PlushRules.plate_step(s), 0)
	assert_eq(PlushRules.cost(s, "host"), 0, "the first play of the day is free")
	assert_false_key(s)


func assert_false_key(s: Dictionary) -> void:
	assert_true(not s.has("plush"), "reading must not create the key")


func test_a_double_press_is_one_play_and_one_charge() -> void:
	var s := _game()
	s.plush = {"free": {"host": [int(s.day), 1]}}   # today's free play is spent: every grab costs
	var first := PlushRules.grab(s, "host", 0, 0.0, _rng())
	assert_eq(first.result, "win")
	assert_eq(int(s.money), 500 - PlushRules.PRICE + 0, "charged once")   # keso is new: nothing back
	var again := PlushRules.grab(s, "host", 0, 0.0, _rng())
	assert_eq(again.result, "stale", "the same 'plays seen' is a replay")
	assert_eq(int(s.money), 500 - PlushRules.PRICE, "no second charge")
	assert_eq(PlushRules.plays(s, "host"), 1)


func test_too_little_money_changes_nothing() -> void:
	var s := _game(5)
	s.plush = {"free": {"host": [int(s.day), 1]}}
	var before := var_to_str(s)
	assert_eq(PlushRules.grab(s, "host", 0, 0.0, _rng()).result, "money")
	assert_eq(var_to_str(s), before)


func test_free_first_then_paid_then_free_again_tomorrow() -> void:
	var s := _game()
	assert_eq(PlushRules.cost(s, "host"), 0)
	var r1 := PlushRules.grab(s, "host", 0, 0.23, _rng())   # a miss
	assert_eq(int(r1.cost), 0)
	assert_eq(int(s.money), 500, "free")
	assert_eq(PlushRules.cost(s, "host"), PlushRules.PRICE, "the day's free play is spent")
	var r2 := PlushRules.grab(s, "host", 1, 0.23, _rng())
	assert_eq(int(r2.cost), PlushRules.PRICE)
	assert_eq(int(s.money), 500 - PlushRules.PRICE)
	s.day = int(s.day) + 1
	assert_eq(PlushRules.cost(s, "host"), 0, "a new day gives a free play again")
	assert_eq(PlushRules.cost(s, "guest"), 0, "the other seat's own free play")


func test_flan_gives_a_second_free_play() -> void:
	var s := _game()
	s.plush = {"own": {"flan": 1}}
	assert_eq(PlushRules.free_a_day(s), 2)
	PlushRules.grab(s, "host", 0, 0.23, _rng())
	assert_eq(PlushRules.cost(s, "host"), 0, "one more free play")
	PlushRules.grab(s, "host", 1, 0.23, _rng())
	assert_eq(PlushRules.cost(s, "host"), PlushRules.PRICE)


func test_win_window_near_and_miss() -> void:
	for i in PlushRules.SLOTS.size():
		var c := float(PlushRules.SLOTS[i])
		var w := _width(i)
		var ids := PlushRules.START_LINE
		assert_eq(PlushRules.catch_at(ids, c).result, "win", "slot %d centre" % i)
		assert_eq(PlushRules.catch_at(ids, c + w - 0.005).result, "win", "just inside %d" % i)
		assert_eq(PlushRules.catch_at(ids, c - w + 0.005).result, "win")
		assert_eq(PlushRules.catch_at(ids, c + w + 0.02).result, "near", "just outside %d" % i)
		assert_eq(int(PlushRules.catch_at(ids, c + 0.01).slot), i)
	# Halfway between two slots is far from both: a miss.
	assert_eq(PlushRules.catch_at(PlushRules.START_LINE, 0.23).result, "miss")
	assert_eq(PlushRules.catch_at(PlushRules.START_LINE, 0.57).result, "miss")


func test_two_nears_or_three_misses_make_the_next_grab_sure() -> void:
	var s := _game(9999)
	# near on slot 2 (panpan, common 0.15): 0.15 + 0.03
	assert_eq(PlushRules.grab(s, "host", 0, 0.18, _rng()).result, "near")
	assert_eq(PlushRules.hearts(s, "host"), 2)
	assert_true(not PlushRules.lucky(s, "host"))
	assert_eq(PlushRules.grab(s, "host", 1, 0.18, _rng()).result, "near")
	assert_true(PlushRules.lucky(s, "host"), "two nears")
	var win := PlushRules.grab(s, "host", 2, 0.23, _rng())
	assert_eq(win.result, "win", "lucky grip: any x wins")
	assert_eq(PlushRules.hearts(s, "host"), 0, "a win empties the hearts")

	var t := _game(9999)
	for i in 3:
		assert_eq(PlushRules.grab(t, "host", i, 0.23, _rng()).result, "miss")
	assert_true(PlushRules.lucky(t, "host"), "three misses")
	assert_eq(PlushRules.grab(t, "host", 3, 0.23, _rng()).result, "win")


func test_a_duplicate_gives_ten_back_and_a_miss_keeps_the_five() -> void:
	var s := _game()
	s.plush = {"own": {"panpan": 1}, "free": {"host": [int(s.day), 1]}, "line": {"host": ["keso", "ubi", "panpan", "halo", "bibi"]}}
	var money := int(s.money)
	var r := PlushRules.grab(s, "host", 0, 0.0, _rng())   # slot 2 = panpan, owned
	assert_eq(r.result, "win")
	assert_eq(r["new"], false)
	assert_eq(int(r.back), PlushRules.BACK)
	assert_eq(int(s.money), money - PlushRules.PRICE + PlushRules.BACK)
	assert_eq(PlushRules.count(s, "panpan"), 2)

	var m := _game()
	var five := PlushRules.line(m, "host").duplicate()
	PlushRules.grab(m, "host", 0, 0.23, _rng())
	assert_eq(PlushRules.line(m, "host"), five, "a miss keeps the five")


func test_a_win_deals_five_different_friends_with_a_missing_one() -> void:
	for seed_value in 50:
		var s := _game()
		s.plush = {"own": {"keso": 1, "ubi": 1, "panpan": 1, "halo": 1}}
		var five := PlushRules.deal(s, _rng(seed_value))
		assert_eq(five.size(), 5)
		var seen := {}
		var missing := false
		for id: String in five:
			assert_true(PlushRules.POOL.has(id), "a pool friend: %s" % id)
			assert_true(not seen.has(id), "different (seed %d)" % seed_value)
			seen[id] = true
			missing = missing or not PlushRules.owns(s, id)
		assert_true(missing, "one the player does not have (seed %d)" % seed_value)


func test_one_seat_leaves_the_other_alone() -> void:
	var s := _game()
	PlushRules.grab(s, "host", 0, 0.23, _rng())
	assert_eq(PlushRules.plays(s, "host"), 1)
	assert_eq(PlushRules.plays(s, "guest"), 0)
	assert_eq(PlushRules.hearts(s, "guest"), 0)
	assert_eq(PlushRules.free_left(s, "guest"), 1)
	assert_eq(PlushRules.grab(s, "nobody", 0, 0.0, _rng()).result, "bad", "an unknown seat")
	assert_eq(PlushRules.grab(s, "guest", 0, NAN, _rng()).result, "bad", "not a number")


func test_a_garbage_line_falls_back_and_fav_needs_the_friend() -> void:
	var s := _game()
	s.plush = {"line": {"host": ["keso", "keso", "x", "y"], "guest": ["flan", "keso", "ubi", "halo", "bibi"]}}
	assert_eq(PlushRules.line(s, "host"), PlushRules.START_LINE, "wrong size")
	assert_eq(PlushRules.line(s, "guest"), PlushRules.START_LINE, "flan is not in the machine")
	assert_eq(PlushRules.set_fav(s, "host", "keso"), "none", "not owned")
	assert_eq(PlushRules.fav(s, "host"), "")
	s.plush["own"] = {"keso": 1}
	assert_eq(PlushRules.set_fav(s, "host", "keso"), "ok")
	assert_eq(PlushRules.fav(s, "host"), "keso")
	assert_eq(PlushRules.fav(s, "guest"), "", "the favourite is each player's own")
	assert_eq(PlushRules.set_fav(s, "host", ""), "ok", "put down")
	assert_eq(PlushRules.fav(s, "host"), "")


func test_flan_plate_eggs_nine_pats_and_stale_taps() -> void:
	var s := _game()
	assert_eq(PlushRules.plate(s, 0, "", false), "empty", "no eggs, no ninth")
	assert_eq(PlushRules.plate(s, 0, "kape", false), "empty", "the wrong thing")
	assert_eq(PlushRules.plate_step(s), 0)
	assert_eq(PlushRules.plate(s, 0, "itlog", false), "egg")
	assert_eq(PlushRules.plate(s, 0, "itlog", false), "stale", "a double tap")
	var pats := 0
	while PlushRules.plate_step(s) < PlushRules.PATS:
		assert_eq(PlushRules.plate(s, PlushRules.plate_step(s), "", false), "pat")
		pats += 1
	assert_eq(pats, PlushRules.PATS - 1, "step 1 is the egg, 2..9 are the pats' counter")
	assert_eq(PlushRules.plate(s, PlushRules.PATS, "", false), "flan", "the last pat")
	assert_eq(PlushRules.plate_step(s), PlushRules.HOME)
	assert_true(PlushRules.owns(s, "flan"))
	assert_eq(PlushRules.plate(s, PlushRules.PATS, "", false), "stale")
	for i in 3:
		assert_eq(PlushRules.plate(s, PlushRules.HOME, "", false), "boop", "for ever")


func test_the_ninth_needs_no_eggs() -> void:
	var s := _game()
	assert_eq(PlushRules.plate(s, 0, "", true), "egg")
	var t := _game()
	t.date = {"d": 9}
	assert_true(PlushRules.is_ninth(t, 3))
	assert_true(PlushRules.is_ninth(_game(), 9), "the real calendar")
	assert_true(not PlushRules.is_ninth(_game(), 8))


func test_the_claw_sweeps_in_range_and_passes_every_slot() -> void:
	var hit := {}
	var t := 0.0
	while t <= 3.0:
		var x := PlushRules.sweep_x(t)
		assert_true(x >= -1.0 and x <= 1.0, "in range at %f" % t)
		for i in PlushRules.SLOTS.size():
			if absf(x - float(PlushRules.SLOTS[i])) < 0.05:
				hit[i] = true
		t += 0.01
	assert_eq(hit.size(), PlushRules.SLOTS.size(), "every slot is passed within 3 s")


func test_prompts_name_the_state() -> void:
	var s := _game()
	assert_true(PlushRules.prompt(s, "machine").contains("0/9"))
	assert_true(PlushRules.prompt(s, "plate").contains("empty"))
	assert_eq(PlushRules.prompt(s, "nobody"), "")


func test_requests_the_host_will_not_take() -> void:
	assert_eq(RequestRules.refusal("plush_fav", ["nobody"], "day"), "args")
	assert_eq(RequestRules.refusal("plush_fav", [""], "day"), "")
	assert_eq(RequestRules.refusal("plush_fav", ["flan"], "day"), "")
	assert_eq(RequestRules.refusal("plush_grab", [0, NAN], "day"), "args")
	assert_eq(RequestRules.refusal("plush_grab", [0, 0.0], "night"), "phase", "not in a night fight")
	assert_eq(RequestRules.refusal("plush_grab", [0, 0.0], "dawn"), "")
	assert_eq(RequestRules.refusal("plush_grab", [0, 0.0], "summary"), "")
	assert_eq(RequestRules.refusal("plush_grab", [0], "day"), "args")
	assert_eq(RequestRules.refusal("plush_plate", [0], "dawn"), "phase", "the plate is in the store")
	assert_eq(RequestRules.refusal("plush_plate", [0], "day"), "")
	assert_eq(RequestRules.refusal("plush_boop", ["keso"], "night"), "")


func test_a_gift_moves_a_spare_to_the_partner_once() -> void:
	var s := _game()
	s.plush = {"own": {"keso": 3}, "hearts": {"host": 1, "guest": PlushRules.LUCKY}}
	assert_eq(PlushRules.give(s, "host", 0, "keso", true), "ok")
	assert_eq(PlushRules.count(s, "keso"), 2)
	assert_eq(PlushRules.fav(s, "guest"), "keso")
	assert_eq(PlushRules.hearts(s, "host"), 2)
	assert_eq(PlushRules.hearts(s, "guest"), PlushRules.LUCKY, "capped")
	var after := var_to_str(s)
	assert_eq(PlushRules.give(s, "host", 0, "keso", true), "stale", "a double press is one gift")
	assert_eq(PlushRules.give(s, "host", 1, "keso", true), "day", "once a game day")
	assert_eq(var_to_str(s), after)
	assert_eq(PlushRules.give(s, "guest", 0, "keso", true), "ok", "each seat has its own day")
	s.day = int(s.day) + 1
	s.plush.own.keso = 2
	assert_eq(PlushRules.give(s, "host", 1, "keso", true), "ok", "again tomorrow")


func test_a_gift_is_refused_without_a_partner_a_spare_or_a_known_friend() -> void:
	var s := _game()
	s.plush = {"own": {"keso": 2, "ubi": 1}}   # an old save: no gift counter
	assert_eq(PlushRules.gifts(s, "host"), 0)
	assert_true(not PlushRules.gave_today(s, "host"))
	var before := var_to_str(s)
	assert_eq(PlushRules.give(s, "host", 0, "keso", false), "alone")
	assert_eq(PlushRules.give(s, "host", 0, "ubi", true), "none", "the only one stays")
	assert_eq(PlushRules.give(s, "host", 0, "nobody", true), "none")
	assert_eq(PlushRules.give(s, "host", 0, "", true), "none")
	assert_eq(PlushRules.give(s, "nobody", 0, "keso", true), "bad")
	assert_eq(var_to_str(s), before)
	assert_eq(RequestRules.refusal("plush_give", [0, "keso"], "day"), "")
	assert_eq(RequestRules.refusal("plush_give", [0, "keso"], "night"), "phase")
	assert_eq(RequestRules.refusal("plush_give", ["0", "keso"], "day"), "args")
	assert_eq(RequestRules.refusal("plush_give", [0, "nobody"], "day"), "args")


func test_three_of_a_friend_is_golden_and_flan_on_a_ninth() -> void:
	var s := _game()
	s.date = {"d": 3}
	s.plush = {"own": {"keso": 3, "ubi": 2, "flan": 1}}
	assert_true(PlushRules.golden(s, "keso", 1))
	assert_true(not PlushRules.golden(s, "ubi", 9), "a ninth gilds only Flan")
	assert_true(not PlushRules.golden(s, "flan", 1))
	assert_true(PlushRules.golden(s, "flan", 9), "the real ninth")
	s.date = {"d": 9}
	assert_true(PlushRules.golden(s, "flan", 1), "the game's ninth")
	s.plush = {}
	assert_true(not PlushRules.golden(s, "flan", 9), "not before Flan moves in")


func test_a_golden_toy_wears_gold_and_sparkles() -> void:
	var plain := PlushToy.make("keso", 0.3)
	var gold := PlushToy.make("keso", 0.3, false, true)
	var hidden := PlushToy.make("keso", 0.3, true, true)
	assert_true(not plain.golden and gold.golden and not hidden.golden)
	assert_true(gold.get_node("Body").has_node("Sparkle"))
	assert_true(not plain.get_node("Body").has_node("Sparkle"))
	for t in [plain, gold, hidden]:
		t.free()
