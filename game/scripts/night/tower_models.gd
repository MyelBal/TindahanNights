class_name TowerModels
extends RefCounted
## Voxel towers (1/16 m voxels). Level 1 -> 2 grows and adds detail; level 3 EVOLVES into an
## otherworldly form with glowing parts. Returns {root, head, muzzle, spin: Array[Node3D]}.
## `head` turns toward the target, `muzzle` is where shots start, `spin` nodes rotate for flair.

const V := 0.0625


static func build(type: String, level: int) -> Dictionary:
	var r := {"root": Node3D.new(), "head": null, "muzzle": null, "spin": []}
	match type:
		"turret": _turret(r, level)
		"wizard": _wizard(r, level)
		"cannon": _cannon(r, level)
		_: _salt(r, level)
	return r


# ------------------------------------------------------------------ helpers

static func _node(parent: Node3D, voxel_pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = voxel_pos * V
	parent.add_child(n)
	return n


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)


static func _box(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color, jitter := 0.0) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var col := c
				if jitter > 0.0:
					col = c.darkened(float(hash(Vector3i(x, y, z)) % 100) / 100.0 * jitter)
				m.add(Vector3i(x, y, z), col)


static func _cyl(m: VoxelMesher, r: float, y0: int, y1: int, c: Color, jitter := 0.0) -> void:
	var ri := int(ceil(r))
	for x in range(-ri, ri + 1):
		for z in range(-ri, ri + 1):
			if Vector2(x, z).length() <= r:
				_box(m, Vector3i(x, y0, z), Vector3i(x, y1, z), c, jitter)


## Emissive glowing box (unshaded) so evolved parts pop at night.
static func _glow(parent: Node3D, voxel_pos: Vector3, voxel_size: Vector3, c: Color, energy := 3.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = voxel_size * V
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = energy
	bm.material = mat
	mi.mesh = bm
	mi.position = voxel_pos * V
	parent.add_child(mi)
	return mi


static func _ring(parent: Node3D, radius: float, y: float, c: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, y, 0)
	parent.add_child(pivot)
	for i in 10:
		var a := TAU * i / 10.0
		_glow(pivot, Vector3(cos(a), 0, sin(a)) * radius / V, Vector3(1.2, 1.2, 1.2), c, 4.0)
	return pivot


# ------------------------------------------------------------------ Turret -> Plasma Gatling

static func _turret(r: Dictionary, level: int) -> void:
	var stone := Color("8d8a83")
	var metal := Color("3a3f4b")
	var base := VoxelMesher.new()
	var h := 5 + level * 2
	_box(base, Vector3i(-6, 0, -6), Vector3i(5, h, 5), stone, 0.15)
	if level >= 2:
		for i in range(-6, 6, 2):
			_box(base, Vector3i(i, h + 1, -7), Vector3i(i, h + 2, -7), Color("c9b27a"))  # sandbags
			_box(base, Vector3i(i, h + 1, 6), Vector3i(i, h + 2, 6), Color("c9b27a"))
	if level == 3:
		_box(base, Vector3i(-6, 0, -6), Vector3i(5, 1, 5), Color("2a2f3a"))
	_mesh(r.root, base)
	var head := _node(r.root, Vector3(0, h + 1, 0))
	var hm := VoxelMesher.new()
	if level < 3:
		_box(hm, Vector3i(-3, 0, -3), Vector3i(2, 4, 2), metal)
		_box(hm, Vector3i(-3, 3, -3), Vector3i(2, 3, 2), Color("c7362f"))
		for bx in ([0] if level == 1 else [-2, 1]):
			_box(hm, Vector3i(bx - 1, 1, 3), Vector3i(bx, 2, 9 + level), Color("1f232b"))
		if level == 2:
			_box(hm, Vector3i(3, 0, -2), Vector3i(4, 2, 1), Color("6b7f3a"))  # ammo box
	else:
		_box(hm, Vector3i(-4, 0, -4), Vector3i(3, 5, 3), Color("20242c"))
		for i in 6:
			var a := TAU * i / 6.0
			var bx := int(round(cos(a) * 2.0))
			var by := 3 + int(round(sin(a) * 2.0))
			_box(hm, Vector3i(bx, by, 4), Vector3i(bx, by, 13), Color("2c313c"))
		_glow(head, Vector3(-0.5, 3, 14), Vector3(6, 6, 0.6), Color("3ff7ff"), 6.0)
		_glow(head, Vector3(-0.5, 6.2, 0), Vector3(8, 0.6, 8), Color("3ff7ff"), 4.0)
		r.spin.append(_ring(r.root, 0.75, (h + 5) * V, Color("3ff7ff")))
	_mesh(head, hm)
	r.head = head
	r.muzzle = _node(head, Vector3(-0.5, 2.5 if level < 3 else 3.0, 12 if level < 3 else 14))


# ------------------------------------------------------------------ Albularyo -> Anito Spirit

static func _wizard(r: Dictionary, level: int) -> void:
	var m := VoxelMesher.new()
	var head: Node3D
	if level == 1:
		_cyl(m, 4.5, 0, 16, Color("b08a55"), 0.2)          # bamboo hut tower
		_cyl(m, 6.5, 17, 18, Color("7a5134"))
		for y in range(19, 24):
			_cyl(m, 6.5 - (y - 19) * 1.3, y, y, Color("c9a35b"), 0.2)  # nipa roof
		head = _node(r.root, Vector3(0, 26, 0))
		_glow(head, Vector3.ZERO, Vector3(4, 4, 4), Color("b06bff"), 4.0)
	elif level == 2:
		_cyl(m, 5.5, 0, 26, Color("8d8a83"), 0.2)          # stone tower
		_cyl(m, 7.0, 27, 28, Color("5a4a6a"))
		for y in range(29, 36):
			_cyl(m, 7.0 - (y - 29) * 1.0, y, y, Color("6b3fa0"), 0.15)
		_box(m, Vector3i(5, 14, -1), Vector3i(6, 22, 0), Color("ffd166"))  # banner
		head = _node(r.root, Vector3(0, 39, 0))
		_glow(head, Vector3.ZERO, Vector3(5, 5, 5), Color("c58bff"), 5.0)
		r.spin.append(_ring(head, 0.45, 0.0, Color("c58bff")))
	else:
		# Anito: a carved spirit idol floating above a dark plinth, gold eyes, orbiting runes.
		_cyl(m, 5.0, 0, 3, Color("2a2234"))
		var idol := _node(r.root, Vector3(0, 8, 0))
		var im := VoxelMesher.new()
		_box(im, Vector3i(-4, 0, -3), Vector3i(3, 22, 2), Color("6b4226"), 0.25)
		_box(im, Vector3i(-5, 14, -4), Vector3i(4, 23, 3), Color("7a4c2c"), 0.2)   # big head
		_box(im, Vector3i(-3, 16, 4), Vector3i(2, 17, 4), Color("2b1a10"))        # mouth
		_box(im, Vector3i(-6, 22, -2), Vector3i(5, 24, 1), Color("ffd166"))        # crown band
		_mesh(idol, im)
		_glow(idol, Vector3(-2.5, 20.5, 4.2), Vector3(2, 1.2, 0.4), Color("ffd166"), 6.0)
		_glow(idol, Vector3(1.5, 20.5, 4.2), Vector3(2, 1.2, 0.4), Color("ffd166"), 6.0)
		for i in 4:
			_glow(idol, Vector3(0, 26 + i * 2, 0), Vector3(2.5 - i * 0.5, 2, 2.5 - i * 0.5), Color("7df9ff"), 5.0)
		r.spin.append(_ring(r.root, 0.9, 1.2, Color("ffd166")))
		r.spin.append(_ring(r.root, 0.6, 2.4, Color("7df9ff")))
		head = _node(idol, Vector3(0, 30, 0))
	_mesh(r.root, m)
	r.head = head
	r.muzzle = head


# ------------------------------------------------------------------ Lantaka -> Meteor Mortar

static func _cannon(r: Dictionary, level: int) -> void:
	var m := VoxelMesher.new()
	var bronze := Color("b8862f")
	if level == 1:
		_box(m, Vector3i(-5, 0, -5), Vector3i(4, 3, 4), Color("7a5134"))
		for wx in [-6, 5]:
			_box(m, Vector3i(wx, 0, -3), Vector3i(wx, 4, 2), Color("4b3121"))  # wheels
	elif level == 2:
		_box(m, Vector3i(-7, 0, -7), Vector3i(6, 5, 6), Color("8d8a83"), 0.2)
		for x in range(-7, 7, 3):
			_box(m, Vector3i(x, 6, -7), Vector3i(x + 1, 7, -7), Color("8d8a83"))  # battlements
	else:
		_cyl(m, 7.5, 0, 4, Color("1d1b1f"), 0.3)
		for i in 8:
			var a := TAU * i / 8.0
			_box(m, Vector3i(int(cos(a) * 7), 1, int(sin(a) * 7)), Vector3i(int(cos(a) * 7), 3, int(sin(a) * 7)), Color("ff6a1a"))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 5 if level == 1 else (7 if level == 2 else 5), 0))
	var hm := VoxelMesher.new()
	if level < 3:
		var length := 10 if level == 1 else 14
		_cyl(hm, 2.2 if level == 1 else 2.8, 0, 0, bronze)
		for z in range(-3, length):
			for x in range(-2, 3):
				for y in range(0, 4):
					if Vector2(x, y - 1.5).length() <= (2.2 if level == 1 else 2.8) - z * 0.04:
						hm.add(Vector3i(x, y, z), bronze if z % 5 != 0 else bronze.lightened(0.25))
		r.muzzle = _node(head, Vector3(0, 1.5, length))
	else:
		# Meteor mortar: fat black barrel pointing up-forward with lava cracks.
		for y in range(0, 14):
			for x in range(-4, 5):
				for z in range(-4, 5):
					var rr := Vector2(x, z).length()
					if rr <= 4.2 and rr >= 2.0:
						hm.add(Vector3i(x, y, z + y / 3), Color("26232a") if (x + y) % 4 != 0 else Color("3a2f2a"))
		for y in [3, 7, 11]:
			_glow(head, Vector3(4.3, y, y / 3.0), Vector3(0.5, 1, 3), Color("ff6a1a"), 5.0)
			_glow(head, Vector3(-4.3, y, y / 3.0), Vector3(0.5, 1, 3), Color("ff6a1a"), 5.0)
		_glow(head, Vector3(0, 13.5, 4.5), Vector3(4, 0.4, 4), Color("ffb347"), 6.0)
		r.muzzle = _node(head, Vector3(0, 14, 4.5))
	_mesh(head, hm)
	r.head = head


# ------------------------------------------------------------------ Asin Shrine -> Holy Spring

static func _salt(r: Dictionary, level: int) -> void:
	var m := VoxelMesher.new()
	if level < 3:
		var w := 5 if level == 1 else 7
		_box(m, Vector3i(-w, 0, -w), Vector3i(w - 1, 4, w - 1), Color("d9cbb0"), 0.15)  # altar
		_cyl(m, 3.0, 5, 6, Color("f7f5ef"))                                              # salt bowl
		for gx in [-w, w - 1]:
			for y in range(7, 13 + level * 2):
				m.add(Vector3i(gx, y, -w), Color("7a5134"))                               # posts
			for y in range(8, 11 + level * 2, 2):
				m.add(Vector3i(gx, y, -w + 1), Color("f3ecd8"))                           # garlic bulbs
		if level == 2:
			for y in range(17, 20):
				_box(m, Vector3i(-w - 1 + (y - 17), y, -w - 1), Vector3i(w - (y - 17), y, w - 1), Color("8c3b2a"))  # roof
	else:
		_cyl(m, 7.0, 0, 3, Color("cfe8ff"), 0.1)       # crystal basin
		_cyl(m, 5.0, 4, 4, Color("e9f7ff"))
		r.spin.append(_ring(r.root, 0.7, 0.5, Color("8fe3ff")))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 8 if level < 3 else 6, 0))
	if level == 3:
		_glow(head, Vector3(0, 0, 0), Vector3(8, 1, 8), Color("8fe3ff"), 5.0)  # glowing water
		for i in 3:
			_glow(head, Vector3(0, 6 + i * 4, 0), Vector3(2.5 - i * 0.6, 3, 2.5 - i * 0.6), Color("bff4ff"), 6.0)
	else:
		_glow(head, Vector3(0, 0, 0), Vector3(3, 0.6, 3), Color("fff8e8"), 1.5)
	r.head = head
	r.muzzle = head
