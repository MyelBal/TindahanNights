class_name FrameLog
extends Node
## --frame-log (any mode, online tests too): every EVERY seconds one FRAME line with the average and worst frame
## time, the script time per frame (process + physics), the main view's render time on the GPU and on the CPU
## (what heats a phone: the frame cap hides it in the frame time), and how many creatures and bullets exist.
## Headless runs render nothing, so there the numbers are the game's own CPU cost.

const EVERY := 5.0

var _t := 0.0
var _n := 0
var _sum := 0.0
var _worst := 0.0
var _script := 0.0
var _gpu := 0.0
var _render := 0.0


func _ready() -> void:
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)


func _process(delta: float) -> void:
	_t += delta
	_n += 1
	_sum += delta
	_worst = maxf(_worst, delta)
	_script += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var vp := get_viewport().get_viewport_rid()
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_render += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	if _t < EVERY:
		return
	var sc := get_tree().current_scene
	var en := sc.get_node_or_null("Enemies") if sc else null
	var bu := sc.get_node_or_null("Bullets") if sc else null
	print("FRAME %.0f s avg %.1f ms worst %.1f ms script %.2f ms gpu %.2f ms render %.2f ms creatures %d bullets %d draws %d objects %d prims %dk phase %s" % [
		Time.get_ticks_msec() / 1000.0, _sum / _n * 1000.0, _worst * 1000.0, _script / _n * 1000.0, _gpu / _n, _render / _n,
		en.get_child_count() if en else 0, bu.get_child_count() if bu else 0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, str(GameState.s.get("phase", ""))])
	_t = 0.0
	_n = 0
	_sum = 0.0
	_worst = 0.0
	_script = 0.0
	_gpu = 0.0
	_render = 0.0
