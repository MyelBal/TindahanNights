extends TestCase
## CapsuleStream: the capsule goes to a joining partner after a pause and then a piece at a time, never all at
## once (35 MB at once blocked the join and every move behind it over the internet).


func _run(st: CapsuleStream, seconds: float, dt := 0.05) -> Array:
	var out := []
	var t := 0.0
	while t < seconds:
		var m := st.step(dt)
		if not m.is_empty():
			out.append(m)
		t += dt
	return out


func test_nothing_goes_out_while_the_join_settles() -> void:
	var st := CapsuleStream.new(100, [PackedByteArray([1]), PackedByteArray([2])])
	assert_eq(_run(st, CapsuleStream.DELAY - 0.2), [])
	assert_eq(st.done(), false)


func test_begin_then_one_piece_at_a_time_in_order() -> void:
	var parts := [PackedByteArray([1]), PackedByteArray([2]), PackedByteArray([3])]
	var st := CapsuleStream.new(7, parts)
	var sent := _run(st, CapsuleStream.DELAY + 1.0)
	assert_eq(sent.size(), 4, "begin + 3 pieces")
	assert_eq(sent[0], ["begin", 7, 3])
	for i in 3:
		assert_eq(sent[i + 1], ["chunk", i, parts[i]])
	assert_true(st.done())
	assert_eq(st.step(1.0), [], "nothing after the last piece")


func test_pieces_are_paced_not_burst() -> void:
	var parts := []
	for i in 100:
		parts.append(PackedByteArray([i]))
	var st := CapsuleStream.new(1, parts)
	# One second after the start: begin + about 1 / EVERY pieces, nowhere near all 100.
	var sent := _run(st, CapsuleStream.DELAY + 1.0)
	var per_second := int(1.0 / CapsuleStream.EVERY)
	assert_true(sent.size() <= per_second + 2, "sent %d in the first second" % sent.size())
	# A single huge step (a hitch) still hands out one message, not a burst.
	assert_eq(st.step(30.0).size(), 3)
	assert_eq(st.done(), false)


func test_holds_while_the_round_trip_is_swollen_then_resumes() -> void:
	var st := CapsuleStream.new(1, [PackedByteArray([1]), PackedByteArray([2]), PackedByteArray([3])])
	assert_eq(st.step(CapsuleStream.DELAY + 0.1, 40.0)[0], "begin", "40 ms is the best seen")
	# The queue backs up: the round trip climbs past best + BACKOFF_MS. Nothing goes out, however long.
	var swollen := 40.0 + CapsuleStream.BACKOFF_MS + 1.0
	for i in 40:
		assert_eq(st.step(0.1, swollen), [], "held at step %d" % i)
	# Drained: one piece per EVERY again, no burst of the held time.
	assert_eq(st.step(CapsuleStream.EVERY, 60.0)[0], "chunk")
	assert_eq(st.step(0.001, 60.0), [], "no banked burst")
	# An unknown round trip (-1) never holds.
	assert_eq(st.step(CapsuleStream.EVERY)[1], 1)


func test_a_round_trip_that_stays_up_becomes_the_new_normal() -> void:
	var parts := []
	for i in 10:
		parts.append(PackedByteArray([i]))
	var st := CapsuleStream.new(1, parts)
	st.step(CapsuleStream.DELAY + 0.1, 20.0)   # begin, over a direct path
	var relay := 20.0 + CapsuleStream.BACKOFF_MS + 100.0   # the path moved to a relay and stays there
	var sent := 0
	var t := 0.0
	while t < CapsuleStream.REBASE_SEC + 2.0:
		if not st.step(0.05, relay).is_empty():
			sent += 1
		t += 0.05
	assert_true(sent > 0, "the stream resumed after REBASE_SEC")


func test_an_empty_capsule_sends_only_begin() -> void:
	var st := CapsuleStream.new(0, [])
	assert_eq(st.done(), false, "begin still owed")
	assert_eq(st.step(CapsuleStream.DELAY + 1.0), ["begin", 0, 0])
	assert_true(st.done())
	assert_eq(st.step(1.0), [])
