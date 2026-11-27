class_name CapsuleStream
extends RefCounted
## The host's send of the memory capsule to one partner, a piece at a time, each piece only when the partner asks
## for it. History: all 35 MB at once (587 reliable 60 KB messages) sat ahead of the join and every message after
## it; then a fixed pace (320 KB/s) still overfilled a Tailscale relay slower than that, and every message from
## the host waited behind the backlog (user test 2026-11-27: on the partner's side the host lagged, orders and
## pats came late, then she dropped). Asking piece by piece cannot overfill any link: at most one PIECE is ever
## queued ahead of the game's messages (~33 ms on a 2 Mbit/s link), and a fast link still gets it quickly.
## The capsule carries a hash, so a partner who already has this capsule skips it and one who dropped resumes.

const DELAY := 4.0     # seconds after the join before "begin": the join's own messages go first
const PIECE := 8192    # bytes per piece

var _raw := 0
var _hash := ""
var _parts: Array = []
var _wait := DELAY
var _began := false
var _asked := -1       # the piece the partner asked for, not yet sent; -1: none
var _done := false


## `parts` is CapsuleRules.chunks(blob, PIECE); `hash` is CapsuleRules.blob_hash(blob).
func _init(raw: int, parts: Array, hash: String) -> void:
	_raw = raw
	_parts = parts
	_hash = hash


## Advance by `delta` seconds. Returns what to send now, at most one message:
## [] (nothing), ["begin", raw, count, hash] or ["chunk", index, data].
func step(delta: float) -> Array:
	if _done:
		return []
	if not _began:
		_wait -= delta
		if _wait > 0.0:
			return []
		_began = true
		return ["begin", _raw, _parts.size(), _hash]
	if _asked < 0:
		return []
	var i := _asked
	_asked = -1
	return ["chunk", i, _parts[i]]


## The partner has every piece below `next` and asks for that one; `next` >= the count means it has them all.
## Before "begin" went out nothing was asked for, so an early or forged ask is ignored.
func ask(next: int) -> void:
	if not _began or _done:
		return
	if next >= _parts.size():
		_done = true
		_asked = -1
	else:
		_asked = maxi(next, 0)


## The partner has the whole capsule (or said so): nothing more to send.
func done() -> bool:
	return _done
