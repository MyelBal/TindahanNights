extends TestCase


func test_the_aswang_scare_is_fast() -> void:
	assert_true(StoreRules.scare_to_face() <= 0.45, "its face is at yours in under half a second")
	assert_true(float(StoreRules.SCARE.lunge) <= 0.08, "the lunge itself is a snap")
	assert_true(float(StoreRules.SCARE.hold) >= 0.08, "but its face stays long enough to see")


func _rng(seed_value := 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _day_with_customer(order: Dictionary, pay: String) -> Dictionary:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	var c := {"id": 1, "seed": 0, "name": "Aling Nena", "order": order, "total": StoreRules.order_total(order),
		"pay": pay, "state": "waiting", "patience": 50.0, "max_patience": 50.0, "served_at": 0.0}
	s.queue.append(c)
	return s


func test_new_game_stocks_day_one_products() -> void:
	var s := StoreRules.new_game()
	assert_eq(s.money, 500)
	assert_eq(s.shelf.sardinas, 5)
	assert_eq(s.bodega.sardinas, 8)
	assert_eq(s.shelf.bigas, 0)


func test_order_total() -> void:
	assert_eq(StoreRules.order_total({"sardinas": 2, "kape": 3}), 86)


func test_cash_tendered_covers_total() -> void:
	var r := _rng()
	for i in 200:
		var t := r.randi_range(5, 300)
		assert_true(StoreRules.cash_tendered(t, r) >= t)


func test_take_and_return_item_moves_stock() -> void:
	var s := _day_with_customer({"sardinas": 1}, "cash")
	assert_eq(StoreRules.take_item(s, "sardinas"), "ok")
	assert_eq(s.shelf.sardinas, 4)
	assert_eq(s.tray.sardinas, 1)
	StoreRules.return_item(s, "sardinas")
	assert_eq(s.shelf.sardinas, 5)
	assert_true(not s.tray.has("sardinas"))


func test_empty_shelf_refuses() -> void:
	var s := _day_with_customer({"sardinas": 1}, "cash")
	s.shelf.sardinas = 0
	assert_eq(StoreRules.take_item(s, "sardinas"), "empty")


func test_handover_needs_exact_order() -> void:
	var s := _day_with_customer({"sardinas": 2}, "cash")
	StoreRules.take_item(s, "sardinas")
	assert_eq(StoreRules.handover(s, 1), "wrong")
	StoreRules.take_item(s, "sardinas")
	assert_eq(StoreRules.handover(s, 1), "paying")
	assert_eq(s.cashier, 1)


func test_cash_exact_change_earns_sale() -> void:
	var s := _day_with_customer({"sardinas": 2}, "cash")
	s.queue[0].paid = 100
	StoreRules.take_item(s, "sardinas")
	StoreRules.take_item(s, "sardinas")
	StoreRules.handover(s, 1)
	assert_eq(StoreRules.resolve_cash(s, 30).result, "short")
	var r := StoreRules.resolve_cash(s, 44)
	assert_eq(r.result, "ok")
	assert_eq(s.money, 500 + 56 + int(r.tip))
	assert_true(s.queue.is_empty())


func test_cash_overpaying_change_is_a_loss() -> void:
	var s := _day_with_customer({"kape": 1}, "cash")
	s.queue[0].paid = 20
	StoreRules.take_item(s, "kape")
	StoreRules.handover(s, 1)
	var r := StoreRules.resolve_cash(s, 15)
	assert_eq(r.result, "over")
	assert_eq(s.log.lost_change, 5)


func test_fake_receipt_accepted_is_lost_sale() -> void:
	var s := _day_with_customer({"canton": 2}, "ewallet")
	s.queue[0].receipt = Receipts.make(_rng(), 36, s.date, 1)
	StoreRules.take_item(s, "canton")
	StoreRules.take_item(s, "canton")
	StoreRules.handover(s, 1)
	var r := StoreRules.resolve_ewallet(s, true)
	assert_eq(r.result, "scammed")
	assert_eq(s.money, 500)
	assert_eq(s.log.lost_fake, 36)


func test_fake_receipt_rejected_returns_goods() -> void:
	var s := _day_with_customer({"canton": 1}, "ewallet")
	s.queue[0].receipt = Receipts.make(_rng(), 18, s.date, 2)
	StoreRules.take_item(s, "canton")
	StoreRules.handover(s, 1)
	assert_eq(StoreRules.resolve_ewallet(s, false).result, "caught")
	assert_eq(s.shelf.canton, 5)


func test_real_receipt_wrongly_refused_hurts_reputation() -> void:
	var s := _day_with_customer({"canton": 1}, "ewallet")
	s.queue[0].receipt = Receipts.make(_rng(), 18, s.date, 0)
	StoreRules.take_item(s, "canton")
	StoreRules.handover(s, 1)
	assert_eq(StoreRules.resolve_ewallet(s, false).result, "wrongly_refused")
	assert_eq(s.rep, 44)


func test_every_fake_tell_breaks_legitimacy() -> void:
	var today := {"y": 2026, "m": 12, "d": 1}
	assert_true(Receipts.is_legit(Receipts.make(_rng(5), 100, today, 0), 100, today))
	for seed_value in 60:
		var r := Receipts.make(_rng(seed_value), 100, today, 1)
		assert_true(not Receipts.is_legit(r, 100, today), "tell %s slipped through" % str(r.tells))


func test_utang_is_logged_as_loss() -> void:
	var s := _day_with_customer({"pandesal": 1}, "utang")
	StoreRules.take_item(s, "pandesal")
	StoreRules.handover(s, 1)
	assert_eq(StoreRules.resolve_utang(s, true).result, "listed")
	assert_eq(s.listahan.size(), 1)
	assert_eq(s.log.utang, 30)
	assert_eq(s.money, 500)


func test_restock_moves_bodega_to_shelf() -> void:
	var s := _day_with_customer({}, "cash")
	s.shelf.kape = 2
	assert_eq(StoreRules.stock_shelf(s, 1, "kape"), 0)  # not carrying
	StoreRules.grab_crate(s, 1, "kape")
	assert_eq(StoreRules.stock_shelf(s, 1, "kape"), 6)
	assert_eq(s.shelf.kape, 8)
	assert_eq(s.bodega.kape, 2)


func test_impatient_customer_leaves_angry() -> void:
	var s := _day_with_customer({"kape": 1}, "cash")
	s.spawn_timer = 999.0
	var ev := StoreRules.tick(s, 60.0, _rng())
	assert_true(ev.has("angry"))
	assert_true(s.queue.is_empty())


func test_day_closes_after_clock_and_empty_queue() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	var r := _rng()
	for i in 400:
		StoreRules.tick(s, 1.0, r)
		while not s.queue.is_empty():
			s.queue.remove_at(0)
	assert_eq(s.phase, "summary")


func test_buy_crates_spends_money() -> void:
	var s := StoreRules.new_game()
	assert_true(StoreRules.buy_crates(s, "kape", 2))
	assert_eq(s.money, 500 - 7 * 8 * 2)
	assert_true(not StoreRules.buy_crates(s, "bigas", 1))  # not unlocked yet on day 1


func test_customers_only_order_stocked_products() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	for pid in Catalog.ORDER:
		s.shelf[pid] = 0
		s.bodega[pid] = 0
	s.shelf.kape = 3
	var r := _rng()
	for i in 30:
		var c := StoreRules.make_customer(s, r)
		assert_eq(c.order.keys(), ["kape"])


func test_new_product_line_gets_starter_crate() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	StoreRules.next_day(s)
	assert_eq(s.bodega.itlog, Catalog.CRATE_UNITS)
	assert_eq(s.shelf.itlog, 4)
	assert_eq(s.log.unlocked, ["itlog"])


func test_night_bounty_and_store_damage() -> void:
	var s := StoreRules.new_game()
	StoreRules.night_start(s, 3)
	assert_eq(s.phase, "night")
	assert_eq(StoreRules.night_kill(s, "brute"), 35)
	assert_eq(s.money, 535)
	assert_eq(StoreRules.night_store_hit(s, 30), false)
	assert_eq(s.store_hp, 230)
	StoreRules.night_end(s)
	assert_eq(s.phase, "dawn")
	assert_eq(s.night.repair, 40)
	assert_eq(s.money, 495)
	assert_eq(s.store_hp, 250)


func test_a_wrecked_dawn_never_takes_more_than_half_the_wallet() -> void:
	var s := StoreRules.new_game()
	s.money = 300
	StoreRules.night_start(s, 3)
	StoreRules.night_store_hit(s, 10000)   # wrecked: the whole store to rebuild
	HouseRules.hit(s, 0, 30)   # a dent, not a fall (a fall costs reputation of its own)
	var bill := StoreRules.store_hp_max(s) * StoreRules.REPAIR_PER_HP + 30 * HouseRules.REPAIR_PER_HP
	StoreRules.night_end(s)
	assert_eq(int(s.money), 150, "half the wallet is kept for stock and towers")
	assert_eq(int(s.night.repair) + int(s.night.house_repair), 150)
	assert_eq(int(s.night.bayanihan), bill - 150, "the barangay covered the rest, and the dawn screen says so")
	assert_eq(int(s.store_hp), StoreRules.store_hp_max(s), "rebuilt all the same")
	assert_eq(int(s.rep), 42, "a wrecked night still costs reputation")


func test_a_small_bill_is_paid_in_full() -> void:
	var s := StoreRules.new_game()
	StoreRules.night_start(s, 3)
	StoreRules.night_store_hit(s, 30)
	StoreRules.night_end(s)
	assert_eq(int(s.night.get("bayanihan", -1)), 0, "nobody chips in for a scratch")


func test_an_empty_wallet_pays_nothing_at_dawn() -> void:
	var s := StoreRules.new_game()
	s.money = 1   # half of 1 is 0
	StoreRules.night_start(s, 3)
	StoreRules.night_store_hit(s, 10000)
	StoreRules.night_end(s)
	assert_eq(int(s.money), 1)


func test_the_damage_tally_never_counts_past_the_store_hp() -> void:
	var s := StoreRules.new_game()
	StoreRules.night_start(s, 3)
	s.store_hp = 10
	assert_eq(StoreRules.night_store_hit(s, 40), true, "the last blow wrecks it")
	assert_eq(int(s.night.damage), 10, "only the 10 HP it had (the dawn screen once said 256 damage on a 250 HP store)")
	assert_eq(int(s.store_hp), 0)


func test_the_barbed_wire_tally_for_the_dawn_screen() -> void:
	var s := StoreRules.new_game()
	StoreRules.night_start(s, 3)
	StoreRules.night_wire(s, 12, false)
	StoreRules.night_wire(s, 7, true)   # the last 7 HP of a creature: only what it took counts
	assert_eq(int(s.night.wire), 19)
	assert_eq(int(s.night.wire_kills), 1)
	StoreRules.night_start(s, 3)
	assert_eq(int(s.night.get("wire", 0)), 0, "a new night starts the tally again")


func test_store_falls_once() -> void:
	var s := StoreRules.new_game()
	StoreRules.night_start(s, 3)
	assert_eq(StoreRules.night_store_hit(s, 600), true)
	assert_eq(StoreRules.night_store_hit(s, 10), false)
	StoreRules.night_end(s)
	assert_eq(s.rep, 42)


func test_sold_out_order_means_saying_sorry() -> void:
	var s := _day_with_customer({"itlog": 3}, "cash")
	s.queue[0].paid = 100
	s.shelf.itlog = 1
	s.bodega.itlog = 0
	StoreRules.take_item(s, "itlog")
	assert_eq(StoreRules.missing(s, s.queue[0]), {"itlog": 2})
	var rep := int(s.rep)
	assert_eq(StoreRules.handover(s, 1), "sorry", "clicking the window says sorry")
	assert_true(s.queue.is_empty(), "they leave")
	assert_eq(int(s.rep), rep - 2, "a stranger is disappointed")
	assert_eq(int(s.shelf.itlog), 1, "the egg went back on the shelf")


func test_suki_understands_sold_out() -> void:
	var s := _day_with_customer({"itlog": 2}, "cash")
	s.queue[0].suki = true
	s.shelf.itlog = 0
	s.bodega.itlog = 0
	var rep := int(s.rep)
	assert_eq(StoreRules.handover(s, 1), "sorry_suki")
	assert_eq(int(s.rep), rep, "no reputation lost")
	assert_eq(int(s.log.sold_out), 1)


func test_wrong_tray_with_stock_is_still_wrong() -> void:
	var s := _day_with_customer({"kape": 2}, "cash")
	s.shelf.kape = 5
	StoreRules.take_item(s, "kape")
	assert_eq(StoreRules.handover(s, 1), "wrong", "stock exists: finish the order instead")


## Quit at night, then Continue: the save made at nightfall opens that night, never a replay of the day.
func test_continue_opens_the_night_a_nightfall_save_was_made_at() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	assert_true(not StoreRules.resumes_at_night(s), "a save made at the day's start opens the day")
	s.phase = "summary"
	assert_true(StoreRules.resumes_at_night(s), "the closing screen's save opens the night")
	StoreRules.night_start(s, 0)
	assert_eq(str(s.phase), "night", "the night opens")
	for phase in ["day", "dawn", "memory", ""]:
		s.phase = phase
		assert_true(not StoreRules.resumes_at_night(s), "%s never opens a night" % phase)
