extends TestCase
## FogMap: the forest map shows only the ground the players have walked near, and starts dark every trip.

const O := ExpeditionRules.ORIGIN


func test_starts_dark() -> void:
	var f := FogMap.new()
	assert_true(not f.is_seen(O))
	assert_eq(f.size(), 0)


func test_reveals_a_circle_around_the_player() -> void:
	var f := FogMap.new()
	assert_true(f.reveal(O) > 0)
	assert_true(f.is_seen(O))
	assert_true(f.is_seen(O + Vector3(FogMap.REVEAL - FogMap.CELL, 0, 0)), "inside the reach")
	assert_true(not f.is_seen(O + Vector3(FogMap.REVEAL + FogMap.CELL, 0, 0)), "beyond the reach")
	assert_true(not f.is_seen(O + Vector3(FogMap.REVEAL * 0.8, 0, FogMap.REVEAL * 0.8)), "a circle, not a square")


func test_walking_paints_more_and_standing_still_paints_nothing() -> void:
	var f := FogMap.new()
	f.reveal(O)
	assert_eq(f.reveal(O), 0, "the same spot: nothing new")
	var before := f.size()
	assert_true(f.reveal(O + Vector3(0, 0, -6)) > 0)
	assert_true(f.size() > before)
	assert_true(f.is_seen(O + Vector3(0, 0, -6 - FogMap.REVEAL + FogMap.CELL)))


func test_a_new_trip_is_dark_again() -> void:
	var f := FogMap.new()
	f.reveal(O)
	f.clear()
	assert_true(not f.is_seen(O))


func test_negative_coordinates_land_in_the_right_square() -> void:
	assert_eq(FogMap.cell_of(Vector2(-0.1, -0.1)), Vector2i(-1, -1))
	assert_eq(FogMap.cell_of(Vector2(0.1, 2.9)), Vector2i(0, 0))
	assert_eq(FogMap.center(Vector2i(-1, 0)), Vector2(-1.5, 1.5))
