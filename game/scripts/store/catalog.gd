class_name Catalog
extends RefCounted
## Products sold in the tindahan. Prices in pesos. `unlock_day` = first day the product line is available;
## `tier` (default 1) = the store tier that first stocks it: a grown store sells more, one more shelf
## category at a time (StoreLayout.PRODUCT_CAT puts each on its category's shelf).

const ORDER := ["sardinas", "canton", "kape", "softdrinks", "pandesal", "itlog", "sabon", "bigas",
	"corned", "gatas", "chicharon", "mami", "tinapay", "juice", "shampoo", "toyo", "suka", "toothpaste", "biskwit", "patis"]

const PRODUCTS := {
	"sardinas": {"name": "Sardinas", "price": 28, "cost": 21, "unlock_day": 1, "colors": [Color("c7362f"), Color("f2e6c8")]},
	"canton": {"name": "Pancit Canton", "price": 18, "cost": 13, "unlock_day": 1, "colors": [Color("f29b20"), Color("e23b2a")]},
	"kape": {"name": "Kape 3-in-1", "price": 10, "cost": 7, "unlock_day": 1, "colors": [Color("6b3f22"), Color("e8c07a")]},
	"softdrinks": {"name": "Softdrinks", "price": 25, "cost": 18, "unlock_day": 1, "colors": [Color("2a1a14"), Color("d8352f")]},
	"pandesal": {"name": "Pandesal", "price": 30, "cost": 22, "unlock_day": 1, "colors": [Color("d9a35b"), Color("f6efe2")]},
	"itlog": {"name": "Itlog", "price": 9, "cost": 6, "unlock_day": 2, "colors": [Color("f3e7d3"), Color("c9a77c")]},
	"sabon": {"name": "Sabon", "price": 35, "cost": 26, "unlock_day": 3, "colors": [Color("3a7bd5"), Color("f4f4f4")]},
	"bigas": {"name": "Bigas (1 kilo)", "price": 52, "cost": 42, "unlock_day": 4, "colors": [Color("efe6cf"), Color("3a8d4a")]},
	# Dale
	"corned": {"name": "Corned Beef", "price": 42, "cost": 32, "unlock_day": 1, "tier": 2, "colors": [Color("b8302a"), Color("e8c34a")]},
	"gatas": {"name": "Evap Milk", "price": 32, "cost": 24, "unlock_day": 1, "tier": 2, "colors": [Color("2f6fb8"), Color("f4f4f4")]},
	"chicharon": {"name": "Chicharon", "price": 20, "cost": 14, "unlock_day": 1, "tier": 2, "colors": [Color("e07b28"), Color("8a4a1c")]},
	# Osev
	"mami": {"name": "Cup Mami", "price": 30, "cost": 22, "unlock_day": 1, "tier": 3, "colors": [Color("f4f1ea"), Color("d8352f")]},
	"tinapay": {"name": "Tasty Bread", "price": 48, "cost": 36, "unlock_day": 1, "tier": 3, "colors": [Color("c98a45"), Color("f6ead2")]},
	"juice": {"name": "Juice Pack", "price": 22, "cost": 16, "unlock_day": 1, "tier": 3, "colors": [Color("f29b20"), Color("47a35a")]},
	# PureG
	"shampoo": {"name": "Shampoo Sachet", "price": 8, "cost": 5, "unlock_day": 1, "tier": 4, "colors": [Color("8e4fc4"), Color("ff9cc2")]},
	"toyo": {"name": "Toyo", "price": 26, "cost": 19, "unlock_day": 1, "tier": 4, "colors": [Color("3a2418"), Color("d8352f")]},
	"suka": {"name": "Suka", "price": 24, "cost": 17, "unlock_day": 1, "tier": 4, "colors": [Color("e9e4d4"), Color("2fa84f")]},
	# SN Save No
	"toothpaste": {"name": "Toothpaste", "price": 55, "cost": 41, "unlock_day": 1, "tier": 5, "colors": [Color("f4f4f4"), Color("d8352f")]},
	"biskwit": {"name": "Biskwit", "price": 15, "cost": 10, "unlock_day": 1, "tier": 5, "colors": [Color("f2c94c"), Color("1f4fa8")]},
	"patis": {"name": "Patis", "price": 30, "cost": 22, "unlock_day": 1, "tier": 5, "colors": [Color("b8741a"), Color("f2e6c8")]},
}

## Each town's own goods in place of some of the barangay's, shelf for shelf (like TownRules.ROSTER for the
## creatures): the same product id, shelf, stock and model shape, with the town's name, price and colours.
## Harbor goods sell a little dearer: the harbor's nights start harder too.
const TOWN_GOODS := {
	"harbor": {
		"sardinas": {"name": "Canned Lychee", "price": 34, "cost": 26, "colors": [Color("f4e4e8"), Color("d8352f")]},
		"canton": {"name": "Misua", "price": 16, "cost": 11, "colors": [Color("f4ecd8"), Color("c8102e")]},
		"kape": {"name": "Milk Tea 3-in-1", "price": 12, "cost": 8, "colors": [Color("c89b6d"), Color("3a2418")]},
		"pandesal": {"name": "Hopia", "price": 32, "cost": 23, "colors": [Color("d9a35b"), Color("f6e7c8")]},
		"chicharon": {"name": "Dried Squid", "price": 26, "cost": 18, "colors": [Color("e8b07a"), Color("8a3a1c")]},
		"mami": {"name": "Wonton Cup", "price": 32, "cost": 24, "colors": [Color("f4f1ea"), Color("c8102e")]},
		"tinapay": {"name": "Tikoy", "price": 60, "cost": 44, "colors": [Color("f2e2b8"), Color("c8102e")]},
		"juice": {"name": "Soy Milk", "price": 20, "cost": 14, "colors": [Color("f2ead2"), Color("3a8d4a")]},
	},
}

const SHELF_MAX := 8
const CRATE_UNITS := 8

## The town the store is in now: GameState sets it from every state snapshot (host and client alike) before
## anything reads a product, so names, prices and models follow a move without each caller passing the town.
static var town := "barangay"


## A product as sold in the current town (the barangay's entry with the town's swaps over it).
static func info(pid: String) -> Dictionary:
	return _info(pid, town)


static func _info(pid: String, in_town: String) -> Dictionary:
	var swap: Dictionary = TOWN_GOODS.get(in_town, {}).get(pid, {})
	if swap.is_empty():
		return PRODUCTS[pid]
	var out: Dictionary = PRODUCTS[pid].duplicate()
	out.merge(swap, true)
	return out


## Products on sale on `day` in a store of `tier` (the sari-sari store by default).
static func unlocked(day: int, tier := 1) -> Array[String]:
	var out: Array[String] = []
	for pid in ORDER:
		if PRODUCTS[pid].unlock_day <= day and tier_of(pid) <= tier:
			out.append(pid)
	return out


## Products a store of `tier` has a shelf slot for (whatever the day).
static func for_tier(tier: int) -> Array[String]:
	var out: Array[String] = []
	for pid in ORDER:
		if tier_of(pid) <= tier:
			out.append(pid)
	return out


static func tier_of(pid: String) -> int:
	return int(PRODUCTS[pid].get("tier", 1))


## The products a store gets when it grows to `tier` (each comes with a free starter crate).
static func new_at(tier: int) -> Array[String]:
	var out: Array[String] = []
	for pid in ORDER:
		if tier_of(pid) == tier:
			out.append(pid)
	return out


## Small voxel model of one unit (1/32 m voxels), standing on y = 0, facing +Z. A copy of the product's template
## (ModelTemplates): a tray or a shelf rebuilds every unit on it at each change, and meshing them each time cost
## a few milliseconds per tap while serving on a PC, several times that on a phone.
static func build_model(pid: String) -> Node3D:
	return ModelTemplates.copy_of(_key(pid, town), _template.bind(pid, town), "root").root


## Has ModelTemplates' worker build every product of every town in the background (the save's town is known
## only once it loads), before the first day needs them. They are tiny: well under a millisecond each.
static func prebuild() -> void:
	for in_town in ["barangay"] + TOWN_GOODS.keys():
		for pid in PRODUCTS:
			ModelTemplates.queue(_key(pid, in_town), _template.bind(pid, in_town))


static func _key(pid: String, in_town: String) -> String:
	return "product:%s:%s" % [in_town, pid]


static func _template(pid: String, in_town: String) -> Dictionary:
	return {"root": _make_model(pid, in_town)}


## The town is passed in, not read from `town`: the worker builds while the main thread may move the store.
static func _make_model(pid: String, in_town: String) -> Node3D:
	var m := VoxelMesher.new()
	var c: Array = _info(pid, in_town).colors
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
		"corned":   # a tall trapezoid-ish tin with a key on top
			_cyl(m, 2, 4, a)
			_cyl_band(m, 2, 2, b)
			_box(m, Vector3i(-1, 5, 0), Vector3i(0, 5, 0), Color("c9c9c9"))
		"gatas":    # an evaporated milk can
			_cyl(m, 2, 3, b)
			_cyl_band(m, 2, 1, a)
			_cyl_band(m, 2, 3, a)
		"chicharon":   # a puffed snack bag
			_box(m, Vector3i(-2, 0, -1), Vector3i(1, 5, 1), a)
			_box(m, Vector3i(-1, 2, 2), Vector3i(0, 3, 2), b)
			_box(m, Vector3i(-2, 6, 0), Vector3i(1, 6, 0), a.darkened(0.2))
		"mami":     # a noodle cup with a lid
			_cyl(m, 2, 4, a)
			_cyl_band(m, 2, 2, b)
			_box(m, Vector3i(-2, 5, -2), Vector3i(1, 5, 1), Color("d9d9d9"))
		"tinapay":  # a sliced loaf
			_box(m, Vector3i(-3, 0, -2), Vector3i(2, 4, 1), b)
			_box(m, Vector3i(-3, 5, -2), Vector3i(2, 5, 1), a)
			_box(m, Vector3i(-1, 2, 2), Vector3i(0, 3, 2), a)
		"juice":    # a drink box with a straw
			_box(m, Vector3i(-1, 0, -1), Vector3i(1, 5, 0), a)
			_box(m, Vector3i(-1, 2, 1), Vector3i(1, 3, 1), b)
			_box(m, Vector3i(1, 6, -1), Vector3i(1, 8, -1), Color("f4f4f4"))
		"shampoo":  # a strip of sachets
			for i in 3:
				_box(m, Vector3i(-2, i * 3, 0), Vector3i(1, i * 3 + 2, 0), a if i % 2 == 0 else b)
		"toyo", "suka", "patis":   # a bottle with a cap and a label
			_cyl(m, 1, 6, a)
			_cyl_band(m, 1, 3, b)
			_box(m, Vector3i(-1, 7, -1), Vector3i(0, 8, 0), b.darkened(0.3))
		"toothpaste":   # a long box
			_box(m, Vector3i(-4, 0, -1), Vector3i(3, 1, 0), a)
			_box(m, Vector3i(-2, 1, 1), Vector3i(1, 1, 1), b)
		"biskwit":  # a biscuit pack
			_box(m, Vector3i(-3, 0, -1), Vector3i(2, 3, 0), a)
			_box(m, Vector3i(-2, 1, 1), Vector3i(1, 2, 1), b)
		_:
			_box(m, Vector3i(-2, 0, -1), Vector3i(1, 3, 1), a)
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
	var c: Array = info(pid).colors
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
	name_l.text = String(info(pid).name).get_slice(" (", 0).to_upper()
	name_l.font_size = 24
	name_l.outline_size = 0
	name_l.pixel_size = 0.0016
	name_l.modulate = Color.WHITE if a.get_luminance() < 0.6 else Color("2b1d2e")
	name_l.position = Vector3(0, 0.235, 0.197)
	root.add_child(name_l)
	return root
