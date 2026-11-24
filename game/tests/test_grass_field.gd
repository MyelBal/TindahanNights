extends TestCase

const Grass := preload("res://scripts/grass_field.gd")


func test_instance_count_and_cells() -> void:
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for i in 10:
		pts.append(Vector3(i * 0.25 + 0.125, 0, 0.125))
		cols.append(Color("5b8a3a"))
	var g: Node3D = Grass.new()
	g.setup(pts, cols, 3)
	var n := 0
	for c in g.get_children():
		n += (c as MultiMeshInstance3D).multimesh.instance_count
	assert_eq(n, 30)
	assert_eq(g.get_child_count(), 1, "all ten spots in one 8 m chunk")
	var xf: Array = Grass.scatter(pts, 3, 7)
	assert_eq(xf.size(), 30)
	for i in 30:
		var o: Vector3 = xf[i].origin
		var cell := pts[i / 3]
		assert_true(absf(o.x - cell.x) <= 0.126 and absf(o.z - cell.z) <= 0.126, "blade %d outside its cell" % i)
	g.free()


func test_blade_mesh_is_small() -> void:
	var m: ArrayMesh = Grass.blade_mesh()
	assert_eq(m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), 12)  # 4 triangles
