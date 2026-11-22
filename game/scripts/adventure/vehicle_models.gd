class_name VehicleModels
extends RefCounted
## Voxel rides (1/16 m voxels), facing +Z like the player model: bike, motorbike, sportbike, sports car.

const V := 0.0625


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), c)


static func _wheel(m: VoxelMesher, z: int, r: int, w: int) -> void:
	for y in range(0, r * 2 + 1):
		for zz in range(-r, r + 1):
			var d := Vector2(zz, y - r).length()
			if d <= r + 0.3:
				_fill(m, Vector3i(-w, y, z + zz), Vector3i(w, y, z + zz), Color("1c1c22") if d > r - 1.2 else Color("b9bec6"))


static func build(id: String) -> Node3D:
	var root := Node3D.new()
	var m := VoxelMesher.new()
	match id:
		"bike":
			_wheel(m, -7, 4, 0)
			_wheel(m, 7, 4, 0)
			_fill(m, Vector3i(0, 5, -6), Vector3i(0, 5, 6), Color("ff5c93"))     # frame
			_fill(m, Vector3i(0, 5, 0), Vector3i(0, 11, 0), Color("ff5c93"))
			_fill(m, Vector3i(-1, 11, -2), Vector3i(1, 11, 1), Color("2b1d2e"))   # seat
			_fill(m, Vector3i(0, 6, 6), Vector3i(0, 12, 6), Color("c9ccd1"))
			_fill(m, Vector3i(-3, 12, 6), Vector3i(3, 12, 6), Color("2b1d2e"))    # handlebar
			m.add(Vector3i(0, 9, 8), Color("ffd166"))                               # basket bell
		"motor", "sportbike":
			var c := Color("d8352f") if id == "motor" else Color("3fd0ff")
			_wheel(m, -9, 5, 1)
			_wheel(m, 9, 5, 1)
			_fill(m, Vector3i(-2, 6, -8), Vector3i(2, 10, 8), c)
			_fill(m, Vector3i(-2, 11, -6), Vector3i(2, 11, 1), Color("1f1a22"))
			_fill(m, Vector3i(-4, 13, 7), Vector3i(4, 13, 7), Color("2b1d2e"))
			if id == "sportbike":
				_fill(m, Vector3i(-2, 11, 4), Vector3i(2, 15, 9), c.darkened(0.2))  # fairing
			m.add(Vector3i(0, 9, 9), Color("fff4b0"))
		_:
			var c := Color("ffd166")
			for wz in [-11, 11]:
				_wheel(m, wz, 4, 2)
				for wx in [-8, 8]:
					_fill(m, Vector3i(wx - 1, 0, wz - 4), Vector3i(wx + 1, 8, wz + 4), Color("1c1c22"))
			_fill(m, Vector3i(-8, 4, -16), Vector3i(7, 9, 16), c)
			_fill(m, Vector3i(-6, 10, -6), Vector3i(5, 13, 6), Color("2b3a55"))  # cabin glass
			_fill(m, Vector3i(-8, 6, 17), Vector3i(7, 7, 17), Color("fff4b0"))  # lights
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root
