class_name MemInput
extends RefCounted
## A player's keys in a memory scene, sent only when they change and never lost.
## User test 2026-11-27 (online): the partner's pen spin (Q/E on the beat) was laggy and hard to time. Her game
## sent its keys every frame, unreliably (~100 packets a second over the relay, which jammed it), and the host
## kept only the newest packet, so her one-frame press was often overwritten before the host read it.
## Now: the held keys go (reliably) when they change, and every press is also a tap the host latches for one
## tick, with the scene time the player saw (`at`) and the scene part (`step`), so the host can judge the press
## where she saw the ring (MemoryRules.press_time) and drop one meant for a part that is over.

const KEYS := ["w", "a", "d", "f", "q", "e"]

var held := {}       # this frame's held keys, as last computed
var taps := {}       # this frame's new presses: key -> [at, step]
var _was := {}
var _sent := {}
var _sent_once := false


## This frame's keys. `pressed`: {key: bool} for every key held down now. `tap_only`: keys that only ever act as
## presses (chapter 1's Q/E: holding one is not a beat each time). Returns the packet to send ({held, taps}),
## or {} when nothing changed since the last one.
func update(pressed: Dictionary, tap_only: Array, at: float, step: String) -> Dictionary:
	held = {}
	taps = {}
	for k in KEYS:
		var down := bool(pressed.get(k, false))
		if down and not bool(_was.get(k, false)):
			taps[k] = [at, step]
		_was[k] = down
		held[k] = down and not tap_only.has(k)
	if _sent_once and held == _sent and taps.is_empty():
		return {}
	_sent_once = true
	_sent = held.duplicate()
	return {"held": held.duplicate(), "taps": taps.duplicate()}


## A new scene: the next update sends at once (it claims the role on the host).
func reset() -> void:
	_was.clear()
	_sent.clear()
	_sent_once = false
	held = {}
	taps = {}


## Which part of the scene `m` is in (chapter 1's step, a later chapter's beat): a tap belongs to one.
static func step_key(m: Dictionary) -> String:
	return "%s:%d" % [str(m.get("step", "")), int(m.get("beat", 0))]


## Host, fail closed: only known keys, held as bools, taps as [time, step]. Returns {held, taps} or {}.
static func clean(held_in, taps_in) -> Dictionary:
	if not (held_in is Dictionary) or not (taps_in is Dictionary):
		return {}
	var h := {}
	var t := {}
	for k in held_in:
		if not KEYS.has(k) or not (held_in[k] is bool):
			return {}
		h[k] = held_in[k]
	for k in taps_in:
		var v = taps_in[k]
		if not KEYS.has(k) or not (v is Array) or v.size() != 2 or not (v[0] is float or v[0] is int) or not (v[1] is String):
			return {}
		t[k] = [float(v[0]), v[1]]
	return {"held": h, "taps": t}


## One tick's inputs for a role: its held keys, plus each tap for the scene part now (`step`) as a press this
## tick with its time as "<key>_at" (and "<key>_tap" when it is not also held). Taps for another part are dropped.
static func merge(held_keys: Dictionary, waiting_taps: Dictionary, step: String) -> Dictionary:
	var out := {}
	for k in KEYS:
		out[k] = bool(held_keys.get(k, false))
	for k in waiting_taps:
		var v: Array = waiting_taps[k]
		if str(v[1]) == step:
			if not out[k]:
				out[k + "_tap"] = true   # pressed only for this tick (MemoryView drops it after the first step)
			out[k] = true
			out[k + "_at"] = float(v[0])
	return out

