extends TestCase


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	return r


func test_hire_and_wages() -> void:
	var s := StoreRules.new_game()
	assert_eq(StaffRules.hire(s, "tindera"), "ok")
	assert_eq(s.money, 200)
	assert_eq(StaffRules.hire(s, "tindera"), "hired")
	assert_eq(StaffRules.pay_wages(s).size(), 0)
	assert_eq(s.money, 120)
	s.money = 10
	assert_eq(StaffRules.pay_wages(s), ["tindera"])
	assert_eq(s.staff.tindera, false)


func test_tindera_serves_a_waiting_customer() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	s.queue.append({"id": 1, "seed": 0, "name": "Totoy", "order": {"kape": 2}, "total": 20, "pay": "cash",
		"paid": 50, "state": "waiting", "patience": 99.0, "max_patience": 99.0, "served_at": 0.0})
	var r := _rng()
	var ev: Array = []
	for i in 140:
		ev.append_array(StaffRules.tick(s, 0.1, r))
	assert_true(ev.has("staff_served"))
	assert_true(s.queue.is_empty())
	assert_true(s.money >= 520)


func test_restocker_refills_low_shelves() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"restocker": true}
	s.spawn_timer = 999.0
	s.shelf.kape = 0   # empty: he restocks it
	for i in 35:
		StaffRules.tick(s, 0.1, _rng())
	assert_eq(StaffRules.restocker_goal(s).goal, "bodega", "first he walks to the bodega")
	for i in 30:
		StaffRules.tick(s, 0.1, _rng())
	assert_eq(StaffRules.restocker_goal(s), {"goal": "kape", "carry": true}, "then carries a box to the shelf")
	assert_eq(s.shelf.kape, 0, "the shelf is not full before he arrives")
	for i in 30:
		StaffRules.tick(s, 0.1, _rng())
	assert_eq(s.shelf.kape, 8)



func _waiting(s: Dictionary) -> void:
	s.queue.append({"id": 1, "seed": 0, "name": "Totoy", "order": {"kape": 2}, "total": 20, "pay": "cash",
		"paid": 50, "state": "waiting", "patience": 99.0, "max_patience": 99.0, "served_at": 0.0})


func test_tindera_leaves_an_order_alone_while_the_player_picks() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	_waiting(s)
	StoreRules.take_item(s, "kape")  # the player is picking
	var r := _rng()
	for i in 120:
		StaffRules.tick(s, 0.1, r)
	assert_eq(s.queue.size(), 1, "she did not sell it")
	assert_eq(s.tray.kape, 1, "the player's item is untouched")
	assert_true(s.get("tindera_job", {}).is_empty())


func test_tindera_walks_picks_and_blocks_player_handover() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	_waiting(s)
	var r := _rng()
	var goals := {}
	for i in 100:
		StaffRules.tick(s, 0.1, r)
		goals[StaffRules.tindera_goal(s)] = true
		if s.get("tindera_job", {}).size() > 0:
			assert_eq(StoreRules.handover(s, 1), "staff")
	assert_true(goals.has("kape") and goals.has("window"), "she walked to the shelf and the window")
	for i in 60:
		StaffRules.tick(s, 0.1, r)
	assert_true(s.queue.is_empty(), "served in the end")


func test_tindera_gives_back_items_if_the_customer_leaves() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	_waiting(s)
	var before := int(s.shelf.kape)
	var r := _rng()
	for i in int((StaffRules.SERVE_AFTER + 1.5) / 0.1):   # she is mid-order
		StaffRules.tick(s, 0.1, r)
	s.queue.clear()
	StaffRules.tick(s, 0.1, r)
	assert_eq(int(s.shelf.kape), before)
	assert_true(s.get("tindera_job", {}).is_empty())


func test_store_walkways_connect_and_go_through_the_bodega_door() -> void:
	for k in StoreNav.NODES:
		var p := StoreNav.path(StoreNav.NODES.counter, StoreNav.NODES[k])
		assert_true(p.size() >= 2, "counter reaches " + k)
	var to_bodega := StoreNav.path(StoreNav.NODES.counter, StoreNav.NODES.bodega)
	assert_true(to_bodega.has(StoreNav.NODES.bodega_door), "through the bodega door, not the partition")
	assert_eq(StoreNav.nearest(Vector3(-3.2, 0, -10.0)), "left_back")



func _aswang_at_window(s: Dictionary) -> void:
	s.queue.append({"id": 9, "seed": 0, "name": "Manong", "order": {"kape": 1}, "total": 10, "pay": "cash",
		"paid": 10, "state": "waiting", "patience": 99.0, "max_patience": 99.0, "served_at": 0.0, "disguised": true})


func test_tindera_gets_better_at_spotting_aswang() -> void:
	assert_true(StaffRules.spot_chance(0) < StaffRules.spot_chance(2))
	assert_eq(StaffRules.spot_chance(10), 1.0)


func test_tindera_warns_of_an_aswang_but_never_touches_my_shutter() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.tindera_on = false   # I serve the window myself
	s.spawn_timer = 999.0
	s.tindera_seen = 5   # she knows the signs by now
	_aswang_at_window(s)
	var r := _rng()
	var ev: Array = []
	for i in 30:
		ev.append_array(StaffRules.tick(s, 0.1, r))
	assert_true(ev.has("staff_spotted"), "she spotted it and warned me")
	assert_true(not bool(s.get("shutter", false)), "the window is mine: she leaves the shutter alone")
	assert_true(not s.queue[0].get("claimed", false), "she never serves it")
	s.shutter = true
	s.tindera_shut = true   # a shutter she lowered before I took the window back
	ev = StaffRules.tick(s, 0.1, r)
	assert_true(ev.has("staff_open") and not bool(s.shutter), "my window: she puts her shutter back up")


func test_tindera_shutters_her_own_window_and_opens_it_after() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}   # on, no window of her own: the main window is hers
	s.spawn_timer = 999.0
	s.tindera_seen = 5
	_aswang_at_window(s)
	var r := _rng()
	var ev: Array = []
	for i in 30:
		ev.append_array(StaffRules.tick(s, 0.1, r))
	assert_true(ev.has("staff_shut") and bool(s.shutter), "her window: she rolled the shutter down herself")
	assert_true(not ev.has("staff_spotted"), "no warning to me: she handled it")
	ev = StaffRules.tick(s, 0.1, r)
	assert_true(bool(s.shutter) and not ev.has("staff_open"), "down while the aswang is still there")
	var left: Array = []
	for i in 60:   # the aswang gives up behind the shutter (StoreRules.SHUTTER_LEAVE_SEC)
		left.append_array(StoreRules.tick(s, 0.1, r))
		ev.append_array(StaffRules.tick(s, 0.1, r))
	assert_true(left.has("aswang_left"), "it gave up and left")
	assert_true(ev.has("staff_open") and not bool(s.shutter), "and she opened the window again")
	ev = StaffRules.tick(s, 0.1, r)
	assert_true(not ev.has("staff_open"), "opened once, not every frame")


func test_tindera_looks_once_per_aswang() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	_aswang_at_window(s)
	var r := _rng()
	for i in 100:
		StaffRules.tick(s, 0.1, r)
	assert_eq(int(s.tindera_seen), 1, "one look, one lesson")



func test_restocker_leaves_a_shelf_alone_while_it_still_covers_the_orders() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.spawn_timer = 999.0
	for pid in s.shelf:
		s.shelf[pid] = 3
	s.bodega.kape = 10
	assert_eq(StaffRules.restock_pick(s), "", "low but not empty, nobody needs more: leave it")
	_waiting(s)   # Totoy wants 2 kape; 3 on the shelf is enough
	assert_eq(StaffRules.restock_pick(s), "")
	s.queue[0].order = {"kape": 4}
	assert_eq(StaffRules.restock_pick(s), "kape", "not enough for the order: restock")
	s.queue[0].order = {"kape": 1}
	s.shelf.kape = 0
	assert_eq(StaffRules.restock_pick(s), "kape", "empty: restock")
	s.bodega.kape = 0
	assert_eq(StaffRules.restock_pick(s), "", "nothing left in the bodega")



func test_manager_speeds_up_staff_and_orders_stock() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	assert_eq(StaffRules.speed(s), 1.0)
	s.money = 5000
	assert_eq(StaffRules.hire(s, "manager"), "ok")
	assert_true(StaffRules.speed(s) > 1.0, "staff move faster with a manager")
	for pid in s.bodega:
		s.bodega[pid] = 0
	var before := int(s.money)
	var spent := StaffRules.manager_order(s)
	assert_true(spent > 0 and int(s.money) == before - spent, "she ordered stock")
	assert_true(int(s.money) >= StaffRules.MANAGER_RESERVE, "and kept a reserve")
	s.money = StaffRules.MANAGER_RESERVE + 10
	for pid in s.bodega:
		s.bodega[pid] = 0
	assert_eq(StaffRules.manager_order(s), 0, "never spends the reserve")



func test_pet_spots_are_on_walkways_clear_of_shelves() -> void:
	# The real solid footprints (town_builder._store): left wall shelf, back wall shelf, centre gondola, fridge,
	# glass cabinet, counter.
	var shelves := [Rect2(-4.75, -11.0, 0.5, 5.0), Rect2(-4.25, -11.75, 3.75, 0.5), Rect2(-1.25, -10.0, 1.25, 3.5),
		Rect2(0.0, -11.75, 1.75, 1.0), Rect2(4.0, -9.0, 0.75, 2.5), Rect2(-2.0, -4.75, 4.0, 0.5)]
	for k in StoreNav.NODES:
		var p: Vector3 = StoreNav.NODES[k]
		for r in shelves:
			assert_true(not r.has_point(Vector2(p.x, p.z)), "%s is clear of %s" % [k, r])
	for k in StoreNav.WING_PET_SPOTS:
		assert_true(StoreNav.NODES[k].x < -5.0, k + " is in the wing")
	var to_wing := StoreNav.path(StoreNav.NODES.counter, StoreNav.NODES.wing_aisle_back)
	assert_true(to_wing.has(StoreNav.NODES.wing_door_in) and to_wing.has(StoreNav.NODES.wing_door_out), "through the doorway")
	assert_eq(StoreNav.nearest(Vector3(-7.7, 0, -9.0)), "wing_aisle_mid", "inside the wing, a wing walkway")
	assert_true(not StoreNav.nearest(Vector3(-3.0, 0, -8.0)).begins_with("wing_"), "on the shop floor, a shop walkway")


func test_walkway_segments_never_cut_through_a_shelf() -> void:
	var shelves := [Rect2(-4.75, -11.0, 0.5, 5.0), Rect2(-4.25, -11.75, 3.75, 0.5), Rect2(-1.25, -10.0, 1.25, 3.5),
		Rect2(0.0, -11.75, 1.75, 1.0), Rect2(4.0, -9.0, 0.75, 2.5), Rect2(-2.0, -4.75, 4.0, 0.5),
		Rect2(2.25, -9.6, 0.75, 0.2), Rect2(3.75, -9.6, 1.0, 0.2)]   # and the bodega partition beside its door
	for e in StoreNav.EDGES:
		var a: Vector3 = StoreNav.NODES[e[0]]
		var b: Vector3 = StoreNav.NODES[e[1]]
		for k in 41:
			var q := a.lerp(b, k / 40.0)
			for r in shelves:
				assert_true(not r.grow(0.2).has_point(Vector2(q.x, q.z)), "%s-%s clips %s at %s" % [e[0], e[1], r, q])



func test_tindera_serves_the_first_customer_and_toggles_on_click() -> void:
	var s := StoreRules.new_game()
	s.player_touch = 0.95   # yesterday, late
	StoreRules.start_day(s)
	assert_true(not StaffRules.player_busy(s), "yesterday's touch does not count")
	s.money = 5000
	StaffRules.hire(s, "tindera")
	s.player_touch = 0.9    # even a stale touch from a bigger clock is ignored
	assert_true(not StaffRules.player_busy(s))
	s.queue = [{"id": 1, "state": "waiting", "order": {"kape": 1}, "patience": 99.0, "max_patience": 99.0, "seed": 3, "name": "Aling Test", "pay": "cash", "paid": 999, "total": 10}]
	var rng := RandomNumberGenerator.new()
	for i in 40:
		StaffRules.tick(s, 0.25, rng)
	assert_true(not s.get("tindera_job", {}).is_empty() or s.queue.is_empty() or s.queue[0].state != "waiting", "she took the first customer")
	assert_true(StaffRules.tindera_on(s), "on by default")
	assert_eq(StaffRules.toggle_tindera(s, StaffRules.tindera_on(s)), false, "click: you serve")
	assert_eq(StaffRules.toggle_tindera(s, StaffRules.tindera_on(s)), true, "click again: she serves")


func test_at_one_window_the_tindera_has_it_alone_until_clicked_off() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	assert_true(not StaffRules.serves_main(s), "no tindera hired: the window is the player's")
	s.staff = {"tindera": true}
	assert_true(StaffRules.serves_main(s), "sari-sari, one window: hers")
	StaffRules.toggle_tindera(s, StaffRules.tindera_on(s))
	assert_true(not StaffRules.serves_main(s), "clicked off: the player serves")
	s.store_tier = 2   # Dale: two windows, she gets window 2 of her own (with one player)
	StaffRules.toggle_tindera(s, StaffRules.tindera_on(s))
	assert_true(not StaffRules.serves_main(s), "with a window of her own she does not take the main one")


func test_switching_her_on_puts_the_players_half_picked_tray_back() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	StaffRules.toggle_tindera(s, StaffRules.tindera_on(s))   # off: I pick
	_waiting(s)
	var before := int(s.shelf.kape)
	StoreRules.take_item(s, "kape")
	assert_eq(int(s.shelf.kape), before - 1)
	StaffRules.toggle_tindera(s, StaffRules.tindera_on(s))   # on again: the window is hers, nothing of mine mixed in
	assert_true(s.tray.is_empty())
	assert_eq(int(s.shelf.kape), before)
	var r := _rng()
	for i in 140:
		StaffRules.tick(s, 0.1, r)
	assert_true(s.queue.is_empty(), "she served it from scratch")


func test_switching_her_off_mid_order_gives_her_basket_back() -> void:
	var s := StoreRules.new_game()
	StoreRules.start_day(s)
	s.staff = {"tindera": true}
	s.spawn_timer = 999.0
	_waiting(s)
	var before := int(s.shelf.kape)
	var r := _rng()
	for i in 40:
		StaffRules.tick(s, 0.1, r)
	assert_true(int(s.shelf.kape) < before, "she picked one")
	StaffRules.toggle_tindera(s, StaffRules.tindera_on(s))
	assert_eq(int(s.shelf.kape), before, "back on the shelf")
	assert_true(not bool(s.queue[0].get("claimed", false)), "the order is the player's now")
