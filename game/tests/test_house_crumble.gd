extends TestCase


func _house_voxels() -> Dictionary:
	var v := {}
	for x in 8:
		for y in 6:
			for z in 6:
				if x == 0 or x == 7 or z == 0 or z == 5 or y == 5:   # walls and a flat roof
					v[Vector3i(x, y, z)] = Color(1, 0.5, 0.2)
	return v


func test_a_house_breaks_into_bricks_the_same_on_every_peer() -> void:
	var v := _house_voxels()
	var a := HouseCrumble.bricks(v, 0.25)
	var b := HouseCrumble.bricks(v.duplicate(), 0.25)
	assert_true(a.size() > 10 and a.size() < v.size(), "grouped into bricks")
	assert_eq(a, b)
	for br in a:
		assert_true(br.pos.y > 0.0, "every brick starts above the ground")
	assert_true(HouseCrumble.bricks(v, 0.25, 12).size() <= 12, "thinned to the cap")


func test_the_roof_goes_first_and_the_ground_row_last() -> void:
	assert_almost(HouseCrumble.fall_delay(5.0, 5.0), 0.0)
	assert_almost(HouseCrumble.fall_delay(0.0, 5.0), HouseCrumble.SPREAD_SEC)
	assert_true(HouseCrumble.fall_delay(4.0, 5.0) < HouseCrumble.fall_delay(1.0, 5.0))


func test_a_blast_throws_bricks_outward_and_the_pit_swallows_some() -> void:
	var c := HouseCrumble.new().setup(_house_voxels(), 0.25, 3)
	var pit := Vector3(1.0, 0, 0.75)   # the middle of the little house
	c.blast(pit + Vector3(0, -1.0, 0), 4.0, pit, 1.2, 5)
	for i in 500:
		c._process(0.02)
	assert_true(c._done, "every brick came to rest")
	var gone := 0
	for b in c._bricks:
		var d := Vector2(b.at.x - pit.x, b.at.z - pit.z).length()
		if b.at.y < 0.0:
			gone += 1
			assert_true(d < 1.2 and float(b.size) < 0.01, "only inside the pit, and no longer drawn")
		else:
			assert_true(d >= 1.2, "nothing lies on the open pit")
	assert_true(gone < c._bricks.size(), "some lie around it")
	c.free()


func test_the_bricks_land_and_stay_as_rubble() -> void:
	var c := HouseCrumble.new().setup(_house_voxels(), 0.25, 3)
	for i in 400:   # 8 s at 50 fps
		c._process(0.02)
	assert_true(c._done, "every brick came to rest")
	for b in c._bricks:
		assert_true(b.at.y < 0.6, "on the ground")
	c.free()
