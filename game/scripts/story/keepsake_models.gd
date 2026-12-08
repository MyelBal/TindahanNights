class_name KeepsakeModels
extends RefCounted
## The four keepsakes that hang over the serving window: tiny voxel models, each ONE mesh (vertex colours) of
## at most 0.35 m, front toward +Z (into the store). The lantern glows; the rest are lit like the wall.

const LANTERN_PX := 0.045
const GLOW_COLOR := Color("ff7fa8")
const NAIL := Color("3a2a20")


## The keepsake `id` as a Node3D centred on its hook; null for an unknown id (fail closed).
static func build(id: String) -> Node3D:
	if id == "lantern":
		return _node_from_mesh(MonthsaryStage.heart_mesh(LANTERN_PX), true)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match id:
		"radio":
			_radio(st)
		"slipper":
			_slipper(st)
		"caps":
			_caps(st)
		_:
			return null
	return _node_from_mesh(st.commit(), false)


static func _node_from_mesh(mesh: ArrayMesh, glows: bool) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	if glows:   # emission only: no light node, a window's worth of lights is already a lot
		m.emission_enabled = true
		m.emission = GLOW_COLOR
		m.emission_energy_multiplier = 0.7
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


static func _c(st: SurfaceTool, at: Vector3, size: Vector3, col: Color) -> void:
	MonthsaryStage._cube(st, at, size, col)


## A small radio: wooden case, speaker grille, a dial, two knobs and an aerial.
static func _radio(st: SurfaceTool) -> void:
	_c(st, Vector3(0, 0, 0), Vector3(0.32, 0.2, 0.09), Color("7a4a2c"))
	_c(st, Vector3(-0.07, -0.005, 0.05), Vector3(0.14, 0.14, 0.012), Color("d6b27a"))
	for i in 4:
		_c(st, Vector3(-0.07, -0.05 + i * 0.033, 0.058), Vector3(0.12, 0.008, 0.006), Color("5a3a22"))
	_c(st, Vector3(0.085, 0.045, 0.05), Vector3(0.09, 0.05, 0.012), Color("fff0c8"))
	_c(st, Vector3(0.07, -0.05, 0.055), Vector3(0.035, 0.035, 0.02), Color("d8352f"))
	_c(st, Vector3(0.115, -0.05, 0.055), Vector3(0.035, 0.035, 0.02), Color("d8352f"))
	_c(st, Vector3(0.12, 0.17, 0.0), Vector3(0.012, 0.15, 0.012), Color("c9ccd2"))


## A rubber slipper (tsinelas) hung by its strap: a teal sole with a bite out of one corner, a pink strap.
static func _slipper(st: SurfaceTool) -> void:
	var px := 0.032
	var sole := ["...##", ".####", "#####", "#####", "#####", ".####", ".###.", ".###.", "####.", "####.", ".##.."]   # the bite: top left
	for r in sole.size():
		for c in sole[r].length():
			if sole[r][c] == "#":
				_c(st, Vector3((float(c) - 2.0) * px, (5.0 - float(r)) * px, 0.0), Vector3(px, px, px * 0.8), Color("3fb5a5"))
	for p in [Vector2(-2, 1), Vector2(-1, 2), Vector2(0, 3), Vector2(1, 2), Vector2(2, 1), Vector2(0, 4)]:   # the strap's V
		_c(st, Vector3(p.x * px, p.y * px, px * 0.7), Vector3(px, px, px * 0.6), Color("ff9ad5"))


## Two bottle caps on a string: red and blue discs with a crimped edge and a pale middle.
static func _caps(st: SurfaceTool) -> void:
	var px := 0.03
	var disc := [".###.", "#####", "#####", "#####", ".###."]
	for k in 2:
		var base := Color("d8352f") if k == 0 else Color("2f6fd8")
		var ox := (-0.09 if k == 0 else 0.09)
		for r in 5:
			for c in 5:
				if disc[r][c] == "#":
					var mid := r == 2 and c == 2
					_c(st, Vector3(ox + (float(c) - 2.0) * px, (2.0 - float(r)) * px - 0.02 * float(k), 0.0), Vector3(px, px, px * 0.5),
						base.lightened(0.45) if mid else base)
	_c(st, Vector3(0, 0.1, -0.005), Vector3(0.2, 0.008, 0.008), NAIL)
