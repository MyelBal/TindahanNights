extends TestCase
## FxShadows: meshes under a spawned node stop casting shadows only when asked (Smooth).


func _tree() -> Node3D:
	var root := Node3D.new()
	var a := MeshInstance3D.new()
	var b := MeshInstance3D.new()
	root.add_child(a)
	a.add_child(b)
	return root


func test_smooth_turns_every_mesh_shadow_off() -> void:
	var root := _tree()
	FxShadows.apply(root, true)
	for m in [root.get_child(0), root.get_child(0).get_child(0)]:
		assert_eq((m as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	root.free()


func test_other_levels_keep_shadows() -> void:
	var root := _tree()
	FxShadows.apply(root, false)
	assert_eq((root.get_child(0) as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	root.free()
	assert_true(not FxShadows.smooth(), "without a Game node the level is High")
