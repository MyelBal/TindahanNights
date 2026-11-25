extends TestCase
## Whole-day economy simulation: a quick, careful player (serves the front customer after SERVE_SEC,
## restocks from the bodega, exact change, catches fakes, refuses utang).

const SERVE_SEC := 8.0
const SPOT_SEC := 3.0


static func simulate_day(s: Dictionary, rng_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	StoreRules.start_day(s)
	var at_front := 0.0
	var guard := 0
	while s.phase == "day" and guard < 2000:
		guard += 1
		StoreRules.tick(s, 1.0, rng)
		var c := StoreRules.front(s)
		if c.is_empty():
			at_front = 0.0
			continue
		at_front += 1.0
		# A careful player shutters an aswang within SPOT_SEC (it jumps out 5-15 s after reaching the window).
		if at_front < (SPOT_SEC if c.get("disguised", false) else SERVE_SEC):
			continue
		at_front = 0.0
		if c.get("disguised", false):
			StoreRules.toggle_shutter(s)
			for i in int(StoreRules.SHUTTER_LEAVE_SEC) + 1:
				StoreRules.tick(s, 1.0, rng)
			StoreRules.toggle_shutter(s)
			continue
		for pid in c.order:
			var need := int(c.order[pid]) - int(s.shelf.get(pid, 0))
			if need > 0:
				var move := mini(need + 4, int(s.bodega.get(pid, 0)))
				s.bodega[pid] = int(s.bodega.get(pid, 0)) - move
				s.shelf[pid] = int(s.shelf.get(pid, 0)) + move
			for i in int(c.order[pid]):
				StoreRules.take_item(s, pid)
		var hand := StoreRules.handover(s, 1)
		if hand == "exact":
			continue
		if hand != "paying":
			StoreRules._return_tray(s)
			if not s.queue.is_empty():
				StoreRules._leave(s, 0, false)
			continue
		match str(c.pay):
			"cash":
				StoreRules.resolve_cash(s, int(c.paid) - int(c.total))
			"ewallet":
				StoreRules.resolve_ewallet(s, Receipts.is_legit(c.receipt, int(c.total), s.date))
			_:
				StoreRules.resolve_utang(s, false)
	return s.log


func _avg_net(days: int) -> int:
	var tot := 0
	for sd in [1, 2, 3, 4, 5]:
		var s := StoreRules.new_game()
		for d in days:
			if d > 0:
				StoreRules.next_day(s)
			simulate_day(s, sd * 10 + d)
		tot += StoreRules.net_today(s)
	return tot / 5


func test_day_one_income_is_modest() -> void:
	var net := _avg_net(1)
	print("ECON avg day-1 net %d" % net)
	assert_true(net >= 400 and net <= 750, "day-1 net %d in 400-750" % net)


func test_later_days_earn_more_than_day_one() -> void:
	var d1 := _avg_net(1)
	var d3 := _avg_net(3)
	print("ECON avg day-3 net %d" % d3)
	assert_true(d3 > d1, "day 3 %d beats day 1 %d" % [d3, d1])


func test_orders_grow_with_the_days() -> void:
	assert_eq(StoreRules.max_lines(1), 1)
	assert_eq(StoreRules.max_lines(2), 2)
	assert_eq(StoreRules.max_lines(9), 3)
