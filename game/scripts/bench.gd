class_name Bench
extends Node
## A frame-time bench, so each graphics level can be measured instead of guessed. Add it to the tree, wait for
## `finished`. It skips the first WARMUP seconds (shaders compile and the first frames are slow), then records
## every frame's delta for `seconds`, and once a second the renderer's draw calls, primitives, objects and video
## memory. At the end it prints one BENCH line and appends it to a file, so runs on different machines and levels
## can be put side by side. It never quits the game: the caller decides what happens next.

signal finished(line: String)

## Seconds skipped before recording.
const WARMUP := 2.0

var seconds := 10.0
var label := ""
var out_path := ""

var _t := 0.0
var _deltas := PackedFloat32Array()
var _next_sample := 0.0
var _draws: Array[float] = []
var _prims: Array[float] = []
var _objs: Array[float] = []
var _vram: Array[float] = []
var _gpu: Array[float] = []
var _cpu: Array[float] = []
var _setup: Array[float] = []
var _done := false
var _vp := RID()


func _init(p_seconds := 10.0, p_label := "", p_out_path := "") -> void:
	seconds = p_seconds
	label = p_label
	out_path = p_out_path


## Turns the renderer's own timing on for this window while the bench runs. Test runs are capped at 60 fps, so
## the frame rate alone saturates and hides the cost: GPU and CPU milliseconds per frame still show it.
func _ready() -> void:
	_vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)


func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if _t < WARMUP:
		return
	_deltas.append(delta)
	if _t >= WARMUP + _next_sample:
		_next_sample += 1.0
		_draws.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		_prims.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
		_objs.append(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)))
		_vram.append(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)))
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(_vp))
		_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(_vp))
		_setup.append(RenderingServer.get_frame_setup_time_cpu())
	if _t >= WARMUP + seconds:
		_finish()


func _finish() -> void:
	_done = true
	if _vp.is_valid():
		RenderingServer.viewport_set_measure_render_time(_vp, false)   # measuring costs a little: only while benching
	var s := summarize(_deltas)
	var line := "BENCH %s avg_fps=%.1f p1_low_fps=%.1f max_ms=%.1f draws=%.0f prims=%.0f objs=%.0f vram_mb=%.0f gpu_ms=%.2f cpu_ms=%.2f setup_ms=%.2f" % [
		label, s.avg_fps, s.p1_low_fps, s.max_ms, _mean(_draws), _mean(_prims), _mean(_objs), _mean(_vram) / 1048576.0,
		_mean(_gpu), _mean(_cpu), _mean(_setup)]
	print(line)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
		if f:
			f.seek_end()
			f.store_line(line)
			f.close()
	finished.emit(line)


static func _mean(a: Array[float]) -> float:
	if a.is_empty():
		return 0.0
	var sum := 0.0
	for v in a:
		sum += v
	return sum / a.size()


## avg_fps (frames over total time), p1_low_fps (the frame rate of the 99th-percentile frame time: the slowest
## 1 percent, which is what stutter feels like) and max_ms (the slowest frame). All zero for no frames.
static func summarize(deltas: PackedFloat32Array) -> Dictionary:
	var out := {"avg_fps": 0.0, "p1_low_fps": 0.0, "max_ms": 0.0}
	if deltas.is_empty():
		return out
	var total := 0.0
	for d in deltas:
		total += d
	var sorted := deltas.duplicate()
	sorted.sort()
	var worst: float = sorted[clampi(int(floor(sorted.size() * 0.99)), 0, sorted.size() - 1)]
	out.avg_fps = deltas.size() / total if total > 0.0 else 0.0
	out.p1_low_fps = 1.0 / worst if worst > 0.0 else 0.0
	out.max_ms = float(sorted[sorted.size() - 1]) * 1000.0
	return out
