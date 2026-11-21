class_name TownBuilder
extends RefCounted
## Builds the placeholder voxel barangay as ONE MultiMesh (one draw call) plus simple box colliders.
## Voxel coords are integers; world position = (coord + 0.5) * S. Ground top is at y = 0.

const S := 0.5
const HALF := 44  # ground half-size in voxels (22 m)

const GRASS := [Color("5f8f3e"), Color("6e9c45"), Color("557f37"), Color("78a64f")]
const DIRT := Color("9a7650")
const STONE := Color("8d8a83")
const SOIL := Color("5b4330")
const WOOD := Color("7a5134")
const DARK_WOOD := Color("4b3121")
const LEAF := [Color("3f7a32"), Color("4f8c3a"), Color("356b2b"), Color("5d9a43")]

var _pos := PackedVector3Array()
var _col := PackedColorArray()
var _filled := {}
var _blockers: Array[AABB] = []
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func build(root: Node3D, seed_value: int = 1225) -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.06
	_ground()
	_store(Vector3i(-6, 0, -20), Vector3i(12, 6, 10))
	_house(Vector3i(-34, 0, -24), Vector3i(10, 6, 8), Color("e8dcc0"), Color("b5452f"))
	_house(Vector3i(20, 0, -26), Vector3i(12, 6, 9), Color("cfe0e3"), Color("2f6f73"))
	_house(Vector3i(-36, 0, 14), Vector3i(9, 5, 9), Color("c79a6b"), Color("8c3b2a"))
	_house(Vector3i(24, 0, 16), Vector3i(10, 6, 8), Color("efe6d2"), Color("c0602c"))
	for t in [Vector2i(-18, -30), Vector2i(-24, -8), Vector2i(14, -12), Vector2i(34, -6), Vector2i(-12, 22),
			Vector2i(8, 28), Vector2i(-28, 32), Vector2i(36, 34), Vector2i(-40, -2), Vector2i(12, -36),
			Vector2i(-4, 36), Vector2i(30, -36)]:
		_tree(t)
	for r in [Vector2i(-16, 14), Vector2i(18, 6), Vector2i(-6, -34), Vector2i(38, 22)]:
		_rock(r)
	_fence_line(Vector2i(-26, -14), Vector2i(-10, -14))
	_fence_line(Vector2i(10, -16), Vector2i(26, -16))
	_flush(root)
	_colliders(root)


func _put(c: Vector3i, color: Color, jitter := 0.06) -> void:
	if _filled.has(c):
		return
	_filled[c] = true
	_pos.append((Vector3(c) + Vector3(0.5, 0.5, 0.5)) * S)
	var k := 1.0 + _rng.randf_range(-jitter, jitter)
	_col.append(Color(color.r * k, color.g * k, color.b * k))


func _block(min_c: Vector3i, size: Vector3i) -> void:
	_blockers.append(AABB(Vector3(min_c) * S, Vector3(size) * S))


func _path_dist(x: int, z: int) -> float:
	var road := absf(z - (6 + 3.0 * sin(x * 0.08)))
	var spur := 999.0 if (z < -10 or z > 6) else absf(x)
	return minf(road, spur)


func _ground() -> void:
	for x in range(-HALF, HALF):
		for z in range(-HALF, HALF):
			var d := _path_dist(x, z)
			var c: Color
			if d < 2.5:
				c = STONE if _rng.randf() < 0.25 else DIRT
			else:
				var n := _noise.get_noise_2d(x, z)
				c = GRASS[clampi(int((n + 1.0) * 2.0), 0, 3)]
			_put(Vector3i(x, -1, z), c)
			if x == -HALF or x == HALF - 1 or z == -HALF or z == HALF - 1:
				for y in range(-4, -1):
					_put(Vector3i(x, y, z), SOIL)
			elif d >= 3.0:
				var r := _rng.randf()
				if r < 0.05:
					_put(Vector3i(x, 0, z), Color(GRASS[3]).lightened(0.06), 0.08)
				elif r < 0.054:
					var flowers := [Color("ff8fb1"), Color("ffd166"), Color("f7f3e8")]
					_put(Vector3i(x, 0, z), flowers[_rng.randi() % 3], 0.02)


func _walls(o: Vector3i, size: Vector3i, wall: Color, front_holes: Callable) -> void:
	for y in range(size.y):
		for x in range(size.x):
			for z in range(size.z):
				var edge_x := x == 0 or x == size.x - 1
				var edge_z := z == 0 or z == size.z - 1
				if not (edge_x or edge_z):
					continue
				if z == size.z - 1 and front_holes.call(x, y):
					continue
				var c := DARK_WOOD if (edge_x and edge_z) else wall
				_put(o + Vector3i(x, y, z), c)


func _roof(o: Vector3i, size: Vector3i, roof: Color) -> void:
	var y := size.y
	var x0 := -1
	var x1 := size.x
	var z0 := -1
	var z1 := size.z
	while x0 <= x1 and z0 <= z1:
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var stripe := roof.darkened(0.12) if (x % 2 == 0) else roof
				_put(o + Vector3i(x, y, z), stripe, 0.03)
		x0 += 1
		x1 -= 1
		z0 += 1
		z1 -= 1
		y += 1


func _store(o: Vector3i, size: Vector3i) -> void:
	var holes := func(x: int, y: int) -> bool:
		return x >= 3 and x <= size.x - 4 and y >= 2 and y <= 4
	_walls(o, size, Color("6fb3a8"), holes)
	_roof(o, size, Color("b8562e"))
	var fz := o.z + size.z - 1
	for x in range(3, size.x - 3):
		_put(Vector3i(o.x + x, 1, fz + 1), WOOD)  # counter
		if x % 2 == 0:
			for y in range(2, 5):
				_put(Vector3i(o.x + x, y, fz), Color("3a3a3a"), 0.0)  # grille
	for x in range(1, size.x - 1):
		_put(Vector3i(o.x + x, size.y - 1, fz + 1), Color("c7362f"), 0.02)  # sign board
	_block(o, Vector3i(size.x, size.y, size.z + 1))


func _house(o: Vector3i, size: Vector3i, wall: Color, roof: Color) -> void:
	var mid := size.x / 2
	var fz := o.z + size.z - 1
	var windows := {}
	for wx in [1, size.x - 3]:
		for dx in range(2):
			for y in range(2, 4):
				windows[Vector3i(o.x + wx + dx, y, fz)] = true
	var holes := func(x: int, y: int) -> bool:
		return (x >= mid - 1 and x <= mid and y <= 3) or windows.has(Vector3i(o.x + x, y, fz))
	_walls(o, size, wall, holes)
	for w in windows:
		_put(w, Color("9fd3e6"), 0.03)
	_roof(o, size, roof)
	_block(o, size)


func _tree(p: Vector2i) -> void:
	var h := _rng.randi_range(5, 8)
	for y in range(h):
		_put(Vector3i(p.x, y, p.y), WOOD)
	var r := _rng.randf_range(2.8, 3.8)
	var ri := int(ceil(r))
	for x in range(-ri, ri + 1):
		for y in range(-ri, ri + 1):
			for z in range(-ri, ri + 1):
				var d := Vector3(x, y * 1.2, z).length() + _rng.randf_range(-0.6, 0.4)
				if d <= r:
					_put(Vector3i(p.x + x, h + y, p.y + z), LEAF[_rng.randi() % 4], 0.08)
	_block(Vector3i(p.x, 0, p.y), Vector3i(1, h, 1))


func _rock(p: Vector2i) -> void:
	var r := _rng.randf_range(1.8, 2.8)
	var ri := int(ceil(r))
	for x in range(-ri, ri + 1):
		for y in range(0, ri + 1):
			for z in range(-ri, ri + 1):
				if Vector3(x, y * 1.4, z).length() + _rng.randf_range(-0.5, 0.3) <= r:
					_put(Vector3i(p.x + x, y, p.y + z), STONE.darkened(_rng.randf_range(0.0, 0.2)), 0.02)
	_block(Vector3i(p.x - ri, 0, p.y - ri), Vector3i(ri * 2 + 1, ri, ri * 2 + 1))


func _fence_line(a: Vector2i, b: Vector2i) -> void:
	for x in range(a.x, b.x + 1):
		if x % 3 == 0:
			for y in range(3):
				_put(Vector3i(x, y, a.y), WOOD)
		_put(Vector3i(x, 1, a.y), WOOD.lightened(0.1))
	_block(Vector3i(a.x, 0, a.y), Vector3i(b.x - a.x + 1, 2, 1))


func _flush(root: Node3D) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * S
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.92
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = _pos.size()
	for i in _pos.size():
		mm.set_instance_transform(i, Transform3D(Basis(), _pos[i]))
		mm.set_instance_color(i, _col[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Voxels"
	mmi.multimesh = mm
	root.add_child(mmi)
	var sign := Label3D.new()
	sign.name = "StoreSign"
	sign.text = "SARI-SARI STORE"
	sign.font_size = 64
	sign.outline_size = 12
	sign.pixel_size = 0.008
	sign.modulate = Color("fff4d6")
	sign.position = Vector3(0.0, 2.75, -4.47)
	root.add_child(sign)


func _colliders(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Blockers"
	body.collision_layer = 1
	root.add_child(body)
	var ground := CollisionShape3D.new()
	var gs := BoxShape3D.new()
	gs.size = Vector3(HALF * 2 * S, 1.0, HALF * 2 * S)
	ground.shape = gs
	ground.position = Vector3(0, -0.5, 0)
	body.add_child(ground)
	var edge := HALF * S
	for e in [Vector3(edge + 0.5, 2, 0), Vector3(-edge - 0.5, 2, 0), Vector3(0, 2, edge + 0.5), Vector3(0, 2, -edge - 0.5)]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1, 4, edge * 2 + 2) if absf(e.x) > 0.1 else Vector3(edge * 2 + 2, 4, 1)
		cs.shape = bs
		cs.position = e
		body.add_child(cs)
	for a in _blockers:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = a.size
		cs.shape = bs
		cs.position = a.get_center()
		body.add_child(cs)
