extends TestCase
## EventGate: a host event is handled only once the snapshot carrying its state is applied.


func test_an_event_whose_state_already_landed_goes_at_once() -> void:
	var g := EventGate.new()
	var out := g.arrive("kill", {"by": 2}, 0, 0, 0.0)
	assert_eq(out.size(), 1, "after = 0 needs no snapshot")
	out = g.arrive("result", {}, 5, 5, 0.0)
	assert_eq(out.size(), 1, "snapshot 5 is already applied")
	assert_eq(g.waiting(), 0)


func test_night_start_waits_for_the_night_snapshot() -> void:
	var g := EventGate.new()
	assert_eq(g.arrive("night_start", {"day": 1}, 8, 7, 0.0).size(), 0, "the state for it is not here yet")
	assert_eq(g.release(7, 0.01).size(), 0)
	var out := g.release(8, 0.02)
	assert_eq(out.size(), 1)
	assert_eq(out[0][0], "night_start")
	assert_eq(g.waiting(), 0)


func test_a_lost_snapshot_is_covered_by_a_later_one() -> void:
	var g := EventGate.new()
	g.arrive("memory_end", {}, 20, 19, 0.0)
	assert_eq(g.release(22, 0.3).size(), 1, "snapshot 20 was lost, 22 carries the same state and more")


func test_order_is_kept_even_for_an_event_that_needs_nothing() -> void:
	var g := EventGate.new()
	g.arrive("memory_end", {}, 10, 9, 0.0)
	assert_eq(g.arrive("kill", {}, 0, 9, 0.0).size(), 0, "never ahead of an earlier held event")
	var out := g.release(10, 0.1)
	assert_eq(out.size(), 2)
	assert_eq(out[0][0], "memory_end")
	assert_eq(out[1][0], "kill")


func test_a_stalled_host_never_freezes_the_partner() -> void:
	var g := EventGate.new()
	g.arrive("dawn", {}, 50, 40, 0.0)
	assert_eq(g.release(40, EventGate.HOLD_MAX - 0.1).size(), 0)
	assert_eq(g.release(40, EventGate.HOLD_MAX + 0.1).size(), 1, "handled anyway after HOLD_MAX")


func test_clear_drops_the_old_session() -> void:
	var g := EventGate.new()
	g.arrive("night_start", {}, 3, 1, 0.0)
	g.clear()
	assert_eq(g.release(99, 0.0).size(), 0)
