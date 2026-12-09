extends TestCase


func test_pets_never_set_down_inside_a_shelf_or_the_counter() -> void:
	StoreNav.use_layout({})
	var counter := Vector3(0.0, 0, -4.5)   # the middle of the counter footprint (z -4.75..-4.25)
	assert_true(StoreNav.inside_solid(counter))
	var spot := StoreNav.free_floor(counter, StoreNav.PET_R)
	assert_true(StoreNav.clear_at(spot, StoreNav.PET_R), "the whole pet fits there")
	assert_true(spot.distance_to(counter) < 1.2, "right beside it, not across the store")
	assert_eq(spot.y, 0.0)
	assert_true(StoreNav.FLOOR.has_point(Vector2(spot.x, spot.z)), "on the shop floor, not out on the customer side")
	var open := Vector3(-2.5, 0, -8.0)
	assert_true(StoreNav.clear_at(open, StoreNav.PET_R))
	assert_eq(StoreNav.free_floor(open, StoreNav.PET_R), open, "an open spot stays where it was put")
	var hugging := Vector3(-0.0 - 0.1, 0, -8.0)   # touching the gondola's side (x -1.25..0)
	assert_true(not StoreNav.clear_at(hugging, StoreNav.PET_R), "half inside the gondola is not free")


func test_pets_walk_to_a_walkway_they_can_reach_straight() -> void:
	StoreNav.use_layout({})
	var behind_gondola := Vector3(-0.6, 0, -10.4)
	var k := StoreNav.nearest_clear(behind_gondola)
	assert_true(StoreNav.clear_line(behind_gondola, StoreNav.NODES[k]), "no shortcut through the gondola")
	assert_true(not StoreNav.clear_line(Vector3(-2.0, 0, -8.0), Vector3(0.6, 0, -8.0)), "a line through the gondola is blocked")


func test_a_walk_never_enters_the_counter_or_a_shelf() -> void:
	assert_true(not StoreNav.step_ok(Vector3(0, 0, -5.2), Vector3(0, 0, -4.9)), "into the counter")
	assert_true(StoreNav.step_ok(Vector3(-0.6, 0, -8.0), Vector3(-0.5, 0, -8.0)), "out of a shelf is allowed")
	assert_true(StoreNav.step_ok(Vector3(-3.3, 0, -7.6), Vector3(-3.3, 0, -7.5)), "along the aisle")


func test_a_walk_crosses_the_store_walls_only_at_a_doorway() -> void:
	assert_true(not StoreNav.step_ok(Vector3(4.6, 0, -8.0), Vector3(4.9, 0, -8.0)), "through the east wall")
	assert_true(not StoreNav.step_ok(Vector3(-3.0, 0, -11.6), Vector3(-3.0, 0, -11.9)), "through the back wall")
	assert_true(StoreNav.step_ok(Vector3(4.6, 0, -5.6), Vector3(4.9, 0, -5.6)), "out of the east door")
	assert_true(StoreNav.step_ok(Vector3(-4.6, 0, -5.5), Vector3(-4.9, 0, -5.5)), "into the wing's doorway")
