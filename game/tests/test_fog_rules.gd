extends TestCase
## FogRules: the mist rolls in through the build phase, lifts a little when the waves start (the sources show),
## and is a thin haze by morning.


func _night(prep: int) -> Dictionary:
	return {"phase": "night", "night": {"prep": prep}}


func test_thickest_in_the_build_phase_thinner_in_the_fight_thin_by_morning() -> void:
	var build := FogRules.target(_night(90))
	var fight := FogRules.target(_night(0))
	var dawn := FogRules.target({"phase": "dawn"})
	var day := FogRules.target({"phase": "day"})
	assert_true(build > fight and fight > dawn and dawn > day and day > 0.0, "%s %s %s %s" % [build, fight, dawn, day])


func test_no_town_mist_in_the_forest_or_on_the_menu() -> void:
	assert_almost(FogRules.target({"phase": "expedition"}), 0.0)
	assert_almost(FogRules.target({"phase": "menu"}), 0.0)
	assert_almost(FogRules.target({}), 0.0)


func test_it_rolls_in_slowly_and_lifts_quicker() -> void:
	var thick := FogRules.step(0.0, 1.0, 2.0)
	var thin := 1.0 - FogRules.step(1.0, 0.0, 2.0)
	assert_true(thick > 0.0 and thin > thick, "in %s, out %s" % [thick, thin])
	var level := 0.0
	for i in 60 * 20:   # 20 s at 60 fps: most of the way there
		level = FogRules.step(level, 1.0, 1.0 / 60.0)
	assert_true(level > 0.9, str(level))


func test_the_distance_fog_hides_more_of_a_far_cave_the_thicker_it_is() -> void:
	var at := func(level: float, metres: float) -> float:
		var d := FogRules.depth(level)
		return float(d.density) * clampf((metres - float(d.begin)) / (float(d.end) - float(d.begin)), 0.0, 1.0)
	var cave := 40.0   # a cave from the usual night camera
	assert_true(at.call(FogRules.BUILD, cave) > 0.4, "build")
	assert_true(at.call(FogRules.WAVES, cave) < at.call(FogRules.BUILD, cave) * 0.7, "the fight shows the sources")
	assert_true(at.call(FogRules.DAY, cave) < 0.1, "morning")
	assert_almost(at.call(FogRules.BUILD, 10.0), 0.0)   # the player and the store stay clear
