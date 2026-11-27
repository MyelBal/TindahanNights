extends TestCase
## LinkGovernor: a relay that queues makes the round trip grow; the game backs its send rates off at once and
## comes back slowly, and the capsule only moves while the link is quiet.


## Feeds one round trip a tick (30 a second) from `t0` to `t1`; returns the time it stopped.
func _run(g: LinkGovernor, rtt: float, t0: float, t1: float) -> float:
	var t := t0
	while t < t1:
		g.sample(rtt, t)
		g.step(t)
		t += 1.0 / 30.0
	return t


func test_a_quiet_link_runs_full_rate_and_the_bulk_rate_climbs_gently() -> void:
	var g := LinkGovernor.new()
	_run(g, 0.045, 0.0, 10.0)
	assert_eq(g.level, 0)
	assert_eq(g.tick_rate(), 30)
	assert_almost(g.snap_scale(), 1.0)
	assert_almost(g.bulk_rate(), LinkGovernor.BULK_START + LinkGovernor.BULK_ACCEL * 10.0, 0.5,
		"spare capacity goes to the capsule, a little more each second")
	_run(g, 0.045, 10.0, 100.0)
	assert_almost(g.bulk_rate(), LinkGovernor.BULK_CAP, 0.001, "up to the cap")
	assert_almost(g.base(), 0.045)
	assert_almost(g.queue(), 0.0, 0.001)


func test_a_growing_queue_steps_down_at_once_and_shuts_the_bulk_window() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 10.0)
	t = _run(g, 0.3, t, t + 0.5)
	assert_eq(g.level, 1, "one step at once")
	assert_almost(g.bulk_rate(), 0.0, 0.0001, "the capsule stops")
	assert_true(g.tick_rate() < 30)
	t = _run(g, 0.3, t, t + LinkGovernor.HOLD_SEC * 0.5)
	assert_eq(g.level, 1, "then waits for the queue to drain before the next step")
	t = _run(g, 0.3, t, t + LinkGovernor.HOLD_SEC * 3.0)
	assert_eq(g.level, LinkGovernor.RATES.size() - 1, "still queuing: down to the lowest rate")
	assert_almost(g.snap_scale(), LinkGovernor.SNAP_SCALE[-1])
	_run(g, 0.3, t, t + 5.0)
	assert_eq(g.level, LinkGovernor.RATES.size() - 1, "never below the lowest level")


func test_recovery_is_one_level_per_calm_spell() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 10.0)
	t = _run(g, 0.4, t, t + 5.0)
	assert_eq(g.level, 3)
	t = _run(g, 0.045, t, t + LinkGovernor.RECOVER_SEC * 0.8)
	assert_eq(g.level, 3, "not before the queue stayed low for RECOVER_SEC")
	t = _run(g, 0.045, t, t + LinkGovernor.RECOVER_SEC * 0.5)
	assert_eq(g.level, 2, "one level back")
	t = _run(g, 0.045, t, t + LinkGovernor.RECOVER_SEC * 2.5)
	assert_eq(g.level, 0)
	_run(g, 0.045, t, t + 3.0)
	assert_true(g.bulk_rate() >= LinkGovernor.BULK_START, "the capsule resumes once the game is back to full rate")


func test_a_small_queue_halves_the_bulk_rate_without_slowing_the_game() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 20.0)
	var before := g.bulk_rate()
	t = _run(g, 0.045 + 0.09, t, t + 0.4)   # 90 ms of queue: over BULK_MAX_QUEUE, under QUEUE_HIGH
	assert_eq(g.level, 0, "the game keeps its rate")
	assert_almost(g.bulk_rate(), before * 0.5, 0.5, "one cut at once")
	_run(g, 0.045 + 0.09, t, t + 1.1)
	assert_almost(g.bulk_rate(), before * 0.125, 0.5, "then one cut each BULK_BACKOFF_SEC, not one a tick")


func test_silence_counts_as_a_jam() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 5.0)
	t += LinkGovernor.STALL_SEC + 0.1   # nothing arrives
	assert_true(g.stalled(t))
	assert_true(g.step(t), "a level change is reported")
	assert_eq(g.level, 1)


func test_garbage_samples_are_ignored() -> void:
	var g := LinkGovernor.new()
	for x in [-1.0, 0.0, NAN, INF, LinkGovernor.MAX_RTT + 1.0]:
		g.sample(x, 1.0)
	assert_eq(g.samples, 0)
	assert_eq(g.step(2.0), false, "no samples: nothing to decide")
	assert_eq(g.level, 0)


func test_a_slower_route_becomes_the_new_base() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 10.0)
	var window := LinkGovernor.BASE_BUCKET * LinkGovernor.BASE_BUCKETS
	t = _run(g, 0.2, t, t + window + LinkGovernor.BASE_BUCKET * 2.0)
	assert_almost(g.base(), 0.2, 0.001, "the old minimum ages out of the window")
	_run(g, 0.2, t, t + LinkGovernor.RECOVER_SEC * 5.0)
	assert_eq(g.level, 0, "a steady slower path is not a queue")


func test_a_cut_remembers_a_ceiling_and_the_rate_only_creeps_past_it() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 40.0)
	assert_almost(g.bulk_rate(), LinkGovernor.BULK_CAP, 0.001)
	t = _run(g, 0.4, t, t + 1.0)   # a token-bucket relay ran dry: the queue jumps
	assert_almost(g.bulk_rate(), 0.0, 0.0001)
	t = _run(g, 0.045, t, t + 40.0)   # the game back to full rate, then the capsule climbs again
	assert_eq(g.level, 0)
	var ceiling := LinkGovernor.BULK_CAP * 0.5
	assert_true(g.bulk_rate() <= ceiling + LinkGovernor.BULK_PROBE * 40.0 + 0.01,
		"past half the old rate it only creeps (%.1f/s)" % g.bulk_rate())
	assert_true(g.bulk_rate() >= ceiling * 0.9, "but it does come back to the ceiling")


func test_a_jam_the_capsule_caused_rests_it_longer_each_time() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 10.0)
	assert_true(g.bulk_rate() > 0.0)
	t = _run(g, 0.3, t, t + 0.2)   # jam
	assert_almost(g.bulk_rate(), 0.0, 0.0001)
	var jam1 := t
	t = _run(g, 0.045, t, jam1 + LinkGovernor.BULK_REST_START - 1.0)
	assert_almost(g.bulk_rate(), 0.0, 0.0001, "calm again, but the capsule rests")
	assert_eq(g.level, 0, "the game itself is back to full rate")
	t = _run(g, 0.045, t, jam1 + LinkGovernor.BULK_REST_START + 3.0)
	assert_true(g.bulk_rate() > 0.0, "then it climbs again")
	t = _run(g, 0.3, t, t + 0.2)   # jams again: twice the rest
	var jam2 := t
	t = _run(g, 0.045, t, jam2 + LinkGovernor.BULK_REST_START * 2.0 - 1.0)
	assert_almost(g.bulk_rate(), 0.0, 0.0001, "the second rest is twice as long")
	t = _run(g, 0.045, t, jam2 + LinkGovernor.BULK_REST_START * 2.0 + 3.0)
	assert_true(g.bulk_rate() > 0.0)


func test_the_rest_is_capped_and_resets_after_a_long_calm() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 5.0)
	for i in 6:   # 20, 40, 80, 160, 160, 160
		t = _run(g, 0.3, t, t + 0.2)
		var left := g.bulk_rest_left(t)
		assert_true(left <= LinkGovernor.BULK_REST_MAX + 0.01, "never past the cap (%.0f s)" % left)
		t = _run(g, 0.045, t, t + left + 3.0)
	assert_almost(g.bulk_rest_left(t), 0.0, 0.0001)
	t = _run(g, 0.045, t, t + LinkGovernor.BULK_REST_RESET + 1.0)
	t = _run(g, 0.3, t, t + 0.2)
	assert_almost(g.bulk_rest_left(t), LinkGovernor.BULK_REST_START, 0.5, "a long calm: the next rest is short again")


func test_a_jam_with_no_capsule_running_does_not_rest_it() -> void:
	var g := LinkGovernor.new()
	g.bulk_paused = true
	var t := _run(g, 0.045, 0.0, 5.0)
	t = _run(g, 0.3, t, t + 0.2)
	assert_almost(g.bulk_rest_left(t), 0.0, 0.0001, "the game jammed it, not the capsule")


func test_paused_sends_no_bulk_and_does_not_climb_meanwhile() -> void:
	var g := LinkGovernor.new()
	var t := _run(g, 0.045, 0.0, 3.0)
	var before := g.bulk_rate()
	g.bulk_paused = true
	assert_almost(g.bulk_rate(), 0.0, 0.0001)
	t = _run(g, 0.045, t, t + 30.0)
	assert_true(g.describe().ends_with("(paused)"))
	g.bulk_paused = false
	assert_almost(g.bulk_rate(), before, 0.2, "it picks up where it was, not at a rate it never tested")
