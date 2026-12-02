extends TestCase
## FogRules and TownMist: the mist rolls in through the build phase, lifts a little when the waves start (the
## sources show), and by morning leaves the town clear under a hazy horizon; its banks ring the store land.


func _night(prep: int) -> Dictionary:
	return {"phase": "night", "night": {"prep": prep}}


const CAVE := 40.0      # a cave from the usual night camera
const FIELDS := 60.0    # the fields and hills beyond the town's edge
const HORIZON := 110.0


func test_the_caves_are_lost_in_the_build_phase_and_show_in_the_fight() -> void:
	var build := FogRules.target(_night(90))
	var fight := FogRules.target(_night(0))
	assert_true(FogRules.hidden(build, CAVE) > 0.45, "build %s" % FogRules.hidden(build, CAVE))
	var f := FogRules.hidden(fight, CAVE)
	assert_true(f > 0.15 and f < FogRules.hidden(build, CAVE) * 0.7, "fight %s" % f)
	assert_true(float(build.mist) > float(fight.mist))


func test_the_morning_is_clear_up_close_light_on_the_fields_heavy_at_the_horizon() -> void:
	var day := FogRules.target({"phase": "day"})
	assert_true(FogRules.hidden(day, 20.0) < 0.01, "town")
	var fields := FogRules.hidden(day, FIELDS)
	assert_true(fields > 0.05 and fields < 0.4, "fields %s" % fields)
	assert_true(FogRules.hidden(day, HORIZON) > 0.85, "horizon")
	assert_true(float(day.mist) < float(FogRules.target({"phase": "dawn"}).mist))


func test_the_player_and_the_store_stay_clear_even_in_the_thickest_mist() -> void:
	assert_almost(FogRules.hidden(FogRules.BUILD, 10.0), 0.0)


func test_no_town_mist_in_the_forest_or_on_the_menu() -> void:
	for ph in ["expedition", "menu", ""]:
		var l := FogRules.target({"phase": ph})
		assert_almost(float(l.density), 0.0, 0.001, ph)
		assert_almost(float(l.mist), 0.0, 0.001, ph)


func test_it_rolls_in_slowly_and_lifts_quicker() -> void:
	var thick := float(FogRules.step(FogRules.DAY, FogRules.BUILD, 2.0).mist) - float(FogRules.DAY.mist)
	var thin := float(FogRules.BUILD.mist) - float(FogRules.step(FogRules.BUILD, FogRules.DAY, 2.0).mist)
	assert_true(thick > 0.0 and thin > thick, "in %s, out %s" % [thick, thin])
	var l: Dictionary = FogRules.NONE
	for i in 60 * 20:   # 20 s at 60 fps: most of the way there
		l = FogRules.step(l, FogRules.BUILD, 1.0 / 60.0)
	assert_true(float(l.density) > 0.9 * float(FogRules.BUILD.density), str(l))


func test_the_ring_goes_all_the_way_round_the_store_land() -> void:
	var pts := TownMist.ring_points()
	assert_true(pts.size() > 30, str(pts.size()))
	for i in pts.size():
		var p: Vector2 = pts[i]
		assert_true(p.length() > TerrainRules.TOWN_HALF, "inside the town: %s" % p)
		var gap := p.distance_to(pts[(i + 1) % pts.size()])
		assert_true(gap < TownMist.RING_STEP * 1.5, "gap %s at %s" % [gap, p])
	# Every side of the store has mist.
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var near := pts.filter(func(p: Vector2) -> bool: return p.normalized().dot(dir) > 0.95)
		assert_true(not near.is_empty(), str(dir))
