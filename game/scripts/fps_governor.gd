class_name FpsGovernor
extends RefCounted
## A phone that cannot hold 60 frames a second runs flat out at 40-50, uneven, and heats up the longer it plays
## (user: "The longer i played the game on my phone the phone gets burning hot"). When the median frame of the
## last WINDOW_SEC is slower than SLOW_MS, the governor asks for a steady 30 instead; every RETRY_SEC it tries 60
## again (a calmer scene, or a phone that has cooled down). The median, not the mean: one long frame (a scene
## loading) is not a slow phone.
##
## Fed only the frames drawn at the 60 cap: at 30 (the player's choice, an idle menu) there is nothing to judge.

const WINDOW_SEC := 4.0
const SLOW_MS := 20.0    # under 50 frames a second
const RETRY_SEC := 90.0

var steady := false      # true: hold 30
var _frames := PackedFloat32Array()
var _window_t := 0.0
var _steady_t := 0.0


## One frame drawn at the 60 cap, `ms` long (real time, not the engine's smoothed delta).
func feed(ms: float) -> void:
	if steady:
		return
	_frames.append(ms)
	_window_t += ms / 1000.0
	if _window_t < WINDOW_SEC:
		return
	var sorted := _frames.duplicate()
	sorted.sort()
	steady = sorted[sorted.size() / 2] > SLOW_MS
	_frames.clear()
	_window_t = 0.0
	_steady_t = 0.0


## Time passing while it holds 30: after RETRY_SEC it lets 60 be tried again.
func wait(sec: float) -> void:
	if not steady:
		return
	_steady_t += sec
	if _steady_t >= RETRY_SEC:
		steady = false


## A frame that will not be judged (drawn at 30 by choice, or the window was interrupted): the next judgement
## starts from fresh frames.
func reset_window() -> void:
	_frames.clear()
	_window_t = 0.0


## The cap to use when the player allows `cap` (60 or 30).
func cap(allowed: int) -> int:
	return 30 if steady else allowed
