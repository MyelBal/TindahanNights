class_name LinkGovernor
extends RefCounted
## Congestion control for a link that queues instead of dropping (docs/NETCODE.md "Bandwidth"). The user plays
## over Tailscale's DERP relay, which carries the tunnel over TCP and limits each client's throughput: sending
## faster than it forwards never loses a packet, it builds a backlog, and every later message waits behind it
## (user test 2026-11-27: fine for minutes, then the partner lagged further and further, then dropped).
##
## Delay-based, like LEDBAT and BBR: the round trip over the lowest one seen lately is the queue this game
## built. Above QUEUE_HIGH it steps the game's send rates down a level at once; under QUEUE_LOW for RECOVER_SEC
## it steps back up one level. Bulk data (the memory capsule) gets a paced rate that only climbs while the
## queue is nearly empty and halves when it builds, so it uses spare capacity and yields to the game first (a
## scavenger, as LEDBAT is for background downloads). Paced, not a window: a window of pieces sent the moment
## it opened arrived as one burst, and on a 500 kbit/s test link that burst alone was 1-2 s of queue every
## ~20 s. Both machines run one: each one slows what it sends.

## Network ticks a second at each level: the players' moves, and creatures every CREATURE_EVERY ticks.
const RATES: Array[int] = [30, 20, 15, 10]
## Each level's spacing multiplier for the host's state snapshots.
const SNAP_SCALE: Array[float] = [1.0, 1.5, 2.5, 4.0]
const QUEUE_HIGH := 0.12    # s of queue: step down a level
const QUEUE_LOW := 0.05     # s of queue: calm enough to step back up after RECOVER_SEC
const RECOVER_SEC := 4.0
const HOLD_SEC := 1.0       # after a step down, wait this long for the queue to drain before another
const STALL_SEC := 1.0      # no round trip heard for this long: treat the link as jammed
const BASE_BUCKET := 5.0    # the lowest round trip is the minimum over BASE_BUCKETS buckets this long
const BASE_BUCKETS := 6
const SMOOTH := 0.2         # weight of each new sample in the smoothed round trip
## Bulk pieces a second: starts at BULK_START, climbs BULK_ACCEL each second the queue stays under BULK_QUIET
## (the measured round trip carries ~15 ms of frame timing even on an idle link), halves at most once every
## BULK_BACKOFF_SEC while it is over BULK_MAX_QUEUE, and is 0 while the game itself backs off.
const BULK_START := 2.0
const BULK_ACCEL := 2.0
const BULK_QUIET := 0.03
const BULK_MAX_QUEUE := 0.06
const BULK_BACKOFF_SEC := 0.5
const BULK_CAP := 64.0      # 256 KB/s of 4 KB pieces
## A cut remembers half the rate it cut from as a ceiling (TCP's ssthresh): up to it the rate climbs at
## BULK_ACCEL, past it at BULK_PROBE only. A relay with a token bucket lets a burst through at full speed and
## then drops to its sustained rate at once; without the ceiling every refill of the bucket ramped the capsule
## back into the same cliff (~0.5 s of queue every ~35 s on the test link).
const BULK_PROBE := 0.2
const MAX_RTT := 30.0       # a sample above this is garbage (a clock jump), not a round trip
## A jam the capsule helped cause rests it: no bulk for BULK_REST_START s, doubling with each such jam up to
## BULK_REST_MAX, short again after BULK_REST_RESET s without one. User test 2026-11-27 (host log): restarting
## at BULK_START right after each jam jammed the relay again about every 25 s for as long as the capsule ran.
const BULK_REST_START := 20.0
const BULK_REST_MAX := 160.0
const BULK_REST_RESET := 120.0

var level := 0
var srtt := 0.0             # smoothed round trip, seconds (0 before the first sample)
var samples := 0
var _buckets: Array[float] = []   # per-bucket lowest round trip, newest last
var _bucket_start := -INF
var _last_sample_at := -INF
var _hold_until := -INF
var _calm_since := INF
var _bulk := BULK_START
var _bulk_ceiling := BULK_CAP
var _bulk_cutting := false   # inside a cut spell: only its first cut sets the ceiling
var _bulk_cut_at := -INF
var _last_step := NAN
## The game wants the whole link now (night, forest, memory: GameState sets it): no bulk, and no climbing meanwhile.
var bulk_paused := false
var _bulk_rest := BULK_REST_START
var _bulk_rest_until := -INF
var _bulk_jam_at := -INF


## One round trip (seconds), measured at `now` (seconds, monotonic).
func sample(rtt: float, now: float) -> void:
	if not is_finite(rtt) or rtt <= 0.0 or rtt > MAX_RTT:
		return
	samples += 1
	srtt = rtt if samples == 1 else lerpf(srtt, rtt, SMOOTH)
	_last_sample_at = now
	if now - _bucket_start >= BASE_BUCKET or _buckets.is_empty():
		_buckets.append(rtt)
		_bucket_start = now
		if _buckets.size() > BASE_BUCKETS:
			_buckets.pop_front()
	else:
		_buckets[-1] = minf(_buckets[-1], rtt)


## The lowest round trip seen lately (the link's own delay, no queue); INF before any sample.
func base() -> float:
	var b := INF
	for x in _buckets:
		b = minf(b, x)
	return b


## The queue this link holds now, seconds (srtt over the base).
func queue() -> float:
	return maxf(0.0, srtt - base()) if samples > 0 else 0.0


func stalled(now: float) -> bool:
	return samples > 0 and now - _last_sample_at > STALL_SEC


## Decide, once a network tick. Returns true when the level changed (the caller logs it).
func step(now: float) -> bool:
	var dt := clampf(now - _last_step, 0.0, 1.0) if not is_nan(_last_step) else 0.0
	_last_step = now
	if samples == 0:
		return false
	var q := queue()
	var jammed := stalled(now)
	var was := level
	var bulk_was := _bulk
	if q > QUEUE_HIGH or jammed:
		_calm_since = INF
		if now >= _hold_until and level < RATES.size() - 1:
			level += 1
			_hold_until = now + HOLD_SEC
	elif q < QUEUE_LOW:
		if _calm_since == INF:
			_calm_since = now
		elif now - _calm_since >= RECOVER_SEC and level > 0:
			level -= 1
			_calm_since = now
	else:
		_calm_since = INF
	if (level > was or jammed) and bulk_was > 0.0 and not bulk_paused:
		_rest_bulk(now)
	if level > 0 or jammed:
		_cut_bulk(0.0)
	elif q > BULK_MAX_QUEUE:
		if now - _bulk_cut_at >= BULK_BACKOFF_SEC:   # one cut, then a round trip or so to see it work
			_cut_bulk(_bulk * 0.5)
			_bulk_cut_at = now
	elif q < BULK_QUIET and not bulk_paused and now >= _bulk_rest_until:
		_bulk_cutting = false
		var accel := BULK_ACCEL if _bulk < _bulk_ceiling else BULK_PROBE
		_bulk = minf(BULK_CAP, maxf(_bulk, BULK_START) + accel * dt)
	return level != was


func _rest_bulk(now: float) -> void:
	if now - _bulk_jam_at > BULK_REST_RESET:
		_bulk_rest = BULK_REST_START
	_bulk_jam_at = now
	_bulk_rest_until = now + _bulk_rest
	_bulk_rest = minf(_bulk_rest * 2.0, BULK_REST_MAX)


## Seconds the capsule still rests after a jam (0: not resting).
func bulk_rest_left(now: float) -> float:
	return maxf(0.0, _bulk_rest_until - now)


func _cut_bulk(to: float) -> void:
	if not _bulk_cutting and _bulk >= BULK_START:
		_bulk_ceiling = maxf(BULK_START, _bulk * 0.5)
	_bulk_cutting = true
	_bulk = to


func tick_rate() -> int:
	return RATES[level]


func snap_scale() -> float:
	return SNAP_SCALE[level]


## Bulk pieces a second the link can spare now (0: hold them).
func bulk_rate() -> float:
	return 0.0 if bulk_paused else _bulk


## For the log: "rtt 64 ms (base 44, queue 20) tick 30 Hz bulk 12/s".
func describe() -> String:
	var b := base()
	return "rtt %d ms (base %d, queue %d) tick %d Hz bulk %d/s" % [
		roundi(srtt * 1000.0), roundi(b * 1000.0) if is_finite(b) else -1, roundi(queue() * 1000.0),
		tick_rate(), roundi(bulk_rate())] + (" (paused)" if bulk_paused else "")
