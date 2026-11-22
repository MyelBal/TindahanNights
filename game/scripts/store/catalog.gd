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


## A supplier box for one product (about 0.44 x 0.34 x 0.38 m, standing on y = 0, label facing +Z):
## cardboard with tape, a printed label panel in the product's brand colors, the product itself as the
## picture, and its name.
static func box_model(pid: String) -> Node3D:
	var root := Node3D.new()
	var c: Array = PRODUCTS[pid].colors
	var a: Color = c[0]
	var b: Color = c[1]
	var parts := [
		[Vector3(0, 0.17, 0), Vector3(0.44, 0.34, 0.38), Color("c69a62")],          # cardboard
		[Vector3(0, 0.341, 0), Vector3(0.1, 0.004, 0.385), Color("e8d3a8")],        # tape
		[Vector3(0, 0.17, 0.191), Vector3(0.36, 0.24, 0.004), b],                   # label background
		[Vector3(0, 0.235, 0.193), Vector3(0.36, 0.07, 0.004), a],                  # brand band
		[Vector3(0, 0.06, 0.193), Vector3(0.36, 0.03, 0.004), a],                   # bottom band
		[Vector3(0.222, 0.17, 0), Vector3(0.004, 0.2, 0.26), a],                    # side print
		[Vector3(-0.222, 0.17, 0), Vector3(0.004, 0.2, 0.26), a],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = p[2]
		mat.roughness = 0.9
		bm.material = mat
		mi.mesh = bm
		mi.position = p[0]
		root.add_child(mi)
	var pic := build_model(pid)
	pic.scale = Vector3.ONE * 0.7
	pic.position = Vector3(0.0, 0.075, 0.2)
	root.add_child(pic)
	var name_l := Label3D.new()
	name_l.text = String(PRODUCTS[pid].name).get_slice(" (", 0).to_upper()
	name_l.font_size = 24
	name_l.outline_size = 0
	name_l.pixel_size = 0.0016
	name_l.modulate = Color.WHITE if a.get_luminance() < 0.6 else Color("2b1d2e")
	name_l.position = Vector3(0, 0.235, 0.197)
	root.add_child(name_l)
	return root
