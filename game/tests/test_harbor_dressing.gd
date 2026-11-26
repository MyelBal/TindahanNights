extends TestCase
## Harbor town's dressing (#35 step 5c): stalls and lantern poles stand only where nothing else may need the
## ground (lanes, tower pads, the store lot, houses, props), the same on every peer, and the dressing builds.


func test_stalls_and_poles_keep_off_lanes_pads_lot_and_houses() -> void:
	var stalls := HarborDressing.stall_spots()
	var poles := HarborDressing.pole_spots(stalls)
	assert_true(stalls.size() >= 3, "a night market: %d stalls" % stalls.size())
	assert_true(poles.size() >= 8, "lantern poles: %d" % poles.size())
	var pads := LaneMap.pad_candidates()
	for p in stalls + poles:
		var at := Vector3(p.x, 0, p.y)
		assert_true(LaneMap.dist_to_lanes(at) >= 2.2, "%s keeps off the lanes" % p)
		assert_true(not StoreLayout.MAX_RECT.has_point(p), "%s keeps off the store lot" % p)
		for pad in pads:
			assert_true(Vector2(pad.x, pad.z).distance_to(p) >= 1.6, "%s keeps off pad %s" % [p, pad])
		for h in TownBuilder.HOUSES:
			var r := Rect2(Vector2(h.origin.x, h.origin.z) * TownBuilder.S, Vector2(h.size.x, h.size.z) * TownBuilder.S)
			assert_true(not r.has_point(p), "%s is not inside a house" % p)
	for st in stalls:
		for po in poles:
			assert_true(st.distance_to(po) >= 2.6, "a pole is not in a stall")


func test_the_spots_are_the_same_every_time() -> void:
	assert_eq(HarborDressing.stall_spots(), HarborDressing.stall_spots())


func test_lantern_strings_join_near_poles_once() -> void:
	var poles: Array[Vector2] = [Vector2(0, 0), Vector2(5, 0), Vector2(10, 0), Vector2(40, 0)]
	var pairs := HarborDressing.strings(poles)
	assert_true(pairs.has(Vector2i(0, 1)) and pairs.has(Vector2i(1, 2)))
	for pr in pairs:
		assert_true(pr.x < pr.y)
		assert_true(pr.y != 3, "the far pole gets no string longer than STRING_MAX")
	var seen := {}
	for pr in pairs:
		assert_true(not seen.has(pr), "no pair twice")
		seen[pr] = true


func test_the_dressing_builds_with_glowing_lanterns_under_the_cap() -> void:
	var d := HarborDressing.new()
	d.build()
	var meshes := d.find_children("*", "MeshInstance3D", false, false)
	var multis := d.find_children("*", "MultiMeshInstance3D", false, false)
	assert_true(meshes.size() > 0, "voxel parts")
	assert_eq(multis.size(), 2, "lanterns and ropes")
	var lanterns: MultiMeshInstance3D = multis[0]
	assert_true(lanterns.multimesh.instance_count > 30, "lanterns: %d" % lanterns.multimesh.instance_count)
	var mat: StandardMaterial3D = (lanterns.multimesh.mesh as BoxMesh).material
	assert_true(mat.emission_energy_multiplier <= TowerModels.GLOW_CAP, "a lantern glows, it does not bloom white")
	d.free()
