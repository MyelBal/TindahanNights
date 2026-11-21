class_name Catalog
extends RefCounted
## Products sold in the tindahan. Prices in pesos. `unlock_day` = first day the product line is available.

const ORDER := ["sardinas", "canton", "kape", "softdrinks", "pandesal", "itlog", "sabon", "bigas"]

const PRODUCTS := {
	"sardinas": {"name": "Sardinas", "price": 28, "cost": 21, "unlock_day": 1, "colors": [Color("c7362f"), Color("f2e6c8")]},
	"canton": {"name": "Pancit Canton", "price": 18, "cost": 13, "unlock_day": 1, "colors": [Color("f29b20"), Color("e23b2a")]},
	"kape": {"name": "Kape 3-in-1", "price": 10, "cost": 7, "unlock_day": 1, "colors": [Color("6b3f22"), Color("e8c07a")]},
	"softdrinks": {"name": "Softdrinks", "price": 25, "cost": 18, "unlock_day": 1, "colors": [Color("2a1a14"), Color("d8352f")]},
	"pandesal": {"name": "Pandesal", "price": 30, "cost": 22, "unlock_day": 1, "colors": [Color("d9a35b"), Color("f6efe2")]},
	"itlog": {"name": "Itlog", "price": 9, "cost": 6, "unlock_day": 2, "colors": [Color("f3e7d3"), Color("c9a77c")]},
	"sabon": {"name": "Sabon", "price": 35, "cost": 26, "unlock_day": 3, "colors": [Color("3a7bd5"), Color("f4f4f4")]},
	"bigas": {"name": "Bigas (1 kilo)", "price": 52, "cost": 42, "unlock_day": 4, "colors": [Color("efe6cf"), Color("3a8d4a")]},
}

const SHELF_MAX := 8
const CRATE_UNITS := 8


static func info(pid: String) -> Dictionary:
	return PRODUCTS[pid]


static func unlocked(day: int) -> Array[String]:
	var out: Array[String] = []
	for pid in ORDER:
		if PRODUCTS[pid].unlock_day <= day:
			out.append(pid)
	return out


## Small voxel model of one unit (1/32 m voxels), standing on y = 0, facing +Z.
static func build_model(pid: String) -> Node3D:
	var m := VoxelMesher.new()
	var c: Array = PRODUCTS[pid].colors
	var a: Color = c[0]
	var b: Color = c[1]
	match pid:
		"sardinas":
			_cyl(m, 2, 3, a)
			_cyl_band(m, 2, 1, b)
			for x in range(-2, 2):
				m.add(Vector3i(x, 3, -1), Color("c9c9c9"))
		"canton":
			_box(m, Vector3i(-3, 0, -1), Vector3i(2, 4, 0), a)
			_box(m, Vector3i(-2, 2, 1), Vector3i(1, 3, 1), b)
		"kape":
			for i in 3:
				_box(m, Vector3i(-1, i * 2, -1), Vector3i(0, i * 2 + 1, -1), a if i % 2 == 0 else b)
		"softdrinks":
			_cyl(m, 1, 6, a)
			_cyl_band(m, 1, 3, b)
			_box(m, Vector3i(-1, 7, -1), Vector3i(0, 8, 0), Color("d8d8d8"))
		"pandesal":
			_box(m, Vector3i(-3, 0, -2), Vector3i(2, 3, 1), b)
			for p in [Vector3i(-2, 1, 2), Vector3i(0, 1, 2), Vector3i(-1, 2, 2)]:
				m.add(p, a)
		"itlog":
			_box(m, Vector3i(-3, 0, -2), Vector3i(2, 0, 1), b)
			for x in [-2, 0]:
				for z in [-1, 1]:
					_box(m, Vector3i(x, 1, z - 1), Vector3i(x + 1, 2, z), a)
		"sabon":
			_box(m, Vector3i(-2, 0, -1), Vector3i(1, 2, 0), a)
			_box(m, Vector3i(-1, 1, 1), Vector3i(0, 1, 1), b)
		"bigas":
			_box(m, Vector3i(-3, 0, -2), Vector3i(2, 6, 1), a)
			_box(m, Vector3i(-3, 2, 2), Vector3i(2, 3, 2), b)
	var root := Node3D.new()
	root.name = "Product_" + pid
	for mesh in m.build_chunks(0.03125, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root


static func _box(m: VoxelMesher, from: Vector3i, to: Vector3i, col: Color) -> void:
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				m.add(Vector3i(x, y, z), col)


static func _cyl(m: VoxelMesher, r: int, h: int, col: Color) -> void:
	for x in range(-r - 1, r + 1):
		for z in range(-r - 1, r + 1):
			if Vector2(x + 0.5, z + 0.5).length() <= r + 0.6:
				for y in range(0, h + 1):
					m.add(Vector3i(x, y, z), col)


static func _cyl_band(m: VoxelMesher, r: int, y: int, col: Color) -> void:
	for x in range(-r - 1, r + 1):
		for z in range(-r - 1, r + 1):
			if Vector2(x + 0.5, z + 0.5).length() <= r + 0.6:
				m.add(Vector3i(x, y, z), col)
