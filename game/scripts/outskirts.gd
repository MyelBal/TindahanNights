class_name Outskirts
extends Node3D
## The hills and lake around the town (TerrainRules). Built progressively, a few 16 m chunks per frame,
## so loading stays smooth. Each chunk is one voxel mesh with its own collision and a visibility range
## (only nearby terrain is drawn). A wide flat meadow beyond the ring and the evening haze hide the edge.

const V := 0.5
const CHUNK := 16.0
const PER_FRAME := 3
const DRAW_DIST := 70.0

var material: Material
var _todo: Array[Vector2i] = []
var done := false


func _ready() -> void:
	name = "Outskirts"
	var n := int(ceil(TerrainRules.OUTER / CHUNK))
	for cx in range(-n, n):
		for cz in range(-n, n):
			var r := Rect2(cx * CHUNK, cz * CHUNK, CHUNK, CHUNK)
			var fully_inside := r.position.x >= -TerrainRules.TOWN_HALF and r.end.x <= TerrainRules.TOWN_HALF \
				and r.position.y >= -TerrainRules.TOWN_HALF and r.end.y <= TerrainRules.TOWN_HALF
			if not fully_inside:
				_todo.append(Vector2i(cx, cz))
	_todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	_build_meadow()
	_build_lake()


func _process(_d: float) -> void:
	if _todo.is_empty():
		if not done:
			done = true
			set_process(false)
		return
	for i in PER_FRAME:
		if _todo.is_empty():
			break
		_build_chunk(_todo.pop_front())


func _build_chunk(c: Vector2i) -> void:
	var m := VoxelMesher.new()
	var n := int(CHUNK / V)
	var grass := [Color("5f9a3e"), Color("679f44"), Color("578f39"), Color("6fa84a")]
	var any := false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c)
	for ix in n:
		for iz in n:
			var x := c.x * CHUNK + (ix + 0.5) * V
			var z := c.y * CHUNK + (iz + 0.5) * V
			if not TerrainRules.in_ring(x, z):
				continue
			any = true
			var h := TerrainRules.height(x, z)
			var lo := h
			for d in [Vector2(V, 0), Vector2(-V, 0), Vector2(0, V), Vector2(0, -V)]:
				lo = minf(lo, TerrainRules.height(x + d.x, z + d.y))
			var top := int(round(h / V))
			var bottom := mini(int(round(lo / V)), top) - 1
			var vx := int(floor(x / V))
			var vz := int(floor(z / V))
			var lake := TerrainRules.in_lake(x, z)
			for y in range(bottom, top):
				var col: Color
				if y == top - 1:
					col = Color("cdbb8c") if lake or h < 0.0 else grass[absi(hash(Vector2i(vx / 3, vz / 3))) % grass.size()]
					if TerrainRules.on_trail(x, z):
						col = Color("8a6b4a") if (vx + vz) % 3 else Color("7d5f40")   # dirt trail
				else:
					col = Color("7a5a3e").darkened(0.06 * ((y + vx) % 2))
				m.add(Vector3i(vx, y, vz), col)
			# Trees on dry high ground, spaced out.
			if not lake and h >= 0.5 and rng.randf() < 0.004 and TerrainRules.outside(x, z) > 4.0:
				_tree(m, Vector3i(vx, top, vz), rng)
	if not any:
		return
	for mesh in m.build_chunks(V, 64):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		if material:
			mi.material_override = material
		mi.visibility_range_end = DRAW_DIST
		mi.visibility_range_end_margin = 12.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		add_child(body)


static func _tree(m: VoxelMesher, base: Vector3i, rng: RandomNumberGenerator) -> void:
	var h := rng.randi_range(4, 7)
	for y in h:
		m.add(base + Vector3i(0, y, 0), Color("6b4a2f"))
	var r := rng.randf_range(1.8, 2.6)
	var leaf := [Color("3f7a2c"), Color("4d8a33"), Color("35702a")]
	for x in range(-3, 4):
		for y in range(-2, 4):
			for z in range(-3, 4):
				if Vector3(x, y * 1.2, z).length() < r + rng.randf_range(-0.3, 0.3):
					m.add(base + Vector3i(x, h + y, z), leaf[rng.randi() % leaf.size()])


## A wide flat meadow beyond the ring (no collision: the edge walls stop you first).
func _build_meadow() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5a8f3b")
	mat.roughness = 1.0
	pm.material = mat
	mi.mesh = pm
	mi.position = Vector3(0, -0.02, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_lake() -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = TerrainRules.LAKE_R + 0.6
	cm.bottom_radius = TerrainRules.LAKE_R + 0.6
	cm.height = 0.05
	cm.radial_segments = 48
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.52, 0.7, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.05
	mat.metallic = 0.25
	mat.emission_enabled = true
	mat.emission = Color("1c4c6b")
	mat.emission_energy_multiplier = 0.3
	cm.material = mat
	mi.mesh = cm
	mi.position = Vector3(TerrainRules.LAKE_C.x, TerrainRules.WATER_Y, TerrainRules.LAKE_C.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
