extends TestCase
## Outskirts.set_view: draw range and shadow cut on a chunk's meshes (no terrain is built here).


func _chunk(cx: int, cz: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Chunk_%d_%d" % [cx, cz]
	for tag in ["G0", "S1", "T2", "W3"]:
		var mi := MeshInstance3D.new()
		mi.name = tag
		holder.add_child(mi)
	return holder


func test_a_view_limit_shortens_the_range_and_cuts_far_shadows() -> void:
	var o := Outskirts.new()
	var near := _chunk(0, -2)    # center (8, -24): inside the shadow cut
	var far := _chunk(-5, -5)    # center (-72, -72): outside it
	Outskirts.far_m = 60.0
	o._apply_view(near)
	o._apply_view(far)
	assert_almost((near.get_node("G0") as MeshInstance3D).visibility_range_end, 60.0)
	assert_almost((near.get_node("T2") as MeshInstance3D).visibility_range_end, Outskirts.DRAW_DIST * 0.55, 0.001, "tufts keep their shorter design range")
	assert_eq((near.get_node("G0") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	assert_eq((far.get_node("G0") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq((far.get_node("S1") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	Outskirts.far_m = 0.0
	o._apply_view(far)
	assert_almost((far.get_node("G0") as MeshInstance3D).visibility_range_end, Outskirts.DRAW_DIST)
	assert_eq((far.get_node("G0") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "no limit: shadows back on")
	near.free()
	far.free()
	o.free()
