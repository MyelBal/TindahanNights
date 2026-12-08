class_name TierStage
extends Node3D
## The new store (6.5 s, in the live world): a camera close on the new sign out of the black, a pull back over the
## whole front with three confetti bursts, a slow drift while the title shows. Only a camera, dust and confetti:
## the building itself is the real one, already rebuilt behind the closing screen.

var cam: Camera3D
var _cx := 0.0
var _w := 10.0
var _z := -4.5            # the front wall; the street side is +z
var _bursts: Array[CPUParticles3D] = []
var _burst_at := [2.0, 2.8, 3.6]
var _burst_done := [false, false, false]
var _dust: CPUParticles3D


func _init(center_x := 0.0, width := 10.0, front_z := -4.5) -> void:
	_cx = center_x
	_w = width
	_z = front_z


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.1
	cam.far = 300.0
	add_child(cam)
	# Three bursts: the left corner, the right corner, then high over the middle. Made once, restarted.
	var spots := [Vector3(_cx - _w * 0.5, 0.6, _z + 1.5), Vector3(_cx + _w * 0.5, 0.6, _z + 1.5), Vector3(_cx, 3.0, _z + 2.0)]
	for p in spots:
		var c := _confetti()
		c.position = p
		add_child(c)
		_bursts.append(c)
	_dust = _dust_cloud()
	_dust.position = Vector3(_cx, 2.4, _z + 1.2)
	add_child(_dust)
	scene_time(0.0, 0.0)


func scene_time(t: float, _delta: float) -> void:
	if cam == null:
		return
	var from: Vector3
	var look: Vector3
	if t < 1.4:
		from = Vector3(_cx, 2.6, _z + 4.0).lerp(Vector3(_cx, 2.7, _z + 3.4), smoothstep(0.0, 1.4, t))
		look = Vector3(_cx, 2.9, _z)
	elif t < 4.6:
		var k := smoothstep(1.4, 4.6, t)
		from = Vector3(_cx, 2.7, _z + 3.4).lerp(Vector3(_cx + _w * 0.35, 4.6, _z + 13.5), k)
		look = Vector3(_cx, 2.9, _z).lerp(Vector3(_cx, 2.2, _z - 0.5), k)
	else:
		from = Vector3(_cx + _w * 0.35, 4.6, _z + 13.5) + Vector3(-0.6, 0, 0) * smoothstep(4.6, 6.5, t)
		look = Vector3(_cx, 2.2, _z - 0.5)
	cam.global_transform = Transform3D(Basis.looking_at(look - from, Vector3.UP), from)
	for i in _bursts.size():
		if not _burst_done[i] and t >= float(_burst_at[i]):
			_burst_done[i] = true
			_bursts[i].restart()
			_bursts[i].emitting = true


func _confetti() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.emitting = false
	c.one_shot = true
	c.explosiveness = 1.0
	c.amount = 40
	c.lifetime = 2.2
	c.direction = Vector3(0, 1, 0)
	c.spread = 55.0
	c.initial_velocity_min = 4.0
	c.initial_velocity_max = 8.0
	c.gravity = Vector3(0, -6.0, 0)
	c.angular_velocity_min = -360.0
	c.angular_velocity_max = 360.0
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	c.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	g.colors = PackedColorArray([Color("ff6b8a"), Color("ffd166"), Color("7ee0ff"), Color("9dff8a"), Color("ffffff")])
	c.color_initial_ramp = g
	return c


func _dust_cloud() -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = 24
	c.lifetime = 2.4
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(_w * 0.35, 1.2, 0.6)
	c.direction = Vector3(0, 0.3, 0)
	c.spread = 180.0
	c.initial_velocity_min = 0.05
	c.initial_velocity_max = 0.3
	c.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 0.95, 0.8, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	c.mesh = q
	return c
