class_name MemoryView
extends RefCounted
## Partner side: the memory scene as it is drawn between the host's snapshots.
## User test 2026-11-27 (online): on the partner's screen the pen ring, his walk and the bike moved only when a
## snapshot landed (10 a second, fewer when the relay backed off), so the scene stuttered and her own keys
## answered a round trip later. Now her game runs the same rules locally on a copy of the host's memory state:
## her keys act at once, his come from the host (`held`), and each new snapshot is the new starting point,
## played forward by the one-way delay. The copy never moves to the next scene part on its own (the host does),
## and a correction is faded in over a few frames instead of jumping.

const SMOOTH := 12.0             # 1/s: how fast a correction fades
const MAX_AHEAD := 0.3           # s: the most a snapshot is played forward (half a bad round trip)
const SUB := 1.0 / 60.0          # s: the largest single step of the rules
## Continuous values whose corrections are faded (all others are taken as they are).
const SMOOTHED := ["t", "approach", "gaze", "bike", "wobble", "meter"]
const SNAP := {"t": 0.5, "bike": 3.0}   # a correction larger than this is a jump, not a fade
## A beat landed locally (chapter 1's pen) stays counted this long while the host's snapshots catch up.
const KEEP_HIT := 0.8

var m := {}        # what to draw this frame
var hit := false   # a pen beat landed in this frame's prediction (play its sound now)
var _pred := {}
var _last_host = null
var _offset := {}
var _keep_hit := 0.0


## Advance one frame. `host` is GameState.s.memory (a new Dictionary each snapshot); `inputs` the tick inputs
## ({her: {...}, him: {...}}; taps only this frame); `ahead` the one-way delay; `tick` runs the rules on a
## memory copy: func(mem: Dictionary, dt: float, inputs: Dictionary) -> void. Returns `m`.
func frame(host: Dictionary, dt: float, inputs: Dictionary, ahead: float, tick: Callable) -> Dictionary:
	hit = false
	_keep_hit = maxf(0.0, _keep_hit - dt)
	if not is_same(host, _last_host):
		_last_host = host
		_rebase(host, clampf(ahead, 0.0, MAX_AHEAD), _held(inputs), tick)
	_advance(dt, inputs, tick, true)
	for k in _offset.keys():
		_offset[k] = float(_offset[k]) * exp(-SMOOTH * dt)
	m = _pred.duplicate()
	for k in _offset:
		if m.has(k):
			m[k] = float(m[k]) + float(_offset[k])
	if str(m.get("step", "")) == "pen" and m.has("t"):
		m.pen_ring = fmod(maxf(0.0, float(m.t)), 1.1)   # the ring follows the drawn clock (MemoryRules: fmod(t, 1.1))
	return m


func _rebase(host: Dictionary, ahead: float, held_inputs: Dictionary, tick: Callable) -> void:
	var shown := m
	var before := _pred
	_pred = host.duplicate(true)
	_advance(ahead, held_inputs, tick, false)
	var same := MemInput.step_key(_pred) == MemInput.step_key(before) and not before.is_empty()
	if same and _keep_hit > 0.0 and int(before.get("pen", 0)) > int(_pred.get("pen", 0)):
		_pred.pen = before.pen   # my beat is on its way to the host: do not take it back meanwhile
		_pred.pen_hit_at = before.get("pen_hit_at", -1.0)
	_offset.clear()
	if not same:
		return
	for k in SMOOTHED:
		if shown.has(k) and _pred.has(k):
			var d := float(shown[k]) - float(_pred[k])
			if absf(d) < float(SNAP.get(k, 1.0)):
				_offset[k] = d


## The rules forward by `sec`, in steps of at most SUB, stopping where they would move to the next part.
## Taps act only in the first step (one press, one beat).
func _advance(sec: float, inputs: Dictionary, tick: Callable, feedback: bool) -> void:
	var left := sec
	var inp := inputs
	while left > 0.0001:
		var h := minf(SUB, left)
		left -= h
		var c: Dictionary = _pred.duplicate(true)
		tick.call(c, h, inp)
		if feedback and int(c.get("pen", 0)) > int(_pred.get("pen", 0)):
			hit = true   # also the last beat, which ends the part (that step itself is left to the host)
			_keep_hit = KEEP_HIT
		if MemInput.step_key(c) != MemInput.step_key(_pred) or bool(c.get("done", false)) != bool(_pred.get("done", false)):
			return   # the host moves the scene on
		_pred = c
		inp = _held(inputs)


## The inputs without this frame's taps.
static func _held(inputs: Dictionary) -> Dictionary:
	var out := {}
	for role in inputs:
		var r: Dictionary = (inputs[role] as Dictionary).duplicate()
		for k in MemInput.KEYS:
			r.erase(k + "_at")
			if r.has(k + "_tap"):
				r.erase(k + "_tap")
				r[k] = false
		out[role] = r
	return out


## A new scene: start from the host's next snapshot.
func reset() -> void:
	m = {}
	_pred = {}
	_last_host = null
	_offset.clear()
	_keep_hit = 0.0
