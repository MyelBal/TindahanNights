extends TestCase
## CapsuleStream: the capsule goes to a joining partner after a pause, then within the window the link allows,
## never more pieces on the way than that (a fixed pace overfilled a slow Tailscale relay; user tests 2026-11-27).


func _parts(n: int) -> Array:
	var out := []
	for i in n:
		out.append(PackedByteArray([i]))
	return out


func _begun(n: int) -> CapsuleStream:
	var st := CapsuleStream.new(99, _parts(n), "h1")
	var m := st.step(CapsuleStream.DELAY + 0.01)
	assert_eq(m, ["begin", 99, n, "h1"])
	return st


func test_nothing_goes_out_while_the_join_settles() -> void:
	var st := CapsuleStream.new(1, _parts(2), "h")
	var t := 0.0
	while t < CapsuleStream.DELAY - 0.1:
		assert_eq(st.step(0.05), [])
		t += 0.05


func test_a_piece_only_when_asked_and_only_once() -> void:
	var st := _begun(3)
	for i in 50:
		assert_eq(st.step(0.1), [], "no piece before the partner asks")
	st.ask(0)
	assert_eq(st.step(0.0), ["chunk", 0, PackedByteArray([0])])
	assert_eq(st.step(1.0), [], "one ask, one piece")
	st.ask(1)
	assert_eq(st.step(0.0)[1], 1)
	st.ask(2)
	assert_eq(st.step(0.0)[1], 2)
	assert_eq(st.done(), false, "not done until the partner says it has them all")
	st.ask(3)
	assert_true(st.done())
	assert_eq(st.step(1.0), [])


func test_a_partner_who_has_it_already_skips_it() -> void:
	var st := _begun(500)
	st.ask(500)
	assert_true(st.done())
	assert_eq(st.step(1.0), [])


func test_a_partner_who_dropped_resumes_where_they_were() -> void:
	var st := _begun(10)
	st.ask(7)
	assert_eq(st.step(0.0)[1], 7)


func test_asks_before_begin_or_out_of_range_are_safe() -> void:
	var st := CapsuleStream.new(1, _parts(3), "h")
	st.ask(1)   # before "begin" went out: ignored
	assert_eq(st.step(CapsuleStream.DELAY + 0.01)[0], "begin")
	assert_eq(st.step(0.0), [], "the early ask did not count")
	st.ask(-5)
	assert_eq(st.step(0.0)[1], 0, "a negative ask is piece 0")
	st.ask(1 << 30)
	assert_true(st.done(), "an ask past the end finishes")


func test_an_empty_capsule_sends_begin_then_waits_for_the_answer() -> void:
	var st := _begun(0)
	assert_eq(st.done(), false)
	st.ask(0)
	assert_true(st.done())


func test_a_window_keeps_that_many_pieces_on_the_way() -> void:
	var st := _begun(10)
	st.ask(0)
	var got := []
	for i in 5:
		var m := st.step(0.0, INF, 3)
		if not m.is_empty():
			got.append(m[1])
	assert_eq(got, [0, 1, 2], "three on the way, no more")
	st.ask(2)   # pieces 0 and 1 landed
	assert_eq(st.step(0.0, INF, 3)[1], 3)
	assert_eq(st.step(0.0, INF, 3)[1], 4)
	assert_eq(st.step(0.0, INF, 3), [])


func test_pieces_go_at_the_paced_rate() -> void:
	var st := _begun(1000)
	st.ask(0)
	var sent := 0
	for f in 144:   # one second at 144 frames, the partner acknowledging at once
		var m := st.step(1.0 / 144.0, 10.0, CapsuleStream.MAX_IN_FLIGHT)
		if not m.is_empty():
			sent += 1
			st.ask(int(m[1]) + 1)
	assert_true(sent >= 9 and sent <= 11, "10 a second, got %d" % sent)


func test_a_zero_rate_holds_and_an_idle_spell_is_no_burst() -> void:
	var st := _begun(100)
	st.ask(0)
	for i in 50:
		assert_eq(st.step(0.1, 0.0, CapsuleStream.MAX_IN_FLIGHT), [], "rate 0: the game needs the link")
	var burst := 0
	for i in 3:
		if not st.step(0.001, 100.0, CapsuleStream.MAX_IN_FLIGHT).is_empty():
			burst += 1
	assert_true(burst <= 1, "five seconds of waiting earn no catch-up burst (%d)" % burst)


func test_a_late_ask_never_moves_the_send_back() -> void:
	var st := _begun(6)
	st.ask(0)
	for i in 4:
		st.step(0.0, INF, 4)
	st.ask(1)   # an ask that crossed the pieces on the way
	assert_eq(st.step(0.0, INF, 4)[1], 4, "piece 4 next, not a resend of 1-3")
