class_name EventGate
extends RefCounted
## Partner side: holds a host event until the state it belongs to has landed.
## The host sends an event (reliable) before the snapshot that carries the state it changed (unreliable, same
## ENet channel), so a handler that read GameState.s saw the old state: at "night_start" the partner's game
## still said "summary" and set up the day view (user test 2026-11-27: the partner stayed in the store all
## night, could not fight and took no damage; after the memory she was left on the memory camera, a grey
## screen). LOOP.md logged this race twice and each handler was patched; this fixes it for every handler.
## Each event carries `after`: the snapshot number that holds its state (0 = needs none, e.g. a kill counter).
## The gate releases it once a snapshot with that number or later is applied. A lost snapshot costs nothing:
## the next one has a larger number. If none comes for HOLD_MAX seconds the event goes anyway (logged), so a
## stalled host never freezes the partner's screens.

const HOLD_MAX := 2.0

var _held: Array = []   # [name, data, after, since], in arrival order


## An event arrived. Returns the events to handle now, in order ([] while it must wait). `applied` is the
## newest snapshot applied; `now` in seconds.
func arrive(name: String, data: Dictionary, after: int, applied: int, now: float) -> Array:
	if _held.is_empty() and after <= applied:
		return [[name, data]]
	_held.append([name, data, after, now])
	return release(applied, now)


## A snapshot was applied (or time passed): the held events now due, in order. An event never jumps ahead of
## an earlier one still waiting, so they are handled in the order the host sent them.
func release(applied: int, now: float) -> Array:
	var out := []
	while not _held.is_empty():
		var e: Array = _held[0]
		var due: bool = int(e[2]) <= applied
		if not due and now - float(e[3]) < HOLD_MAX:
			break
		if not due:
			push_warning("EventGate: %s waited %.1f s for snapshot %d (have %d), handled anyway" % [e[0], now - float(e[3]), e[2], applied])
		out.append([e[0], e[1]])
		_held.pop_front()
	return out


func waiting() -> int:
	return _held.size()


## A new session: nothing from the old one is handled.
func clear() -> void:
	_held.clear()
