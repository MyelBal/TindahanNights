extends TestCase

const Mesher := preload("res://scripts/voxel_mesher.gd")


func _faces(m: ArrayMesh) -> int:
	var total := 0
	for s in m.get_surface_count():
		total += m.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 6
	return total


func test_single_voxel_has_six_faces() -> void:
	var v := Mesher.new()
	v.add(Vector3i.ZERO, Color.RED)
	var meshes: Array = v.build_chunks(0.25)
	assert_eq(meshes.size(), 1)
	assert_eq(_faces(meshes[0]), 6)
	assert_eq(meshes[0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size(), 24)


func test_two_adjacent_voxels_hide_shared_faces() -> void:
	var v := Mesher.new()
	v.add(Vector3i(0, 0, 0), Color.RED)
	v.add(Vector3i(1, 0, 0), Color.RED)
	assert_eq(_faces(v.build_chunks(0.25)[0]), 10)


func test_face_normal_points_out() -> void:
	var v := Mesher.new()
	v.add(Vector3i.ZERO, Color.RED)
	var arr: Array = v.build_chunks(1.0)[0].surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in verts.size():
		var center_to_v := verts[i] - Vector3(0.5, 0.5, 0.5)
		assert_true(center_to_v.dot(normals[i]) > 0.0, "normal %d points inward" % i)


func test_winding_is_clockwise_from_outside() -> void:
	# Godot treats clockwise triangles (seen from the front) as front faces.
	var v := Mesher.new()
	v.add(Vector3i.ZERO, Color.RED)
	var arr: Array = v.build_chunks(1.0)[0].surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t in range(0, idx.size(), 3):
		var a := verts[idx[t]]
		var b := verts[idx[t + 1]]
		var c := verts[idx[t + 2]]
		var n := (b - a).cross(c - a)
		assert_true(n.dot(normals[idx[t]]) < 0.0, "triangle %d is counter-clockwise" % (t / 3))


func test_ao_corner_with_two_sides_is_darkest() -> void:
	assert_eq(Mesher.ao_level(true, true, false), 3)
	assert_eq(Mesher.ao_level(true, false, true), 2)
	assert_eq(Mesher.ao_level(false, false, true), 1)
	assert_eq(Mesher.ao_level(false, false, false), 0)


func test_ao_darkens_floor_next_to_wall() -> void:
	var v := Mesher.new()
	v.add(Vector3i(0, 0, 0), Color.WHITE)  # floor
	v.add(Vector3i(1, 1, 0), Color.WHITE)  # wall block beside, one up
	var arr: Array = v.build_chunks(1.0)[0].surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var near_wall := 1.0
	var far := 0.0
	for i in verts.size():
		if is_equal_approx(verts[i].y, 1.0) and verts[i].x < 1.01 and verts[i].x > -0.01 and absf(verts[i].z - 0.5) > 0.4:
			if is_equal_approx(verts[i].x, 1.0):
				near_wall = minf(near_wall, cols[i].r)
			else:
				far = maxf(far, cols[i].r)
	assert_true(near_wall < far, "floor corner by wall %f should be darker than %f" % [near_wall, far])


func test_chunking_splits_far_voxels() -> void:
	var v := Mesher.new()
	v.add(Vector3i(0, 0, 0), Color.RED)
	v.add(Vector3i(40, 0, 0), Color.RED)
	assert_eq(v.build_chunks(0.25, 32).size(), 2)


func test_a_model_around_the_origin_is_one_mesh() -> void:
	var m = Mesher.new()
	for c in [Vector3i(-1, 0, -1), Vector3i(0, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)]:
		m.add(c, Color.WHITE)
	assert_eq(m.build_chunks(0.1, 4096).size(), 1, "one mesh, not one per quadrant")
	assert_eq(m.build_chunks(0.1, 1).size(), 4, "small chunks still split")


func test_town_is_identical_on_every_peer() -> void:
	var a := Node3D.new()
	var b := Node3D.new()
	var ta := TownBuilder.new()
	var tb := TownBuilder.new()
	ta.build(a)
	tb.build(b)
	assert_eq(ta.grass_points.size(), tb.grass_points.size())
	assert_eq(a.get_node("Blockers").get_child_count(), b.get_node("Blockers").get_child_count())
	assert_eq(ta._m.count(), tb._m.count())
	assert_eq(ta.house_nodes.size(), TownBuilder.HOUSES.size())   # each house its own mesh, to crumble alone
	for hn in ta.house_nodes:
		var vox: Dictionary = hn.get_meta("voxels")
		assert_true(vox.size() > 500, "a whole house")
		assert_true(not ta._m.has(vox.keys()[0]), "not also in the town mesh")
	a.free()
	b.free()


func test_character_has_animation_joints() -> void:
	for id in ["him", "her"]:
		var m: Node3D = CharacterBuilder.build(id)
		for path in ["LegL", "LegR", "Torso", "Torso/ArmL", "Torso/ArmR", "Torso/ArmR/Gun", "Torso/Head"]:
			assert_true(m.has_node(path), "%s missing %s" % [id, path])
		m.free()



func test_tower_pads_sit_beside_lanes() -> void:
	var root := Node3D.new()
	var t := TownBuilder.new()
	t.build(root)
	assert_true(t.pads.size() >= 10, "only %d pads" % t.pads.size())
	for p in t.pads:
		assert_true(LaneMap.dist_to_lanes(p) >= 1.5, "pad on the path at %s" % str(p))
		assert_true(LaneMap.dist_to_lanes(p) <= 3.5, "pad too far from any lane at %s" % str(p))
	root.free()


func test_lanes_start_at_edge_and_end_at_store() -> void:
	for lane in LaneMap.LANES:
		var p := LaneMap.path(lane)
		var start := p[0]
		assert_true(absf(start.x) > 21.0 or absf(start.z) > 21.0, lane + " starts inside the map")
		var end := p[p.size() - 1]
		assert_true(absf(end.x) < 6.5 and end.z < -3.0 and end.z > -14.0, lane + " does not end at the store")


func test_build_mesh_is_the_whole_model_in_one_mesh() -> void:
	var m := VoxelMesher.new()
	assert_eq(m.build_mesh(0.1).get_surface_count(), 0, "no voxels: an empty mesh, not an error")
	for x in range(-3, 3):
		m.add(Vector3i(x, 0, x), Color.RED)
	var mesh := m.build_mesh(0.1)
	assert_eq(mesh.get_surface_count(), 1, "one surface for voxels on both sides of the origin")
	assert_eq(mesh.surface_get_array_len(0), 6 * 6 * 4, "every face of the six voxels")
