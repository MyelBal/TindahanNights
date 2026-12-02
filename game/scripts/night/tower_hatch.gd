class_name TowerHatch
extends RefCounted
## What a tower pad looks like (TowerLift): on the ground, a steel trapdoor in a hazard-striped collar with a
## status lamp; on the store's roof, a solar panel in the same collar that flips over to bring its tower up.
## The meshes are built once and shared by every pad; a pad only owns its door pivots and its lamp.

const COLLAR := 1.8        # the collar's outer size (m); pads are at least 2.4 m apart
const HOLE := 1.44         # the opening, a little wider than a tower's deck (TowerModels.DECK_HALF)
const HEIGHT := 0.25       # the collar's top: a tower's pad position stands this high
const DOOR_T := 0.03
const LID_HALF := 0.1      # half the rooftop panel's thickness (it turns about its middle)

const STEEL := Color("3c434c")
const DOOR := Color("5d6670")
const HAZARD := Color("f2c14e")
const DARK := Color("22252a")
const SHAFT := Color("07080a")
## The lamp: idle (cyan), moving (amber, blinking), up (green).
const LAMP := {"idle": Color("4fd6ff"), "busy": Color("ffb02e"), "up": Color("7ee081")}

static var _collar_mesh: ArrayMesh
static var _door_mesh: ArrayMesh
static var _lid_mesh: ArrayMesh
static var _lamp_mesh: BoxMesh
static var _lamp_mats := {}


## A ground pad's trapdoor, its base on the ground: children "Collar", "DoorL", "DoorR" (pivots on the hinge
## edges) and "Lamp".
static func ground() -> Node3D:
	var root := Node3D.new()
	var collar := MeshInstance3D.new()
	collar.name = "Collar"
	collar.mesh = _collar()
	root.add_child(collar)
	for side in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "DoorL" if side < 0 else "DoorR"
		pivot.position = Vector3(side * HOLE * 0.5, HEIGHT - 0.012, 0)
		root.add_child(pivot)
		var door := MeshInstance3D.new()
		door.mesh = _door()
		door.position = Vector3(-side * HOLE * 0.25, 0, 0)
		door.scale = Vector3(-1 if side > 0 else 1, 1, 1)   # the chevron points at the seam on both
		door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(door)
	var lamp := MeshInstance3D.new()
	lamp.name = "Lamp"
	lamp.mesh = _lamp()
	lamp.position = Vector3(COLLAR * 0.5 - 0.12, HEIGHT + 0.03, COLLAR * 0.5 - 0.12)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lamp)
	pose(root, 0.0, "idle")
	return root


## Every frame a ground hatch moves: `doors` 0 shut .. 1 open (swung down into the shaft); lamp "idle", "busy"
## (blinks) or "up".
static func pose(hatch: Node3D, doors: float, lamp: String) -> void:
	var a := clampf(doors, 0.0, 1.0) * PI * 0.5
	(hatch.get_node("DoorL") as Node3D).rotation.z = -a
	(hatch.get_node("DoorR") as Node3D).rotation.z = a
	var on := lamp != "busy" or fmod(Time.get_ticks_msec() / 1000.0, 0.4) < 0.2
	(hatch.get_node("Lamp") as MeshInstance3D).material_override = _lamp_mat(lamp if on else "off")


## A rooftop pad's collar (the same as on the ground) with the panel resting in it; the Tower carries its own
## panel (roof_lid) so it can flip with it, so `with_lid` is false under a tower.
static func roof(with_lid: bool) -> Node3D:
	var root := Node3D.new()
	var collar := MeshInstance3D.new()
	collar.name = "Collar"
	collar.mesh = _collar()
	root.add_child(collar)
	if with_lid:
		var lid := roof_lid()
		lid.position.y = HEIGHT - LID_HALF
		root.add_child(lid)
	return root


## The rooftop panel, centred on its turning axis: a steel deck on top (+Y) for the tower, a solar panel
## underneath, which is the side that faces the sky by day.
static func roof_lid() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Lid"
	mi.mesh = _lid()
	return mi


# ---------------------------------------------------------------- shared meshes

static func _collar() -> ArrayMesh:
	if _collar_mesh:
		return _collar_mesh
	var st := _begin()
	var o := COLLAR * 0.5
	var i := HOLE * 0.5
	var w := o - i
	# The frame: four walls round the opening.
	_box(st, Vector3(0, HEIGHT * 0.5, (o + i) * 0.5), Vector3(COLLAR, HEIGHT, w), STEEL)
	_box(st, Vector3(0, HEIGHT * 0.5, -(o + i) * 0.5), Vector3(COLLAR, HEIGHT, w), STEEL)
	_box(st, Vector3((o + i) * 0.5, HEIGHT * 0.5, 0), Vector3(w, HEIGHT, HOLE), STEEL)
	_box(st, Vector3(-(o + i) * 0.5, HEIGHT * 0.5, 0), Vector3(w, HEIGHT, HOLE), STEEL)
	# The dark shaft below the doors.
	_box(st, Vector3(0, 0.01, 0), Vector3(HOLE, 0.02, HOLE), SHAFT)
	# Hazard stripes along the top of the frame.
	var seg := 0.2
	var n := int(COLLAR / seg)
	for k in n:
		var c := HAZARD if k % 2 == 0 else DARK
		var x := -o + seg * (k + 0.5)
		_box(st, Vector3(x, HEIGHT + 0.005, (o + i) * 0.5), Vector3(seg, 0.01, w * 0.55), c)
		_box(st, Vector3(x, HEIGHT + 0.005, -(o + i) * 0.5), Vector3(seg, 0.01, w * 0.55), c)
		_box(st, Vector3((o + i) * 0.5, HEIGHT + 0.005, x), Vector3(w * 0.55, 0.01, seg), c)
		_box(st, Vector3(-(o + i) * 0.5, HEIGHT + 0.005, x), Vector3(w * 0.55, 0.01, seg), c)
	# Bolts at the corners.
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(st, Vector3(sx * (o - 0.09), HEIGHT + 0.03, sz * (o - 0.09)), Vector3(0.1, 0.06, 0.1), DARK)
	_collar_mesh = _commit(st, 0.35)
	return _collar_mesh


## One door leaf, from its hinge (x = 0) to the seam (x = HOLE / 2), top at y = 0.
static func _door() -> ArrayMesh:
	if _door_mesh:
		return _door_mesh
	var st := _begin()
	var w := HOLE * 0.5
	_box(st, Vector3(0, -DOOR_T * 0.5, 0), Vector3(w, DOOR_T, HOLE), DOOR)
	_box(st, Vector3(w * 0.5 - 0.02, 0.002, 0), Vector3(0.03, 0.004, HOLE), DARK)   # the seam
	for k in 3:   # a chevron pointing at the seam
		var z := (k - 1) * 0.18
		_box(st, Vector3(0.05 + absf(z) * 0.4, 0.003, z), Vector3(0.14, 0.006, 0.06), HAZARD)
	_door_mesh = _commit(st, 0.35)
	return _door_mesh


static func _lid() -> ArrayMesh:
	if _lid_mesh:
		return _lid_mesh
	var st := _begin()
	var s := HOLE - 0.04
	_box(st, Vector3.ZERO, Vector3(s, LID_HALF * 2.0, s), STEEL)
	_box(st, Vector3(0, LID_HALF + 0.003, 0), Vector3(s - 0.08, 0.006, s - 0.08), Color("6b7480"))   # the deck side
	_box(st, Vector3(0, -LID_HALF - 0.003, 0), Vector3(s - 0.08, 0.006, s - 0.08), Color("1d2b4a"))   # solar cells
	for k in range(1, 4):   # the cells' grid lines
		var p := -s * 0.5 + 0.04 + (s - 0.08) * k / 4.0
		_box(st, Vector3(p, -LID_HALF - 0.007, 0), Vector3(0.015, 0.004, s - 0.08), Color("8aa4c8"))
		_box(st, Vector3(0, -LID_HALF - 0.007, p), Vector3(s - 0.08, 0.004, 0.015), Color("8aa4c8"))
	_lid_mesh = _commit(st, 0.3)
	return _lid_mesh


static func _lamp() -> BoxMesh:
	if _lamp_mesh == null:
		_lamp_mesh = BoxMesh.new()
		_lamp_mesh.size = Vector3(0.09, 0.05, 0.09)
	return _lamp_mesh


static func _lamp_mat(kind: String) -> StandardMaterial3D:
	if not _lamp_mats.has(kind):
		var m := StandardMaterial3D.new()
		var c: Color = LAMP.get(kind, Color("2a2f36"))
		m.albedo_color = c
		if LAMP.has(kind):
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = 1.6
		_lamp_mats[kind] = m
	return _lamp_mats[kind]


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _commit(st: SurfaceTool, metal: float) -> ArrayMesh:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = metal
	m.roughness = 0.7   # brushed, not a mirror: shinier steel caught the moonlight and read as white tiles
	st.set_material(m)
	return st.commit()


## Six faces of a box (centre, size) in one colour, wound for Godot's front faces (clockwise from outside).
static func _box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.UP, [Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3.DOWN, [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z)]],
		[Vector3.FORWARD, [Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z)]],
		[Vector3.BACK, [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
		[Vector3.LEFT, [Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z)]],
		[Vector3.RIGHT, [Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z)]],
	]
	for f in faces:
		var q: Array = f[1]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(f[0])
			st.set_color(col)
			st.add_vertex(c + (q[idx] as Vector3))
