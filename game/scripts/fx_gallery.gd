class_name FxGallery
extends Node3D
## Test flag --fx-gallery (with --shot): every combat effect on an empty stage high over the town, each through
## the real call the game makes, shot twice while it plays (`<shot>_<name>_0.png`, `_1.png`). Then a stress run:
## FXSTRESS prints CPU and GPU milliseconds with far more effects at once than a real night has.

const AT := Vector3(0, 120, 0)
const STRESS_SEC := 8.0


## Sitan's effects without his cutscene (its camera, bars and lights).
class BossStage extends FinalScene:
	func _ready() -> void:
		_cutscene = true   # no casting pose: there is no boss here
	func _process(_delta: float) -> void:
		pass


var world: Node
var shot := ""
var _towers := {}
var _boss: BossStage
var _cam: Camera3D
var _gpu: Array[float] = []
var _cpu: Array[float] = []
var _measure := false


func _ready() -> void:
	global_position = AT
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("3f5f35")
	pm.material = gm
	ground.mesh = pm
	add_child(ground)
	for key in ["turret:3:a", "wizard:3:a", "cannon:2:a", "kampana:3:a", "railgun:3:a"]:
		var k: PackedStringArray = key.split(":")
		var t := Tower.new()
		t.setup(0, k[0], int(k[1]), k[2])
		add_child(t)
		t.set_process(false)
		t.position = Vector3(_towers.size() * 1.0 - 14.0, -30.0, 0)   # out of sight: only its effects are wanted
		_towers[k[0]] = t
	_boss = BossStage.new()
	_boss.world = world
	add_child(_boss)
	_cam = Camera3D.new()
	_cam.fov = 45
	add_child(_cam)
	world.set_cutscene_camera(_cam)
	for l in world.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	_run()


func _process(_delta: float) -> void:
	if _measure:
		var vp := get_viewport().get_viewport_rid()
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)


func _acts() -> Array:
	var a := AT + Vector3(-3.5, 1.6, 0)
	var b := AT + Vector3(3.5, 0.9, 0)
	var g := AT
	var far := Vector3(0, 8, 12)
	var t := _towers
	return [   # [name, camera offset, first shot s, second shot s, the call]
		["tracer", Vector3(0, 4, 8), 0.03, 0.07, func() -> void: t.turret.fx("tracer", a, b, 3)],
		["orb", Vector3(0, 4, 8), 0.14, 0.36, func() -> void: t.wizard.fx("orb", a, b, 2)],
		["fireorb", Vector3(0, 4, 8), 0.14, 0.36, func() -> void: t.wizard.fx("orb", a, b, 4)],
		["ball", Vector3(0, 4, 8), 0.3, 0.68, func() -> void: t.cannon.fx("ball", a, b, 2)],
		["meteor", Vector3(0, 6, 12), 0.5, 0.85, func() -> void: t.cannon.fx("meteor", b + Vector3(3, 16, 2), b, 3)],
		["shell", Vector3(0, 4, 8), 0.1, 0.4, func() -> void: t.cannon.fx("shell", a, b, 2)],
		["chain", Vector3(0, 4, 8), 0.05, 0.12, func() -> void: t.wizard.fx_chain(PackedVector3Array([a, AT + Vector3(0, 1, 1), b, b + Vector3(1.5, 0, -2)]))],
		["railgun", Vector3(0, 4, 8), 0.06, 0.14, func() -> void:
			for k in 8:
				t.railgun.beam(PackedVector3Array([a, b, b + Vector3(0, 0, -3)]), 3)
				t.railgun._draw_beam(0.03)
				await get_tree().create_timer(0.03).timeout
			t.railgun.beam(PackedVector3Array(), 3)
			t.railgun._draw_beam(0.3)],
		["bell", far, 0.2, 0.4, func() -> void: t.kampana.fx("bell", g, g, 3)],
		["kidlat", far, 0.1, 0.3, func() -> void: world._kidlat_fx(g, PackedVector3Array([g + Vector3(0, 1, 0), g + Vector3(2, 1, 1), g + Vector3(-2, 1, -1)]), 3, 0)],
		["whirl", Vector3(0, 5, 8), 0.12, 0.3, func() -> void: world._melee_fx(g, Vector3.FORWARD, 3.6, 0)],
		["heal", Vector3(0, 5, 8), 0.25, 0.5, func() -> void: world._heal_fx(g)],
		["gaze", Vector3(0, 22, 24), 0.6, 1.15, func() -> void: _boss.warn("gaze", g, 12.0)],
		["blight", Vector3(0, 30, 32), 0.6, 1.15, func() -> void: _boss.warn("blight", g, 18.0)],
		["unmaking", Vector3(0, 38, 40), 0.6, 1.15, func() -> void: _boss.warn("unmaking", g, 25.0)],
		["blink", Vector3(0, 7, 20), 0.15, 0.4, func() -> void: _boss._blink_fx(g)],
		["guns", Vector3(0, 2.5, 5), 0.03, 0.06, func() -> void:
			for k in GunRules.ORDER.size():
				for lv in [1, GunRules.MAX_LEVEL]:
					var r := Bullet.create(AT + Vector3(-3.0, 0.5 + k * 0.4, -0.8 if lv == 1 else 0.8), Vector3.RIGHT, 0, 0, 0, GunRules.ORDER[k], lv)
					r.fx = true
					world.add_child(r)],
	]


func _look(off: Vector3) -> void:
	_cam.look_at_from_position(AT + off, AT + Vector3(0, 0.8, 0))


func _run() -> void:
	await get_tree().create_timer(1.5).timeout
	for act in _acts():
		_look(act[1])
		await get_tree().create_timer(0.4).timeout
		(act[4] as Callable).call()
		await get_tree().create_timer(float(act[2])).timeout
		await RenderingServer.frame_post_draw
		_save("%s_0" % act[0])
		await get_tree().create_timer(maxf(0.02, float(act[3]) - float(act[2]))).timeout
		await RenderingServer.frame_post_draw
		_save("%s_1" % act[0])
		await get_tree().create_timer(1.2).timeout
	await _stress(false)
	await _stress(true)
	print("FXGALLERY done")


func _save(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(shot.replace(".png", "_%s.png" % name))


## `on` false: the empty stage (the cost to take off).
func _stress(on: bool) -> void:
	_look(Vector3(0, 10, 16))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_gpu.clear()
	_cpu.clear()
	seed(7)
	var acts := _acts()
	var t0 := Time.get_ticks_msec()
	var n := 0
	_measure = true
	var peak := 0
	while Time.get_ticks_msec() - t0 < int(STRESS_SEC * 1000.0):
		if on:
			for k in 3:
				var p := AT + Vector3(randf_range(-7, 7), 0.8, randf_range(-7, 7))
				var q := AT + Vector3(randf_range(-7, 7), 0.8, randf_range(-7, 7))
				_towers.wizard.fx("orb", p, q, 2)
				_towers.turret.fx("tracer", p, q, 3)
			_towers.cannon.fx("ball", AT + Vector3(-7, 1, 0), AT + Vector3(randf_range(-6, 6), 0.8, randf_range(-6, 6)), 2)
			_towers.wizard.fx_chain(PackedVector3Array([AT + Vector3(-5, 1, 0), AT + Vector3(randf_range(-2, 2), 1, 1), AT + Vector3(5, 1, randf_range(-3, 3))]))
			if n % 5 == 0:
				world._kidlat_fx(AT, PackedVector3Array([AT + Vector3(0, 1, 0), AT + Vector3(3, 1, 1)]), 3, 0)
				world._melee_fx(AT, Vector3.FORWARD, 3.6, 0)
			if n % 10 == 0:
				_boss.warn(["gaze", "blight", "unmaking"][(n / 10) % 3], AT, 12.0)
		n += 1
		peak = maxi(peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		await get_tree().create_timer(0.1).timeout
	_measure = false
	_gpu.sort()
	_cpu.sort()
	print("FXSTRESS %s gpu median %.2f p95 %.2f ms, script median %.2f p95 %.2f ms, draw calls peak %d, frames %d" % ["effects" if on else "empty",
		_gpu[_gpu.size() / 2], _gpu[int(_gpu.size() * 0.95)], _cpu[_cpu.size() / 2], _cpu[int(_cpu.size() * 0.95)], peak, _gpu.size()])
