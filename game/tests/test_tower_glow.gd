extends TestCase
var _seen := 0
## User: "glowing white blobs at the towers themselves ... all must be polished". No tower part, at any
## level or branch, may emit more than TowerModels' cap (pale colors less): above it bloom turns it white.


func _max_emission(n: Node, worst: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mats := [(n as MeshInstance3D).material_override]
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			mats.append(mesh.surface_get_material(i))
		if mesh is PrimitiveMesh:
			mats.append((mesh as PrimitiveMesh).material)
		for m in mats:
			if m is StandardMaterial3D and (m as StandardMaterial3D).emission_enabled:
				var sm := m as StandardMaterial3D
				_seen += 1
				var cap := TowerModels.PALE_CAP if sm.emission.s < 0.3 else TowerModels.GLOW_CAP
				if sm.emission_energy_multiplier > cap + 0.001:
					worst.append("%s %.1f" % [n.name, sm.emission_energy_multiplier])
	for c in n.get_children():
		_max_emission(c, worst)


func test_no_tower_part_glows_white_hot() -> void:
	for t in TowerRules.ALL:
		for lv in range(0, 4):
			for br in ["a", "b"]:
				var r: Dictionary = TowerModels.build(t, lv, br)
				var worst := []
				_max_emission(r.root, worst)
				assert_eq(worst, [], "%s level %d %s" % [t, lv, br])
				(r.root as Node).free()
	assert_true(_seen > 100, "the check saw the glowing parts (%d)" % _seen)


func test_glow_energy_caps_and_keeps_low_values() -> void:
	assert_eq(TowerModels.glow_energy(Color("ff6a1a"), 6.0), TowerModels.GLOW_CAP)
	assert_eq(TowerModels.glow_energy(Color("fff8e8"), 6.0), TowerModels.PALE_CAP)
	assert_eq(TowerModels.glow_energy(Color("ff6a1a"), 0.8), 0.8)


# User: "make the canon also point or aim upwards lvl 1, 2 ... align them" with the lobbed ball.
func test_cannon_barrel_points_up_the_lob() -> void:
	for lv in [1, 2]:
		var r: Dictionary = TowerModels.build("cannon", lv, "a")
		var barrel: Node3D = r.get("barrel")
		assert_true(barrel != null, "level %d has a barrel pivot" % lv)
		assert_true(barrel.rotation.x < -0.5, "it rests pointing up")
		var muzzle: Node3D = r.muzzle
		var tip := barrel.transform * muzzle.position
		assert_true(tip.y > barrel.position.y + 0.3, "the muzzle is above the trunnions (%s)" % tip)
		(r.root as Node).free()
	var r3: Dictionary = TowerModels.build("cannon", 3, "a")
	assert_true(r3.get("barrel") == null, "the meteor mortar keeps its own fixed barrel")
	(r3.root as Node).free()


func test_lob_pitch_matches_the_arc() -> void:
	for d in [2.0, 5.0, 9.0]:
		var pitch := TowerModels.lob_pitch(d)
		assert_true(pitch > 0.6 and pitch < 1.2, "%.1f m: %.2f rad" % [d, pitch])
		# The ball's first step leaves along the barrel: slope of h*sin(pi*t) over d*t at t=0.
		assert_almost(tan(pitch), TowerModels.lob_height(d) * PI / d, 0.001)
