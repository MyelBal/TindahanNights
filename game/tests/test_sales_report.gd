extends TestCase
## Closing time's sales report and the bulk restock order (user: "how much per item is sold what is the
## demand ... manager ... bulk purchase").


func _day() -> Dictionary:
	var s := StoreRules.new_game()
	s.day = 3
	StoreRules.start_day(s)
	s.money = 5000
	return s


func test_sales_and_demand_are_counted_per_item() -> void:
	var s := _day()
	var avail := StoreRules.in_stock(s)
	var pid: String = avail[0]
	StoreRules._note_demand(s, {pid: 2}, avail)
	StoreRules._note_demand(s, {pid: 1}, avail)
	StoreRules._finish_sale(s, {"order": {pid: 2}, "served_at": s.clock, "patience": 10.0, "max_patience": 10.0,
		"seed": 0, "name": "Aling Nena"})
	var row: Dictionary = StoreRules.sales_report(s).filter(func(r): return r.pid == pid)[0]
	assert_eq(row.sold, 2)
	assert_true(int(row.asked) >= 3, "asked counts every order: %s" % row)
	assert_eq(int(row.missed), int(row.asked) - 2)


func test_an_out_of_stock_product_still_shows_demand() -> void:
	var s := _day()
	var all := Catalog.unlocked(int(s.day), 1)
	var gone: String = all[0]
	s.shelf[gone] = 0
	s.bodega[gone] = 0
	var avail := StoreRules.in_stock(s)
	assert_true(not avail.has(gone))
	for i in all.size():   # one customer per product in turn names each product once
		StoreRules._note_demand(s, {}, avail)
	var row: Dictionary = StoreRules.sales_report(s).filter(func(r): return r.pid == gone)[0]
	assert_eq(row.asked, 1, "wanted once, never on sale")
	assert_eq(row.missed, 1)


func test_the_plan_covers_demand_with_whole_crates() -> void:
	var s := _day()
	var pid: String = StoreRules.orderable(s)[0]
	s.shelf[pid] = 2
	s.bodega[pid] = 0
	s.log.asked = {pid: 20}
	var plan := StoreRules.restock_plan(s)
	# want ceil(20 * 1.2) = 24, have 2: 22 short = 3 crates of 8
	assert_eq(plan.get(pid, 0), 3)
	s.log.asked = {pid: 999}
	assert_eq(StoreRules.restock_plan(s)[pid], StoreRules.MAX_BULK_CRATES, "capped")
	s.log.asked = {}
	assert_true(not StoreRules.restock_plan(s).has(pid), "nobody asked: nothing ordered")


func test_a_bulk_order_buys_everything_once_or_nothing() -> void:
	var s := _day()
	var ps := StoreRules.orderable(s)
	var order := {ps[0]: 2, ps[1]: 1}
	var cost := StoreRules.bulk_cost(s, order)
	assert_eq(cost, StoreRules.crate_cost(s, ps[0], 2) + StoreRules.crate_cost(s, ps[1], 1))
	var b0 := int(s.bodega.get(ps[0], 0))
	assert_eq(StoreRules.bulk_order(s, "o1", order), "ok")
	assert_eq(int(s.money), 5000 - cost)
	assert_eq(int(s.bodega[ps[0]]), b0 + 2 * Catalog.CRATE_UNITS)
	# The same click resent (sequential double fire): nothing charged twice.
	assert_eq(StoreRules.bulk_order(s, "o1", order), "dup")
	assert_eq(int(s.money), 5000 - cost)
	# Fail closed: an unknown product, a negative or fractional count, too many crates: nothing bought.
	for bad in [{"gold_bar": 1}, {ps[0]: -1}, {ps[0]: 1.5}, {ps[0]: StoreRules.MAX_BULK_CRATES + 1}, {7: 1}]:
		var before := int(s.money)
		assert_eq(StoreRules.bulk_order(s, "o-bad-%s" % str(bad), bad), "bad", str(bad))
		assert_eq(int(s.money), before)
	assert_eq(StoreRules.bulk_order(s, "o2", {}), "empty")
	assert_eq(StoreRules.bulk_order(s, "", order), "bad", "no id, no order")
	s.money = 1
	assert_eq(StoreRules.bulk_order(s, "o3", order), "money")
	assert_eq(int(s.money), 1, "short: nothing bought")


func test_two_peers_firing_the_same_order_id_buy_it_once() -> void:
	# The host handles requests one at a time; two arriving together (concurrent double fire) still meet the
	# remembered id on the second.
	var s := _day()
	var order := {StoreRules.orderable(s)[0]: 1}
	var results := [StoreRules.bulk_order(s, "same", order), StoreRules.bulk_order(s, "same", order)]
	assert_eq(results, ["ok", "dup"])
	assert_eq(int(s.money), 5000 - StoreRules.bulk_cost(s, order))


func test_todays_orders_are_kept_for_both_closing_screens() -> void:
	var s := _day()
	var ps := StoreRules.orderable(s)
	var order := {ps[0]: 2, ps[1]: 1}
	var cost := StoreRules.bulk_cost(s, order)
	assert_eq(StoreRules.bulk_order(s, "o1", order, 77), "ok")
	assert_eq(StoreRules.bulk_order(s, "o1", order, 77), "dup")
	assert_eq(StoreRules.bulk_order(s, "o2", {}, 1), "empty")
	var orders: Array = s.log.get("orders", [])
	assert_eq(orders.size(), 1, "only the order that was bought")
	assert_eq(orders[0], {"by": 77, "boxes": 3, "cost": cost})


func test_after_the_partners_order_the_suggestion_drops() -> void:
	var s := _day()
	var pid: String = StoreRules.orderable(s)[0]
	s.log.asked = {pid: 60}
	s.shelf[pid] = 0
	s.bodega[pid] = 0
	var plan := StoreRules.restock_plan(s)
	assert_true(int(plan.get(pid, 0)) > 0, "a short product is suggested")
	assert_eq(StoreRules.bulk_order(s, "her", plan, 2), "ok")
	var again := StoreRules.restock_plan(s)
	assert_eq(int(again.get(pid, 0)), 0, "the stock covers it now: nothing to order twice")
