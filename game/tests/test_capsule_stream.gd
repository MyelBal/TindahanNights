extends TestCase
## CapsuleStream: the capsule goes to a joining partner after a pause, then one piece per ask, never ahead of
## what the partner has taken (a fixed pace overfilled a slow Tailscale relay and lagged everything behind it).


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
