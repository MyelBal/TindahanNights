class_name FPArms
extends Node3D
## First-person arms (child of the FPS camera, local player only). They rest below the view, reach toward
## whatever you click, lift and carry a product box at the bottom of the view, and push it into the shelf
## when you restock (the box shrinks away). Purely cosmetic.

const REST_L := Vector3(-0.26, -0.62, -0.42)
const REST_R := Vector3(0.26, -0.62, -0.42)
const CARRY_L := Vector3(-0.15, -0.37, -0.48)
const CARRY_R := Vector3(0.15, -0.37, -0.48)
const BOX_AT := Vector3(0, -0.36, -0.56)

var _l: Node3D
var _r: Node3D
var _box: Node3D
var _carry := ""
var _busy := 0.0


func setup(skin: Color, sleeve: Color) -> void:
	_l = _arm(skin, sleeve, -1.0)
	_r = _arm(skin, sleeve, 1.0)
	_l.position = REST_L
	_r.position = REST_R
	visible = true


## One arm: sleeve, forearm and a blocky hand, pointing forward (-Z), drawn on top of the store.
func _arm(skin: Color, sleeve: Color, side: float) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	for part in [[Vector3(0, 0, 0.12), Vector3(0.075, 0.075, 0.26), sleeve],
			[Vector3(0, 0, -0.08), Vector3(0.062, 0.062, 0.2), skin],
			[Vector3(-0.01 * side, 0.005, -0.21), Vector3(0.085, 0.045, 0.09), skin]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[2]
		mat.roughness = 0.85
		bm.material = mat
		mi.mesh = bm
		mi.position = part[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.rotation = Vector3(0.12, -0.18 * side, 0)
	return root


## Reach toward a world point (or straight ahead), then come back.
func reach(target := Vector3.INF) -> void:
	if _l == null or _carry != "":
		return
	var cam := get_parent() as Node3D
	var dir := Vector3(0, -0.15, -1).normalized()
	if target != Vector3.INF and cam:
		dir = (cam.global_transform.affine_inverse() * target).normalized()
	var to := dir * 0.55 + Vector3(0.08, -0.12, 0)
	_busy = 0.45
	var tw := create_tween()
	tw.tween_property(_r, "position", to, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_r, "position", REST_R, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Petting: the right hand reaches to the head and strokes it three times.
func stroke(target: Vector3) -> void:
	if _l == null or _carry != "":
		return
	var cam := get_parent() as Node3D
	var p := (cam.global_transform.affine_inverse() * target) if cam else Vector3(0, -0.1, -0.6)
	p = p.limit_length(0.7)
	var tw := create_tween()
	tw.tween_property(_r, "position", p + Vector3(0.05, 0.02, 0.1), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in 3:
		tw.tween_property(_r, "position", p + Vector3(-0.07, -0.01, 0.1), 0.17)
		tw.tween_property(_r, "position", p + Vector3(0.07, 0.01, 0.1), 0.17)
	tw.tween_property(_r, "position", REST_R, 0.25)


## Show (pid) or put away ("") the carried box. `into_shelf` plays the push-and-vanish restock move.
func set_carry(pid: String, into_shelf := false) -> void:
	if _l == null or pid == _carry:
		return
	var had := _carry
	_carry = pid
	if pid != "":
		if _box:
			_box.queue_free()
		_box = Catalog.box_model(pid)
		_box.scale = Vector3.ONE * 0.48
		_box.position = BOX_AT + Vector3(0, -0.45, 0.1)
		add_child(_box)
		for mi in _box.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Bend down, grab, lift into view.
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_l, "position", CARRY_L, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_r, "position", CARRY_R, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_box, "position", BOX_AT, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif had != "" and _box:
		var box := _box
		_box = null
		var tw := create_tween().set_parallel(true)
		if into_shelf:
			tw.tween_property(box, "position", BOX_AT + Vector3(0, 0.05, -0.45), 0.25)
			tw.tween_property(box, "scale", Vector3.ONE * 0.05, 0.3).set_delay(0.08)
			tw.tween_property(_l, "position", CARRY_L + Vector3(0, 0.05, -0.3), 0.22)
			tw.tween_property(_r, "position", CARRY_R + Vector3(0, 0.05, -0.3), 0.22)
		else:
			tw.tween_property(box, "position", BOX_AT + Vector3(0, -0.5, 0), 0.25)
		tw.chain().tween_callback(box.queue_free)
		tw.chain().set_parallel(true)
		tw.tween_property(_l, "position", REST_L, 0.25)
		tw.tween_property(_r, "position", REST_R, 0.25)


func _process(delta: float) -> void:
	if _l == null:
		return
	_busy -= delta
	if _carry != "" and _box:
		var bob := sin(Time.get_ticks_msec() * 0.008) * 0.006
		_box.position.y = BOX_AT.y + bob
		_l.position.y = CARRY_L.y + bob
		_r.position.y = CARRY_R.y + bob
