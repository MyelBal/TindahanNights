class_name TowerManager
extends Node3D
## Pads, live towers (rebuilt from GameState.s.towers on every peer), build mode and selection.
## Selecting a tower shows its range ring and makes its damage numbers visible (TowerRules.focus_shooter).

signal selection_changed(kind: String, pad: int)

const PICK_LAYER := 512

var pads := PackedVector3Array()
var build_mode := false
var selected_pad := -1
var _selected_kind := ""   # what was last shown for it: "pad", "tower" or ""
var _towers := {}      # pad -> Tower
var _markers: Array[MeshInstance3D] = []
var _ring: Node3D
var _jet_rings: Array[Node3D] = []   # the selected Air Base's jets: each one's reach, under it as it flies
var _t := 0.0
var _marker_a: Array[float] = []   # the alpha last written to each pad marker's material


var _hatches := {}      # pad index -> its trapdoor (TowerHatch.ground) or rooftop collar (TowerHatch.roof)
var _hatch_on := {}     # pad index -> shown now (a town pad stays in the ground until its path rises)
var _pad_lane := {}     # town pad index -> the path it belongs to (LaneReveal.pad_lane)
var _pick_bodies := {}  # pad index -> its click body
var _lift_seen := false # the first sync puts the towers where the phase has them, without a show
var _lift_up := false


func setup(pad_positions: PackedVector3Array, lot_from := -1, roof_from := -1) -> void:
	name = "Towers"
	pads = pad_positions
	TowerRules.pad_positions = pad_positions
	TowerRules.lot_from = lot_from if lot_from >= 0 else pad_positions.size()
	TowerRules.roof_from = roof_from if roof_from >= 0 else pad_positions.size()
	for i in pads.size():
		var hatch := TowerHatch.roof(true) if TowerRules.is_roof(i) else TowerHatch.ground()
		hatch.position = pads[i] - Vector3(0, TowerHatch.HEIGHT, 0)
		hatch.visible = false
		add_child(hatch)
		_hatches[i] = hatch
		_hatch_on[i] = false
		if i < TowerRules.lot_from:
			_pad_lane[i] = LaneReveal.pad_lane(pads[i])
	for i in pads.size():
		var body := StaticBody3D.new()
		body.collision_layer = PICK_LAYER
		body.collision_mask = 0
		body.position = pads[i] + Vector3(0, 0.6, 0)
		body.set_meta("pad", i)
		_pick_bodies[i] = body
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
	_follow_jets()
	_hatches_step()
	var night: bool = GameState.s.phase in ["night", "dawn"]
	for i in _markers.size():
		if not _hatch_on.get(i, false):
			_markers[i].visible = false
			continue
		_markers[i].visible = true
		var free := not _towers.has(i)
		var a := 0.0
		if free and build_mode:
			a = 0.55 + sin(_t * 4.0 + i) * 0.25
		elif free and night:
			a = 0.15
		if i == selected_pad:
			a = 0.9
		# Most markers sit at a constant alpha (hidden, or the dim night hint): only touch the material when it changed.
		if i < _marker_a.size() and is_equal_approx(_marker_a[i], a):
			continue
		while _marker_a.size() <= i:
			_marker_a.append(-1.0)
		_marker_a[i] = a
		var mat := _markers[i].mesh.material as StandardMaterial3D
		mat.albedo_color.a = a
		mat.emission_energy_multiplier = a * 3.0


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
	_selected_kind = kind
	_update_ring()
	TowerRules.focus_shooter = TowerRules.shooter_id(pad) if kind == "tower" else 0
	selection_changed.emit(kind, pad)


func tower_at(pad: int) -> Tower:
	return _towers.get(pad)


## The towers stunned or blighted right now, as [{pad, pos}] (a purifier's scan).
func afflicted_towers() -> Array:
	var out := []
	for pad in _towers:
		var tw: Tower = _towers[pad]
		if is_instance_valid(tw) and FinalBossRules.afflicted(tw.status):
			out.append({"pad": int(pad), "pos": tw.global_position})
	return out


## Host: the final boss casts `skill` at `at`: its towers in reach are afflicted on every peer. Returns the pads hit.
func afflict_around(skill: String, at: Vector3) -> Array:
	var list := []
	for pad in _towers:
		var tw: Tower = _towers[pad]
		if is_instance_valid(tw):
			list.append({"pad": int(pad), "pos": tw.global_position, "level": tw.level, "warded": float(tw.status.get("ward", 0.0)) > 0.0})
	var hit := FinalBossRules.skill_targets(skill, at, list)
	for pad in hit:
		(_towers[pad] as Tower).rpc(&"afflict", skill)
	return hit


## The valid Towers `lo` to `hi` metres (flat) from `at`, nearest first: a Bungisngis picks its target from them.
func towers_within(at: Vector3, lo: float, hi: float) -> Array:
	var out := []
	for pad in _towers:
		var tw: Tower = _towers[pad]
		if not is_instance_valid(tw):
			continue
		var d := Vector2(tw.global_position.x - at.x, tw.global_position.z - at.z).length()
		if d >= lo and d <= hi:
			out.append([d, tw])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out.map(func(e: Array) -> Tower: return e[1])


func _update_ring() -> void:
	var t: Dictionary = GameState.s.towers.get(str(selected_pad), {})
	if selected_pad < 0 or t.is_empty():
		_ring.visible = false
		return
	var r := float(TowerRules.stats(t.type, int(t.level), TowerRules.branch_of(t)).range)
	_ring.visible = true
	_ring.position = pads[selected_pad] + Vector3(0, 0.08, 0)
	# The Air Base shoots from under its jets, not from its pad (user: "remove the outer range ... just add
	# below their path like the infinity"): its outline is the jets' figure-eight; their reach rides under them.
	var key := "%s:%.2f" % ["loop" if t.type == "airfield" else "ring", r]
	if str(_ring.get_meta("key", "")) != key:
		_ring.set_meta("key", key)
		_dash_mesh(_ring, TowerRules.outline_dashes(AirRules.loop_points(r)) if t.type == "airfield" else TowerRules.range_dashes(r))


## The selected Air Base: a dashed circle of AirRules.ENGAGE under each jet, following it round the loop
## (user: "when i click it i should see its range below the plane/s moving as well").
func _follow_jets() -> void:
	var tw: Tower = _towers.get(selected_pad) if selected_pad >= 0 else null
	var jets: Array = tw.jets() if is_instance_valid(tw) and tw.type == "airfield" else []
	while _jet_rings.size() < jets.size():
		var r := Node3D.new()
		add_child(r)
		_dash_mesh(r, TowerRules.range_dashes(AirRules.ENGAGE), JET_REACH_COLOR)   # sky blue: not the grey path
		_jet_rings.append(r)
	for i in _jet_rings.size():
		var on := i < jets.size() and is_instance_valid(jets[i])
		_jet_rings[i].visible = on
		if on:
			var p: Vector3 = (jets[i] as Node3D).global_position
			_jet_rings[i].global_position = Vector3(p.x, 0.1, p.z)


## The selected tower's reach: a thin grey dashed circle (user: "display their range in a dotted line ...
## just grey ... that doesnt distract the battlefield"), redrawn when the range changes.
func _make_range_ring() -> Node3D:
	return Node3D.new()


## Draw `segs` ([from, to] pairs on the ground) under `root` as thin flat grey strips, all in one mesh.
const RANGE_COLOR := Color(0.86, 0.86, 0.86, 0.55)
const JET_REACH_COLOR := Color(0.55, 0.8, 1.0, 0.7)


func _dash_mesh(root: Node3D, segs: Array, color := RANGE_COLOR) -> void:
	for c in root.get_children():
		c.queue_free()
	if segs.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.035
	for seg in segs:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var side := (b - a).cross(Vector3.UP).normalized() * half
		for p in [a - side, a + side, b + side, a - side, b + side, b - side]:
			st.add_vertex(p)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.no_depth_test = true
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Every frame: which pads are out of the ground, and each trapdoor's doors and lamp from its tower's lift.
func _hatches_step() -> void:
	var s := GameState.s
	var open := LaneReveal.revealed(s)
	var paths := get_tree().get_first_node_in_group(&"lane_paths") if is_inside_tree() else null
	for i in _hatches:
		var on := _pad_shown(s, i, open)
		if on and not _hatch_on[i] and i < TowerRules.lot_from and paths and not paths.front_passed(_pad_lane[i], pads[i]):
			on = false   # its path is still rising toward it
		if on != _hatch_on[i]:
			_show_hatch(i, on)
		if not on or TowerRules.is_roof(i):
			continue
		var tw: Tower = _towers.get(i)
		if tw == null:
			continue
		TowerHatch.pose(_hatches[i], tw.doors, "busy" if tw.lift_busy else ("up" if tw.lift >= 0.99 else "idle"))


func _pad_shown(s: Dictionary, i: int, open_lanes: Array) -> bool:
	if i >= TowerRules.lot_from:
		return TowerRules.pad_usable(s, i)   # the store's lot and roof: free while the store leaves them so
	return s.towers.has(str(i)) or open_lanes.has(_pad_lane[i])


## A pad comes out of the ground (it pops up with its path) or goes away (the store grew over it).
func _show_hatch(i: int, on: bool) -> void:
	_hatch_on[i] = on
	var h: Node3D = _hatches[i]
	if _pick_bodies.has(i):
		(_pick_bodies[i].get_child(0) as CollisionShape3D).disabled = not on
	var home := pads[i] - Vector3(0, TowerHatch.HEIGHT, 0)
	if not on:
		h.visible = false
		return
	h.visible = true
	if not _lift_seen or i >= TowerRules.lot_from:
		h.position = home
		return
	h.position = home - Vector3(0, 0.45, 0)
	h.scale = Vector3.ONE * 0.7
	var tw := h.create_tween().set_parallel()
	tw.tween_property(h, "position", home, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sync() -> void:
	var s := GameState.s
	var up := TowerLift.up_in(str(s.get("phase", "")))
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
			# Built just now at night: up its shaft. Otherwise where the phase has it.
			tw.lift_to(false, 0.0, true)
			if up and _lift_seen:
				tw.lift_to(true)
			elif up:
				tw.lift_to(true, 0.0, true)
		else:
			(_towers[pad] as Tower).set_level(int(t.level), TowerRules.branch_of(t))
	for pad in _towers.keys():
		if not s.towers.has(str(pad)):
			(_towers[pad] as Tower).queue_free()
			_towers.erase(pad)
	for i in _hatches:   # a rooftop pad's own panel is the tower's while one stands there
		if TowerRules.is_roof(i):
			(_hatches[i].get_node("Lid") as Node3D).visible = not _towers.has(i)
	_lift_all(s, up)
	if selected_pad >= 0:
		# A tower went up (or down) on the pad being looked at: its card follows. On the guest the host's answer to
		# "build" comes before the state with the tower in it, so _on_event alone left the Build card open.
		if _selected_kind != ("tower" if _towers.has(selected_pad) else "pad"):
			select(selected_pad)
		else:
			_update_ring()


## Dev (World --replay-at): the towers sink at once and rise again in order, for a screenshot of the show.
func replay_lift() -> void:
	for pad in _towers:
		(_towers[pad] as Tower).lift_to(false, 0.0, true)
	_lift_seen = true
	_lift_up = false
	_lift_all(GameState.s, TowerLift.up_in(str(GameState.s.phase)))


## The phase turned day or night: every tower rides its lift, one after another (TowerLift.delays).
func _lift_all(s: Dictionary, up: bool) -> void:
	if _lift_seen and up == _lift_up:
		return
	var first := not _lift_seen
	_lift_seen = true
	_lift_up = up
	var keys := []
	for key in s.towers:   # build order
		if _towers.has(int(key)):
			keys.append(key)
	var wait := TowerLift.delays(keys, up)
	for key in keys:
		(_towers[int(key)] as Tower).lift_to(up, float(wait[key]), first)


func _on_event(name: String, data: Dictionary) -> void:
	if name == "result" and data.get("action", "") in ["build", "upgrade", "sell"] and int(data.peer) == multiplayer.get_unique_id():
		select(selected_pad)
		if data.get("result", "") == "ok" and data.action != "sell":
			var touch := get_node_or_null("/root/Touch")
			if touch:
				touch.buzz(25, 0.5)   # the phone: a tower went up under your finger
