extends TestCase


func test_a_house_smokes_then_burns() -> void:
	assert_eq(HouseHurt.stage(1.0), 0)
	assert_eq(HouseHurt.stage(0.7), 0)
	assert_eq(HouseHurt.stage(0.5), 1)
	assert_eq(HouseHurt.stage(0.2), 2)
	assert_eq(HouseHurt.stage(0.0), 0, "wrecked: its rubble neither smokes nor burns")


func test_a_bigger_blow_shows_more() -> void:
	assert_almost(HouseHurt.strength(1), 0.25)
	assert_true(HouseHurt.strength(20) < HouseHurt.strength(40))
	assert_almost(HouseHurt.strength(500), 1.0)


func test_stages_light_and_calm_puts_it_out() -> void:
	var house := Node3D.new()
	var chunk := MeshInstance3D.new()
	house.add_child(chunk)
	house.set_meta("voxels", {Vector3i.ZERO: Color.RED})
	var h := HouseHurt.new().setup(house, Rect2(0, 0, 5, 4))
	h.set_stage(1)
	assert_true(h._smoke.emitting and h._flames.is_empty())
	h.set_stage(2)
	assert_eq(h._flames.size(), HouseHurt.FLAMES.size())
	h.set_stage(2)
	assert_eq(h._flames.size(), HouseHurt.FLAMES.size(), "lit once")
	house.position = Vector3(0.2, 0, 0)
	h.calm()
	assert_true(not h._smoke.emitting and h._flames.is_empty() and h._light == null)
	assert_eq(house.position, Vector3.ZERO, "standing straight again")
	h.free()
	house.free()
