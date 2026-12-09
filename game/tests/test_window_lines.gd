extends TestCase


func _store(tier: int) -> Dictionary:
	var s := StoreRules.new_game()
	s.day = 9
	StoreRules.start_day(s)
	s.store_tier = tier
	s.money = 99999
	s.rep = 80
	for pid in s.shelf:
		s.shelf[pid] = 12
	return s


func _customer(id: int, order: Dictionary, pay := "cash") -> Dictionary:
	var total := StoreRules.order_total(order)
	return {"id": id, "seed": id * 7, "name": "Suki %d" % id, "order": order, "total": total, "pay": pay, "paid": total,
		"state": "waiting", "patience": 60.0, "max_patience": 60.0, "walk": 0.0}


func test_extra_windows_open_with_their_tindera_and_the_tier() -> void:
	var s := _store(2)
	assert_true(WindowLines.open(s).is_empty(), "no tindera for window 2 yet")
	assert_eq(StaffRules.hire(s, "tindera3"), "tier", "Dale has only two windows")
	assert_eq(StaffRules.hire(s, "tindera2"), "ok")
	assert_eq(WindowLines.open(s), [1] as Array[int])
	s.store_tier = 5
	StaffRules.hire(s, "tindera3")
	StaffRules.hire(s, "tindera4")
	assert_eq(WindowLines.open(s), [1, 2, 3] as Array[int])
	assert_eq(StaffRules.needs_tier("tindera2"), 2, "Dale: 2 windows")
	assert_eq(StaffRules.needs_tier("tindera4"), 3, "Osev: 4 windows")
	assert_eq(StaffRules.needs_tier("tindera6"), 4, "PureG: 6 windows")
	assert_eq(StaffRules.needs_tier("tindera8"), 5, "SN Save No: 8 windows")
	assert_eq(StaffRules.needs_tier("restocker2"), 4)
	var small := _store(1)
	assert_eq(StaffRules.hire(small, "tindera2"), "tier", "the sari-sari store has one window")


func test_new_customers_join_the_shortest_line_and_an_aswang_the_main_one() -> void:
	var s := _store(5)
	for who in ["tindera2", "tindera3"]:
		StaffRules.hire(s, who)
	s.queue = [_customer(1, {"kape": 1}), _customer(2, {"kape": 1})]
	WindowLines.line(s, 1).append(_customer(3, {"kape": 1}))
	assert_eq(WindowLines.pick(s, {}), 2, "window 3 has nobody")
	WindowLines.line(s, 2).append(_customer(4, {"kape": 1}))
	assert_eq(WindowLines.pick(s, {}), 1, "a tie between windows 2 and 3: the first")
	assert_eq(WindowLines.pick(s, {"disguised": true}), 0, "an aswang goes to the main window")


func test_an_extra_tindera_serves_her_line_alone() -> void:
	var s := _store(3)
	StaffRules.hire(s, "tindera2")
	var before := int(s.money)
	var kape := int(s.shelf.kape)
	WindowLines.line(s, 1).append(_customer(5, {"kape": 2, "sardinas": 1}))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 200:
		StaffRules.tick(s, 0.1, rng)
		StoreRules.tick(s, 0.0, rng)
	assert_eq(WindowLines.total(s), 0, "served and gone")
	assert_eq(int(s.shelf.kape), kape - 2, "she took the goods off the shelf")
	assert_true(int(s.money) >= before + StoreRules.order_total({"kape": 2, "sardinas": 1}), "paid (maybe a tip too)")
	assert_eq(int(s.log.served), 1)
	assert_eq(s.gone[5], true, "a happy goodbye")


func test_waiting_in_an_extra_line_wears_patience_but_being_served_does_not() -> void:
	var s := _store(3)
	StaffRules.hire(s, "tindera2")
	var a := _customer(6, {"kape": 1})
	a.job = {"plan": ["kape"], "got": {}, "t": 0.0, "wait": 0.0}
	var b := _customer(7, {"kape": 1})
	b.patience = 1.0
	WindowLines.line(s, 1).append_array([a, b])
	var ev := WindowLines.patience(s, 3.0, StoreRules.QUEUE_MAX)
	assert_eq(float(a.patience), 60.0, "being served: no patience lost")
	assert_true(ev.has("angry"), "the one behind ran out")
	assert_eq(WindowLines.line(s, 1).size(), 1)


func test_the_day_closes_only_when_every_line_is_empty() -> void:
	var s := _store(3)
	StaffRules.hire(s, "tindera2")
	s.clock = 0.999
	WindowLines.line(s, 1).append(_customer(8, {"kape": 1}))
	var rng := RandomNumberGenerator.new()
	StoreRules.tick(s, 1.0, rng)
	assert_eq(s.phase, "day", "a customer still waits at window 2")
	WindowLines.line(s, 1).clear()
	StoreRules.tick(s, 1.0, rng)
	assert_eq(s.phase, "summary")


func test_two_restockers_fetch_different_products() -> void:
	var s := _store(4)
	StaffRules.hire(s, "restocker")
	assert_eq(StaffRules.hire(s, "restocker2"), "ok")
	for pid in s.shelf:
		s.shelf[pid] = 6
	s.shelf.kape = 0
	s.shelf.sardinas = 0
	s.bodega.kape = 20
	s.bodega.sardinas = 20
	var rng := RandomNumberGenerator.new()
	for i in 40:
		StaffRules.tick(s, 0.1, rng)
	var a := str(s.get("restock_job", {}).get("pid", ""))
	var b := str(s.get("restock_job2", {}).get("pid", ""))
	assert_true(a != "" and b != "" and a != b, "both busy, on different shelves (%s, %s)" % [a, b])


func test_an_aswang_reveal_scares_off_every_line() -> void:
	var s := _store(3)
	StaffRules.hire(s, "tindera2")
	s.queue = [_customer(9, {"kape": 1})]
	WindowLines.line(s, 1).append(_customer(10, {"kape": 1}))
	StoreRules.reveal(s)
	assert_eq(WindowLines.total(s), 0)
	assert_eq(s.gone[10], false)


func test_a_day_off_closes_her_window_and_skips_her_wage() -> void:
	var s := _store(3)
	StaffRules.hire(s, "tindera2")
	StaffRules.hire(s, "tindera3")
	assert_eq(WindowLines.open(s), [1, 2] as Array[int])
	assert_true(StaffRules.set_day_off(s, "tindera2", true))
	assert_eq(WindowLines.open(s), [1] as Array[int], "one window fewer for the day")
	assert_eq(WindowLines.window_of(s, "tindera3"), 1, "the next cashier takes the free window")
	assert_true(not StaffRules.working(s, "tindera2"))
	var before := int(s.money)
	StaffRules.pay_wages(s)
	assert_eq(before - int(s.money), int(StaffRules.STAFF.tindera3.wage), "only the one at work is paid")
	assert_true(not StaffRules.set_day_off(s, "tindera2", false), "back at work")
	assert_eq(WindowLines.open(s), [1, 2] as Array[int])
	assert_true(not StaffRules.set_day_off(s, "tindera5", true), "nobody to send home: not hired")


func test_positions_uniforms_and_skills() -> void:
	assert_eq(StaffRules.position("tindera"), "Cashier")
	assert_eq(StaffRules.position("tindera3"), "Cashier, window 3")
	assert_eq(StaffRules.position("restocker2"), "Restocker")
	assert_eq(StaffRules.position("manager"), "Store Manager")
	assert_true(StaffRules.uniform(1).is_empty(), "the sari-sari store: own clothes")
	assert_eq(StaffRules.uniform(2)[0], Color("8a2c9c"), "Dale purple, its staff color")
	assert_eq(StaffRules.uniform(3)[0], Color("d8352f"), "Osev red")
	assert_true(not StaffRules.look("tindera", 1).get("uniform", false))
	var dale := StaffRules.look("restocker", 2)
	assert_true(dale.uniform)
	assert_eq(dale.shirt, Color("8a2c9c"))
	assert_eq(StaffRules.look("manager", 3).trim, Color("f4f4f4"), "the manager: white collar")
	for who in StaffRules.ORDER:
		assert_true(StaffRules.skills(who).size() >= 2, who + " has skills to show")
		for sk in StaffRules.skills(who):
			assert_true(SkillIcons.KINDS.has(sk[0]), "%s: icon %s exists" % [who, sk[0]])
	assert_eq(StaffRules.skills("restocker")[0][0], "lift", "the restocker lifts boxes")


func test_open_windows_are_the_cashiers_first_then_the_players() -> void:
	var s := _store(3)   # Osev: four windows
	StaffRules.hire(s, "tindera")
	assert_eq(WindowLines.plan(s), {0: "p1"}, "Ate Lorna helps at the main window, never one of her own")
	assert_true(WindowLines.open(s).is_empty(), "the other three stay shut")
	StaffRules.hire(s, "tindera2")
	assert_eq(WindowLines.plan(s), {0: "p1", 1: "tindera2"}, "a second cashier has a window of her own")
	s.peers = [1, 7]
	assert_eq(WindowLines.plan(s), {0: "p1", 1: "tindera2", 2: "p7"}, "the cashier before the partner")
	assert_eq(WindowLines.player_window(s, 7), 2)
	assert_eq(WindowLines.cashier_windows(s), [1] as Array[int])
	var small := _store(1)   # the sari-sari store: one window
	StaffRules.hire(small, "tindera")
	assert_eq(WindowLines.window_of(small, "tindera"), -1, "no window free: she helps at the main one")


func test_a_second_player_serves_their_own_line_and_tray() -> void:
	var s := _store(3)
	s.peers = [1, 7]
	WindowLines.line(s, 1).append(_customer(5, {"kape": 1}))
	s.queue = [_customer(6, {"canton": 1})]
	assert_eq(WindowLines.as_window(s, 1, func() -> Variant: return StoreRules.take_item(s, "kape")), "ok")
	assert_eq(WindowLines.tray(s, 1), {"kape": 1}, "on player 2's tray")
	assert_true(s.tray.is_empty(), "the main tray untouched")
	assert_eq(StoreRules.front(WindowLines.view(s, 7)).id, 5, "player 2 sees their own customer")
	var r: String = WindowLines.as_window(s, 1, func() -> Variant: return StoreRules.handover(s, 7))
	assert_true(r == "paying" or r == "exact", "handed over at window 2: " + r)
	assert_eq(int(s.queue[0].id), 6, "the main line still has its customer")


func test_shelf_markers_show_what_my_customer_still_needs_from_osev() -> void:
	var s := _store(2)
	s.queue = [_customer(3, {"kape": 2, "canton": 1})]
	assert_true(WindowLines.wanted(s, 1).is_empty(), "no markers at Dale")
	s.store_tier = 3
	assert_eq(WindowLines.wanted(s, 1), {"kape": 2, "canton": 1})
	StoreRules.take_item(s, "canton")
	StoreRules.take_item(s, "kape")
	assert_eq(WindowLines.wanted(s, 1), {"kape": 1}, "the canton is on the tray, one kape to go")
	s.peers = [1, 7]
	assert_true(WindowLines.wanted(s, 7).is_empty(), "player 2's window has nobody")
	WindowLines.line(s, 1).append(_customer(4, {"pandesal": 1}))
	assert_eq(WindowLines.wanted(s, 7), {"pandesal": 1}, "player 2 sees their own customer's items")


func test_each_player_controls_only_their_own_window() -> void:
	var s := _store(5)
	s.peers = [1, 7]
	StaffRules.hire(s, "tindera2")
	assert_true(WindowLines.owns(s, 1, 0), "the host serves window 1 (k 0)")
	assert_true(not WindowLines.owns(s, 1, 1), "not the cashier's")
	assert_true(not WindowLines.owns(s, 7, 1), "window 2 is the cashier's: she comes first")
	assert_true(not WindowLines.owns(s, 7, 0))
	assert_true(WindowLines.owns(s, 7, 2), "the second player serves window 3")
	assert_true(not WindowLines.owns(s, 1, 2))
	var small := _store(1)
	small.peers = [1, 7]
	assert_true(WindowLines.owns(small, 7, 0), "one window: a player without their own shares the main one")


func test_red_marker_on_windows_left_waiting_low_on_patience() -> void:
	var s := _store(5)
	s.peers = [1, 7]
	StaffRules.hire(s, "tindera2")
	assert_true(WindowLines.unattended(s).is_empty(), "nobody waiting")
	var c := _customer(1, {"kape": 1})
	s.queue = [c]
	assert_true(WindowLines.unattended(s).is_empty(), "full patience: no marker yet")
	c.patience = 30.0
	assert_eq(WindowLines.unattended(s).keys(), [0], "half patience left at the host's window")
	assert_almost(float(WindowLines.unattended(s)[0]), 0.5, 0.001)
	c.walk = 1.0
	assert_true(WindowLines.unattended(s).is_empty(), "still walking up")
	c.walk = 0.0
	c.state = "paying"
	assert_true(WindowLines.unattended(s).is_empty(), "paying: someone is serving them")
	c.state = "waiting"
	c.claimed = true
	assert_true(WindowLines.unattended(s).is_empty(), "the tindera is fetching their order")
	c.erase("claimed")
	var d := _customer(2, {"kape": 1})
	d.patience = 10.0
	WindowLines.line(s, 1).append(d)
	assert_eq(WindowLines.unattended(s).keys().size(), 2, "the second player's window too")
	var e := _customer(3, {"kape": 1})
	e.patience = 5.0
	e.job = {"plan": ["kape"], "got": {}, "t": 0.0, "wait": 0.0}
	WindowLines.line(s, 2).append(e)
	assert_true(not WindowLines.unattended(s).has(2), "the cashier is on it")
	s.phase = "night"
	assert_true(WindowLines.unattended(s).is_empty(), "only in the day")


func test_each_player_hears_only_their_own_window() -> void:
	var s := _store(2)
	s.peers = [1, 7]
	assert_eq(WindowLines.talk_window(s, 1), 0, "the host hears the main window")
	assert_eq(WindowLines.talk_window(s, 7), 1, "the partner hears theirs")


func test_a_partner_without_a_window_hears_the_shared_main_one() -> void:
	var s := _store(1)
	s.peers = [1, 7]
	assert_eq(WindowLines.talk_window(s, 7), 0)


func test_a_window_the_tindera_serves_stays_quiet() -> void:
	var s := _store(1)
	assert_eq(StaffRules.hire(s, "tindera"), "ok")
	assert_eq(WindowLines.talk_window(s, 1), -1)
	s.tindera_on = false
	assert_eq(WindowLines.talk_window(s, 1), 0, "taken back: the player talks to them again")


## User, 2026-12-09: two windows and two cashiers: the cashiers have both; a partner serves one only after
## clicking her and taking charge, and every morning she has it again.
func test_a_partner_takes_a_cashiers_window_only_by_clicking_her() -> void:
	var s := _store(2)   # Dale: two windows
	s.peers = [1, 7]
	StaffRules.hire(s, "tindera")
	StaffRules.hire(s, "tindera2")
	assert_eq(WindowLines.plan(s), {0: "p1", 1: "tindera2"}, "two cashiers have both windows (Ate Lorna the main one)")
	assert_true(StaffRules.serves_main(s), "Ate Lorna serves the main window")
	assert_eq(WindowLines.own_window(s, 7), -1, "the partner has no window of their own")
	assert_eq(WindowLines.take_charge(s, "tindera2", 1, false), "host", "the host's window is the main one")
	WindowLines.line(s, 1).append(_customer(5, {"kape": 1}))
	var before := int(s.shelf.kape)
	s.shelf.kape = before - 1
	WindowLines.line(s, 1)[0].job = {"plan": [], "got": {"kape": 1}, "t": 0.0, "wait": 0.0}
	assert_eq(WindowLines.take_charge(s, "tindera2", 7, false), "took")
	assert_eq(int(s.shelf.kape), before, "her half-picked order is back on the shelf")
	assert_true(not WindowLines.line(s, 1)[0].has("job"), "the partner starts the order fresh")
	assert_eq(WindowLines.plan(s), {0: "p1", 1: "p7"}, "the partner serves her window")
	assert_eq(WindowLines.take_charge(s, "tindera2", 7, false), "stale", "the same click twice is one change")
	WindowLines.tray(s, 1)["kape"] = 1
	s.shelf.kape = before - 1
	assert_eq(WindowLines.take_charge(s, "tindera2", 7, true), "gave")
	assert_eq(int(s.shelf.kape), before, "the partner's tray goes back on the shelf")
	assert_eq(WindowLines.plan(s), {0: "p1", 1: "tindera2"}, "she serves it again")
	WindowLines.take_charge(s, "tindera2", 7, false)
	StoreRules.start_day(s)
	assert_eq(WindowLines.window_of(s, "tindera2"), 1, "every morning she has her window again")
	assert_eq(WindowLines.take_charge(s, "tindera", 7, false), "none", "Ate Lorna is clicked on her own (toggle_tindera)")


## Clicking Ate Lorna to serve the main window yourself: she opens a free window instead of standing idle; clicked
## back, the main window is hers again and her line walks to another open window.
func test_taking_the_main_window_sends_ate_lorna_to_a_free_one() -> void:
	var s := _store(2)   # Dale: two windows
	StaffRules.hire(s, "tindera")
	assert_eq(WindowLines.plan(s), {0: "p1"}, "she serves the main window with me")
	StaffRules.toggle_tindera(s, true)
	assert_eq(WindowLines.plan(s), {0: "p1", 1: "tindera"}, "I serve the main one, she opens window 2")
	assert_true(not StaffRules.serves_main(s))
	WindowLines.line(s, 1).append(_customer(8, {"kape": 1}))
	StaffRules.toggle_tindera(s, false)
	assert_eq(WindowLines.plan(s), {0: "p1"}, "back at the main window")
	assert_true(WindowLines.line(s, 1).is_empty(), "nobody left waiting at a shut window")
	assert_eq(int(s.queue.back().id), 8, "her customer walked to the main line")

