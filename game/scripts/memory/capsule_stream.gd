class_name CapsuleStream
extends RefCounted
## The host's send of the memory capsule to one partner, a piece at a time. Sending all of it at once (35 MB in
## 587 pieces) filled the connection's one reliable queue. The join itself (the partner's own player, the
## state) and every message after it then waited minutes behind the photos over the internet. User test
## 2026-11-27: the partner half-joined (no player, no HUD), and the host saw the partner lag and teleport.
## So nothing goes out for DELAY seconds (the join goes first), then one small piece every EVERY seconds: well
## under a home uplink or a Tailscale relay, so moves and state still get through while the photos trickle in.

const DELAY := 4.0     # seconds after the join before the capsule starts
const PIECE := 16000   # bytes per piece: about a dozen ENet fragments, not the 44 of a 60 KB piece in one burst
const EVERY := 0.05    # seconds between pieces: ~320 KB/s, a 35 MB capsule in about two minutes
## A slower link than the pace fills up, and ENet then drops the unreliable moves first (they teleport). Its
## sign is the round trip growing, so the stream holds while the round trip is this far above the best seen.
const BACKOFF_MS := 150.0
## A round trip that stays up this long is the new normal (Tailscale moved from a direct path to a relay), not
## a queue: it becomes the new best, so the stream never stalls for good.
const REBASE_SEC := 5.0

var _raw := 0
var _parts: Array = []
var _next := -1        # -1: "begin" not sent yet; then the index of the next piece
var _wait := DELAY
var _best_rtt := INF
var _held := 0.0       # seconds held in a row for a swollen round trip


## `parts` is CapsuleRules.chunks(blob, PIECE).
func _init(raw: int, parts: Array) -> void:
	_raw = raw
	_parts = parts


## Advance by `delta` seconds; `rtt_ms` is the partner's current round trip (ENet's smoothed one), or < 0 when
## unknown. Returns what to send now, at most one message, so a long frame never bursts:
## [] (nothing yet), ["begin", raw, count] or ["chunk", index, data].
func step(delta: float, rtt_ms := -1.0) -> Array:
	if done():
		return []
	if rtt_ms >= 0.0:
		_best_rtt = minf(_best_rtt, rtt_ms)
		if rtt_ms > _best_rtt + BACKOFF_MS:
			_held += delta
			if _held < REBASE_SEC:
				return []   # congested: hold, and do not bank the waiting time for a burst afterwards
			_best_rtt = rtt_ms
		_held = 0.0
	_wait -= delta
	if _wait > 0.0:
		return []
	_wait = EVERY
	if _next == -1:
		_next = 0
		return ["begin", _raw, _parts.size()]
	_next += 1
	return ["chunk", _next - 1, _parts[_next - 1]]


## Everything has been handed out: "begin" (always, even for an empty capsule), then every piece.
func done() -> bool:
	return _next >= 0 and _next >= _parts.size()
