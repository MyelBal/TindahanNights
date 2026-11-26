extends TestCase
## Netcode steps 3-4 (docs/NETCODE.md): prediction bookkeeping and the host's input pace.


func _in(seq: int) -> Array:
	return PlayerInput.pack(seq, seq, Vector2(0, 1), 0.0, 0.0, 0)


func _rec(n: int) -> NetReconcile:
	var r := NetReconcile.new()
	for i in range(1, n + 1):
		r.record(_in(i), 6.0, Vector3(0, 0, 0.1 * i))
	return r


func test_an_ack_drops_the_confirmed_inputs_and_gives_the_prediction() -> void:
	var r := _rec(5)
	assert_vec_almost(r.ack(3), Vector3(0, 0, 0.3))
	assert_eq(r.pending.size(), 2, "4 and 5 still wait for the host")
	assert_eq(PlayerInput.seq_of(r.pending[0][0]), 4)


func test_an_old_or_repeated_ack_changes_nothing() -> void:
	var r := _rec(5)
	r.ack(3)
	assert_true(not r.ack(2).is_finite(), "already confirmed: nothing to compare")
	assert_eq(r.pending.size(), 2)


func test_an_ack_for_an_unrecorded_input_still_clears_up_to_it() -> void:
	var r := NetReconcile.new()
	r.record(_in(2), 6.0, Vector3.ONE)
	r.record(_in(5), 6.0, Vector3.ONE)
	assert_true(not r.ack(4).is_finite(), "input 4 was never recorded (a tick with no movement)")
	assert_eq(r.pending.size(), 1)


func test_the_pending_list_is_bounded() -> void:
	var r := _rec(NetReconcile.MAX_PENDING + 30)
	assert_eq(r.pending.size(), NetReconcile.MAX_PENDING, "a host that never answers cannot grow it without end")
	assert_eq(PlayerInput.seq_of(r.pending[0][0]), 31)


func test_the_verdict_keeps_small_drift_fixes_real_error_and_skips_teleports() -> void:
	assert_eq(NetReconcile.verdict(Vector3(1, 0, 1), Vector3(1.02, 0, 1)), "keep")
	assert_eq(NetReconcile.verdict(Vector3(1, 0, 1), Vector3(1.5, 0, 1)), "fix")
	assert_eq(NetReconcile.verdict(Vector3(1, 0, 1), Vector3(9, 0, 1)), "skip", "a teleport gap: the host follows the owner")
	assert_eq(NetReconcile.verdict(Vector3.INF, Vector3(1, 0, 1)), "skip", "nothing predicted to compare")
	assert_eq(NetReconcile.verdict(Vector3(1, 0, 1), Vector3(NAN, 0, 1)), "skip", "a broken state is never applied")


func test_the_host_runs_one_input_a_tick_and_catches_up_on_a_burst() -> void:
	assert_eq(NetReconcile.take_count(0), 0)
	assert_eq(NetReconcile.take_count(1), 1)
	assert_eq(NetReconcile.take_count(NetReconcile.QUEUE_CALM + 1), 1)
	assert_eq(NetReconcile.take_count(10), 10 - NetReconcile.QUEUE_CALM, "a burst: catch up, keep the jitter buffer")
