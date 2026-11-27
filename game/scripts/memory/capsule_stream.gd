class_name CapsuleStream
extends RefCounted
## The host's send of the memory capsule to one partner, a piece at a time, paced at the rate the caller passes
## (LinkGovernor.bulk_rate: it climbs only while the link has no queue, and is 0 while the game is backing off)
## and never more than `window` pieces on the way.
## History: all 35 MB at once (587 reliable 60 KB messages) sat ahead of the join and every message after it;
## then a fixed pace (320 KB/s) still overfilled a Tailscale relay slower than that; then one 8 KB piece per
## ask kept a piece queued ahead of the game the whole session, and over a throttled relay the capsule never
## finished in 4 minutes while the game lagged (user tests 2026-11-27). Now it is a scavenger: it takes only
## the capacity the game leaves, and pauses when the game needs the link.
## The capsule carries a hash, so a partner who already has this capsule skips it and one who dropped resumes.
## The partner asks for piece `next` after each piece lands: that ask is also the acknowledgement.

const DELAY := 4.0     # seconds after the join before "begin": the join's own messages go first
const PIECE := 4096    # bytes per piece: at 400 kbit/s one piece is 80 ms of queue, under LinkGovernor.QUEUE_HIGH
## Pieces sent and not yet acknowledged, at most (a cap under the pacing): what a sudden drop in the link's
## speed finds already queued is at most this much (24 KB: ~0.4 s at 500 kbit/s).
const MAX_IN_FLIGHT := 6

var _raw := 0
var _hash := ""
var _parts: Array = []
var _wait := DELAY
var _began := false
var _acked := -1       # the partner has every piece below this; -1 until its first ask
var _sent := 0         # the next piece to send
var _credit := 0.0     # paced sending: pieces earned and not sent yet (at most 1, so an idle spell is no burst)
var _done := false


## `parts` is CapsuleRules.chunks(blob, PIECE); `hash` is CapsuleRules.blob_hash(blob).
func _init(raw: int, parts: Array, hash: String) -> void:
	_raw = raw
	_parts = parts
	_hash = hash


## Advance by `delta` seconds, sending at most `rate` pieces a second (INF: as soon as the window allows) with
## at most `window` on the way. Returns what to send now, at most one message: [] (nothing),
## ["begin", raw, count, hash] or ["chunk", index, data].
func step(delta: float, rate := INF, window := 1) -> Array:
	if _done:
		return []
	if not _began:
		_wait -= delta
		if _wait > 0.0:
			return []
		_began = true
		return ["begin", _raw, _parts.size(), _hash]
	if _acked < 0 or _sent >= _parts.size():
		return []
	var paced := is_finite(rate)
	if paced:
		_credit = minf(1.0, _credit + maxf(rate, 0.0) * delta)
	if _sent >= _acked + window or (paced and _credit < 1.0):
		return []
	if paced:
		_credit -= 1.0
	var i := _sent
	_sent += 1
	return ["chunk", i, _parts[i]]


## The partner has every piece below `next` and asks for that one; `next` >= the count means it has them all.
## Before "begin" went out nothing was asked for, so an early or forged ask is ignored.
func ask(next: int) -> void:
	if not _began or _done:
		return
	if next >= _parts.size():
		_done = true
		return
	_acked = maxi(_acked, maxi(next, 0))
	_sent = maxi(_sent, _acked)   # a partner who resumed already has the pieces before it


## The partner has the whole capsule (or said so): nothing more to send.
func done() -> bool:
	return _done
