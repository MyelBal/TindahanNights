class_name TowerManager
extends Node3D
## Pads, live towers (rebuilt from GameState.s.towers on every peer), build mode and selection.
## Selecting a tower shows its range ring and makes its damage numbers visible (TowerRules.focus_shooter).

signal selection_changed(kind: String, pad: int)

const PICK_LAYER := 512

var pads := PackedVector3Array()
var build_mode := false
var selected_pad := -1
var _towers := {}      # pad -> Tower
var _markers: Array[MeshInstance3D] = []
var _ring: Node3D
var _t := 0.0


func setup(pad_positions: PackedVector3Array) -> void:
	name = "Towers"
	pads = pad_positions
	for i in pads.size():
		var body := StaticBody3D.new()
		body.collision_layer = PICK_LAYER
		body.collision_mask = 0
		body.position = pads[i] + Vector3(0, 0.6, 0)
		body.set_meta("pad", i)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1.6, 1.4, 1.6)
		cs.shape = bs
		body.add_child(cs)
		add_child(body)
		var m := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.62
		tm.outer_radius = 0.72
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.82, 0.4, 0.0)
		mat.emission_enabled = true
		mat.emission = Color("ffd166")
		tm.material = mat
		m.mesh = tm
		m.position = pads[i] + Vector3(0, 0.05, 0)
		m.scale = Vector3(1, 0.3, 1)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_markers.append(m)
	_ring = _make_range_ring()
	add_child(_ring)
	_ring.visible = false
	GameState.changed.connect(_sync)
	GameState.event.connect(_on_event)


func _process(delta: float) -> void:
	_t += delta
	var night: bool = GameState.s.phase in ["night", "dawn"]
	for i in _markers.size():
		var free := not _towers.has(i)
		var a := 0.0
		if free and build_mode:
			a = 0.55 + sin(_t * 4.0 + i) * 0.25
		elif free and night:
			a = 0.15
		if i == selected_pad:
			a = 0.9
		(_markers[i].mesh.material as StandardMaterial3D).albedo_color.a = a
		(_markers[i].mesh.material as StandardMaterial3D).emission_energy_multiplier = a * 3.0


## What is under the screen point: {"kind": "pad"|"tower"|"", "pad": int}.
func pick(cam: Camera3D, screen: Vector2) -> Dictionary:
	var from := cam.project_ray_origin(screen)
	var to := from + cam.project_ray_normal(screen) * 200.0
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, PICK_LAYER))
	if hit.is_empty():
		return {"kind": "", "pad": -1}
	var pad: int = hit.collider.get_meta("pad")
	return {"kind": "tower" if _towers.has(pad) else "pad", "pad": pad}


func select(pad: int) -> void:
	selected_pad = pad
	var kind := ""
	if pad >= 0:
		kind = "tower" if _towers.has(pad) else "pad"
	_update_ring()
	TowerRules.focus_shooter = TowerRules.shooter_id(pad) if kind == "tower" else 0
	selection_changed.emit(kind, pad)


func tower_at(pad: int) -> Tower:
	return _towers.get(pad)


func _update_ring() -> void:
	var t: Dictionary = GameState.s.towers.get(str(selected_pad), {})
	if selected_pad < 0 or t.is_empty():
		_ring.visible = false
		return
	var r := float(TowerRules.stats(t.type, int(t.level), TowerRules.branch_of(t)).range)
	_ring.visible = true
	_ring.position = pads[selected_pad] + Vector3(0, 0.08, 0)
	_ring.scale = Vector3(r, 1, r)


func _make_range_ring() -> Node3D:
	var root := Node3D.new()
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.85, 0.4, 0.12)
	m.no_depth_test = true
	cm.material = m
	disc.mesh = cm
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)
	var edge := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.97
	tm.outer_radius = 1.0
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color("ffd166")
	em.no_depth_test = true
	tm.material = em
	edge.mesh = tm
	edge.scale = Vector3(1, 0.05, 1)
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(edge)
	return root


func _sync() -> void:
	var s := GameState.s
	for key in s.towers:
		var pad := int(key)
		var t: Dictionary = s.towers[key]
		if not _towers.has(pad):
			var tw := Tower.new()
			tw.name = "Tower_%d" % pad
			tw.setup(pad, t.type, int(t.level), TowerRules.branch_of(t))
			tw.position = pads[pad]
			add_child(tw)
			_towers[pad] = tw
		else:
			(_towers[pad] as Tower).set_level(int(t.level), TowerRules.branch_of(t))
	for pad in _towers.keys():
		if not s.towers.has(str(pad)):
			(_towers[pad] as Tower).queue_free()
			_towers.erase(pad)
	if selected_pad >= 0:
		_update_ring()


func _on_event(name: String, data: Dictionary) -> void:
	if name == "result" and data.get("action", "") in ["build", "upgrade", "sell"] and int(data.peer) == multiplayer.get_unique_id():
		select(selected_pad)
