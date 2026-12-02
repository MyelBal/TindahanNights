extends TestCase
## WindowLines.set_shut: a player shutters their own window and its line moves next door (round 6).


func _store() -> Dictionary:
	var s := StoreRules.new_game()
	s.phase = "day"
	s.store_tier = 2   # Dale: two windows, the host's (0) and the partner's (1)
	s.peers = [1, 2]
	return s


func _c(id: int, patience := 30.0) -> Dictionary:
	return {"id": id, "state": "waiting", "order": {}, "patience": patience, "max_patience": 40.0, "pay": "cash", "total": 0}


func test_a_double_press_toggles_once_sequential() -> void:
	var s := _store()
	assert_eq(WindowLines.set_shut(s, 1, false), "down")
	assert_eq(WindowLines.set_shut(s, 1, false), "stale", "the same press again changes nothing")
	assert_true(WindowLines.is_shut(s, 1))
	assert_eq(WindowLines.set_shut(s, 1, true), "up")
	assert_eq(WindowLines.set_shut(s, 1, true), "stale")
	assert_true(not WindowLines.is_shut(s, 1))


func test_two_requests_from_the_same_view_toggle_once_concurrent() -> void:
	# Both arrive before either answer reaches the client: each carries the state the player saw (open).
	var s := _store()
	var results := [WindowLines.set_shut(s, 1, false), WindowLines.set_shut(s, 1, false)]
	assert_eq(results.count("down"), 1)
	assert_eq(results.count("stale"), 1)
	assert_true(WindowLines.is_shut(s, 1))


func test_the_line_moves_next_door_in_order_with_its_patience() -> void:
	var s := _store()
	s.queue = [_c(1), _c(2), _c(3)]   # a full main line (StoreRules.QUEUE_MAX): still room to line up behind
	WindowLines.line(s, 1).append_array([_c(4, 11.0), _c(5, 22.0), _c(6, 33.0), _c(7)])
	WindowLines.set_shut(s, 1, false)
	assert_eq(s.queue.map(func(c): return c.id), [1, 2, 3, 4, 5, 6], "behind the main line, in order, up to QUEUE_HOLD")
	assert_almost(float(s.queue[3].patience), 11.0)
	assert_true(float(s.queue[3].walk) > 0.0, "they walk over")
	assert_eq(WindowLines.line(s, 1).map(func(c): return c.id), [7], "no room left: the last one waits")


func test_a_customer_being_served_stays_and_an_aswang_keeps_the_main_window() -> void:
	var s := _store()
	var paying := _c(5)
	paying.state = "paying"
	WindowLines.line(s, 1).append_array([paying, _c(6)])
	WindowLines.set_shut(s, 1, false)
	assert_eq(WindowLines.line(s, 1).map(func(c): return c.id), [5])
	var t := _store()
	var aswang := _c(7)
	aswang.disguised = true
	t.queue = [aswang, _c(8)]
	assert_eq(WindowLines.set_shut(t, 0, false), "down")
	assert_true(bool(t.shutter), "the main window's shutter is the aswang's shutter")
	assert_eq(t.queue.map(func(c): return c.id), [7], "the aswang stays (it leaves on its own: StoreRules.tick)")
	assert_eq(WindowLines.line(t, 1).map(func(c): return c.id), [8])


func test_new_customers_skip_a_shut_window_until_it_opens() -> void:
	var s := _store()
	WindowLines.set_shut(s, 1, false)
	assert_eq(WindowLines.pick(s, _c(9)), 0)
	WindowLines.set_shut(s, 1, true)
	WindowLines.set_shut(s, 0, false)
	assert_eq(WindowLines.pick(s, _c(10)), 1, "the host's window shut: next door")
	WindowLines.set_shut(s, 1, false)
	assert_eq(WindowLines.pick(s, _c(11)), 0, "everything shut: the main line, as before")


func test_each_window_serves_behind_its_own_shutter() -> void:
	var s := _store()
	WindowLines.line(s, 1).append(_c(12))
	WindowLines.set_shut(s, 0, false)
	assert_true(WindowLines.as_window(s, 1, func() -> Variant: return StoreRules.handover(s, 2)) != "shutter",
		"the host's shutter does not stop the partner's window")
	WindowLines.set_shut(s, 0, true)
	s.lines["1"] = [_c(13)]
	s.win_shut = {"1": true}
	assert_eq(WindowLines.as_window(s, 1, func() -> Variant: return StoreRules.handover(s, 2)), "shutter")
	assert_true(not bool(s.shutter), "the main window's own state is back after serving at window 1")


func test_every_window_opens_in_the_morning() -> void:
	var s := _store()
	WindowLines.set_shut(s, 0, false)
	WindowLines.set_shut(s, 1, false)
	StoreRules.start_day(s)
	assert_true(not WindowLines.is_shut(s, 0))
	assert_true(not WindowLines.is_shut(s, 1))


# User: "in multiplayer shutter (g) should work on your windows only". The sari-sari store has one window:
# the partner helps at the host's, but it is not theirs, so G must not pull its shutter.
func test_a_partner_without_a_window_of_their_own_has_no_shutter() -> void:
	var s := _store()
	s.store_tier = 1
	assert_eq(WindowLines.own_window(s, 1), 0, "the host's window")
	assert_eq(WindowLines.own_window(s, 2), -1, "the partner only helps at it")
	assert_eq(WindowLines.player_window(s, 2), 0, "they still serve there")


func test_each_player_owns_only_their_own_window() -> void:
	var s := _store()
	assert_eq(WindowLines.own_window(s, 1), 0)
	assert_eq(WindowLines.own_window(s, 2), 1)
	assert_eq(WindowLines.own_window(s, 7), -1, "not a player in this game")
