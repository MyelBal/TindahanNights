class_name Prof
extends RefCounted
## A tiny CPU profiler for test runs (--prof): code wraps a section in `var t := Prof.begin()` ...
## `Prof.end("label", t)`, and every 3 s one PROF line per label prints the milliseconds it took per physics
## frame and how many calls. Off (one bool check) unless the game was started with --prof.

static var on := OS.get_cmdline_user_args().has("--prof")
static var _ms := {}
static var _calls := {}
static var _frames_at := -1
static var _next := 0


static func begin() -> int:
	return Time.get_ticks_usec() if on else 0


static func end(label: String, t0: int) -> void:
	if not on:
		return
	_ms[label] = float(_ms.get(label, 0.0)) + float(Time.get_ticks_usec() - t0) / 1000.0
	_calls[label] = int(_calls.get(label, 0)) + 1
	var now := Time.get_ticks_msec()
	if _frames_at < 0:
		_frames_at = Engine.get_physics_frames()
		_next = now + 3000
	elif now >= _next:
		var frames := maxi(1, Engine.get_physics_frames() - _frames_at)
		var keys := _ms.keys()
		keys.sort_custom(func(a, b): return float(_ms[a]) > float(_ms[b]))
		for k in keys:
			print("PROF %-22s %6.2f ms/frame  %6d calls/frame" % [k, float(_ms[k]) / frames, int(_calls[k]) / frames])
		print("PROF ---- %d frames, fps %d, nodes %d, process %.1f ms, physics %.1f ms, nav %.1f ms" % [frames,
			Engine.get_frames_per_second(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0])
		_ms.clear()
		_calls.clear()
		_frames_at = Engine.get_physics_frames()
		_next = now + 3000
