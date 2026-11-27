extends TestCase
## NetInterp: the partner drawn on the sender's clock. A steady walk stays steady however unevenly the packets
## arrive (arrival timing made round 3's 30 Hz try jerky), teleports start over, and a gap is bridged briefly.

const SPEED := 3.0   # m/s along x


## Sender at `rate` Hz walking along x from `t0` to `t1`, each packet late by 50 ms plus up to `jitter` (fixed
## pseudo-random); the receiver draws at 60 Hz. Returns the drawn x positions from `t0 + warm` on.
func _walk(n: NetInterp, rate: float, t0: float, t1: float, jitter: float, warm := 0.5) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pending := []   # [arrival, sent]
	var sent := t0
	while sent < t1 + 1.0:
		pending.append([sent + 0.05 + rng.randf() * jitter, sent])
		sent += 1.0 / rate
	pending.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var drawn := []
	var now := t0
	var k := 0
	while now < t1:
		while k < pending.size() and pending[k][0] <= now:
			var s: float = pending[k][1]
			n.push(s, pending[k][0], Vector3(s * SPEED, 0, 0), 0.0, 0.0)
			k += 1
		var p := n.sample(now, 1.0 / 60.0)
		if now >= t0 + warm and p.is_finite():
			drawn.append(p.x)
		now += 1.0 / 60.0
	return drawn


func test_a_steady_walk_is_drawn_at_a_steady_speed_through_jitter() -> void:
	var drawn := _walk(NetInterp.new(), 30.0, 0.0, 6.0, 0.02)
	assert_true(drawn.size() > 300)
	var worst := 0.0
	for i in range(1, drawn.size()):
		var v: float = (drawn[i] - drawn[i - 1]) * 60.0
		worst = maxf(worst, absf(v - SPEED) / SPEED)
	assert_true(worst < 0.15, "speed within 15%% of the walk at every frame (worst %.2f)" % worst)


func test_the_delay_follows_the_send_rate() -> void:
	var fast := NetInterp.new()
	_walk(fast, 30.0, 0.0, 3.0, 0.0)
	var slow := NetInterp.new()
	_walk(slow, 15.0, 0.0, 3.0, 0.0)
	assert_almost(fast.delay, 1.0 / 30.0 + NetInterp.MARGIN, 0.004)
	assert_almost(slow.delay, 1.0 / 15.0 + NetInterp.MARGIN, 0.004)


func test_it_draws_behind_the_newest_state_never_ahead_on_a_steady_link() -> void:
	var n := NetInterp.new()
	var drawn := _walk(n, 30.0, 0.0, 4.0, 0.01)
	# at t = 4 s the sender was at x = 12; we see it about 50 ms trip + the delay behind
	var behind: float = 4.0 * SPEED - drawn[-1]
	assert_true(behind > 0.0, "behind the sender")
	assert_true(behind < SPEED * 0.15, "but less than 150 ms behind (%.3f m)" % behind)


func test_old_and_repeated_states_are_dropped() -> void:
	var n := NetInterp.new()
	assert_true(n.push(1.0, 1.05, Vector3(1, 0, 0), 0.0, 0.0))
	assert_eq(n.push(1.0, 1.06, Vector3(9, 0, 0), 0.0, 0.0), false, "same instant")
	assert_eq(n.push(0.9, 1.07, Vector3(9, 0, 0), 0.0, 0.0), false, "older")
	assert_eq(n.push(1.1, 1.1, Vector3(NAN, 0, 0), 0.0, 0.0), false, "not finite")
	assert_eq(n.size(), 1)


func test_a_teleport_starts_the_path_over_there() -> void:
	var n := NetInterp.new()
	for i in 10:
		n.push(i / 30.0, i / 30.0 + 0.05, Vector3(i * 0.1, 0, 0), 0.0, 0.0)
	n.push(10 / 30.0, 10 / 30.0 + 0.05, Vector3(50, 0, 50), 0.0, 0.0)
	assert_eq(n.size(), 1, "the path before the jump is gone")
	assert_vec_almost(n.sample(1.0, 1.0 / 60.0), Vector3(50, 0, 50))


func test_a_gap_is_bridged_briefly_then_held() -> void:
	var n := NetInterp.new()
	_walk(n, 30.0, 0.0, 2.0, 0.0)
	var last := n.sample(5.0, 3.0)   # the sender went quiet three seconds ago
	var later := n.sample(6.0, 1.0)
	assert_vec_almost(later, last, 0.001, "held, not walking off forever")
	assert_true(last.x <= 3.0 * SPEED + SPEED * NetInterp.EXTRAPOLATE + 0.01)


func test_facing_turns_the_short_way_round() -> void:
	var n := NetInterp.new()
	n.push(0.0, 0.0, Vector3.ZERO, TAU - 0.1, 0.0)
	n.push(0.1, 0.0, Vector3.ZERO, 0.1, 0.4)
	n._at(0.05)   # halfway between the two states
	assert_almost(wrapf(n.yaw, -PI, PI), 0.0, 0.001, "through 0, not through PI")
	assert_almost(n.pitch, 0.2, 0.001)


func test_nothing_arrived_means_no_position() -> void:
	assert_eq(NetInterp.new().sample(1.0, 0.016), Vector3.INF)
