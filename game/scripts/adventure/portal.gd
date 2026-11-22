class_name Portal
extends Node3D
## A glowing portal: stone arch, swirling disc (portal.gdshader), orbiting sparks and a soft light.

var label := ""
var _sparks: Array[Node3D] = []
var _disc: MeshInstance3D
var _light: OmniLight3D
var _t := 0.0
var active := true:
	set(v):
		active = v
		if _disc:
			_disc.visible = v
			_light.visible = v


func _ready() -> void:
	var m := VoxelMesher.new()
	var stone := Color("7d7a85")
	for y in range(0, 14):
		for side in [-6, 5]:
			for z in range(-1, 1):
				m.add(Vector3i(side, y, z), stone.darkened(float(hash(Vector2i(y, side)) % 20) / 100.0))
	for x in range(-6, 6):
		for z in range(-1, 1):
			m.add(Vector3i(x, 14, z), stone)
			m.add(Vector3i(x, 15, z), stone.darkened(0.1))
	for mesh in m.build_chunks(0.25, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		add_child(mi)
	_disc = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 3.4)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/portal.gdshader")
	q.material = mat
	_disc.mesh = q
	_disc.position = Vector3(-0.125, 1.75, 0)
	add_child(_disc)
	_light = OmniLight3D.new()
	_light.light_color = Color("ff7ac8")
	_light.omni_range = 6.0
	_light.light_energy = 2.0
	_light.position = Vector3(0, 1.8, 0.6)
	add_child(_light)
	for i in 10:
		var s := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.09
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_color = Color("bff4ff") if i % 2 == 0 else Color("ffb3e0")
		sm.emission_enabled = true
		sm.emission = sm.albedo_color
		sm.emission_energy_multiplier = 4.0
		bm.material = sm
		s.mesh = bm
		add_child(s)
		_sparks.append(s)
	if label != "":
		var l := Label3D.new()
		l.text = label
		l.font_size = 48
		l.outline_size = 10
		l.pixel_size = 0.006
		l.modulate = Color("ffd166")
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, 4.4, 0)
		add_child(l)


func _process(delta: float) -> void:
	_t += delta
	if not active:
		for s in _sparks:
			s.visible = false
		return
	for i in _sparks.size():
		var a := _t * (1.2 + i * 0.07) + i * TAU / _sparks.size()
		var s := _sparks[i]
		s.visible = true
		s.position = Vector3(cos(a) * 1.3, 1.75 + sin(a * 1.3) * 1.5, sin(a) * 0.25)
	_light.light_energy = 2.0 + sin(_t * 3.0) * 0.5
