extends TestCase
## The boss entrance camera's math: its clock, the route it flies, the spline and the arrival blend.


func test_the_flight_starts_still_and_lands() -> void:
	assert_eq(BossCamPath.travel(0.0), 0.0)
	assert_eq(BossCamPath.travel(BossCamPath.FLIGHT), 1.0)
	assert_eq(BossCamPath.blend_weight(BossCamPath.FLIGHT - BossCamPath.BLEND, BossCamPath.FLIGHT), 0.0)
	assert_eq(BossCamPath.blend_weight(BossCamPath.FLIGHT, BossCamPath.FLIGHT), 1.0, "the last frame is the gameplay camera")
	assert_eq(BossCamPath.blend_weight(BossCamPath.WAVE, BossCamPath.WAVE), 1.0)
	assert_true(absf(BossCamPath.rush(BossCamPath.FLIGHT * 0.5) - 1.0) < 0.001, "fastest in the middle")
	assert_eq(BossCamPath.rush(0.0), 0.0)
	assert_eq(BossCamPath.rush(BossCamPath.FLIGHT), 0.0)
	var last := 0.0
	for i in 60:
		var k := BossCamPath.travel(i * 0.1)
		assert_true(k >= last, "never flies backwards")
		last = k


func test_every_entrance_is_slow_enough_to_see_and_ends_before_its_timeout() -> void:
	for type in BossCamPath.CARDS:
		var show := BossCamPath.show_sec(type)
		# the finale's boss has none: the flight starts on the camera that watched him talk
		assert_true((show == 0.0) if type == "boss_sitan" else (show >= 3.5 and show <= 4.5), "%s showcase %.1f" % [type, show])
		var total := BossCamPath.total(type)
		assert_true(total >= (6.0 if type == "boss_sitan" else 8.0) and total <= (9.0 if type == "boss_sitan" else 9.0), "%s %.1f" % [type, total])
		assert_true(BossCamPath.timeout(type) >= 11.0 and BossCamPath.timeout(type) > total)


func test_the_decay_wave_waits_then_takes_the_town() -> void:
	assert_eq(DecayWave.radius(0.0), 0.0)
	assert_eq(DecayWave.radius(DecayWave.BORN), 0.0)
	var last := 0.0
	for i in 72:
		var r := DecayWave.radius(i * 0.1)
		assert_true(r >= last, "only grows")
		last = r
	# from the farthest cave (about 45 m out) across the town's far edge (26 m past the middle)
	assert_true(DecayWave.radius(BossCamPath.WAVE) >= 71.0, "%.1f" % DecayWave.radius(BossCamPath.WAVE))


func test_the_blend_ends_exactly_on_the_gameplay_camera() -> void:
	var a := Transform3D(Basis.from_euler(Vector3(0.3, 3.0, 0.0)), Vector3(1, 2, 3))
	var b := Transform3D(Basis.from_euler(Vector3(-1.0, -3.0, 0.0)), Vector3(-8, 20, 14))
	assert_true(BossCamPath.blend(a, b, 1.0) == b, "no pop")
	assert_true(BossCamPath.blend(a, b, 0.0) == a)
	var half := BossCamPath.blend(a, b, 0.5)
	assert_true(half.origin.is_equal_approx(Vector3(-3.5, 11, 8.5)))
	assert_true(absf(half.basis.get_scale().x - 1.0) < 0.001, "a rotation, not a squash")


func test_the_lane_is_read_from_where_the_boss_stands() -> void:
	for lane in LaneMap.ORDER:
		assert_eq(BossCamPath.lane_of(LaneMap.approach_point(lane) + Vector3(0.5, 0, -0.5)), lane)


func test_the_route_follows_the_lane_to_the_player() -> void:
	var path := LaneMap.path("west")
	var from := LaneMap.approach_point("west")
	var far := BossCamPath.route(from, path, path[path.size() - 1])
	assert_eq(far.size(), path.size(), "the player at the store: the whole lane but its end at the wall")
	assert_true(far[far.size() - 1].z > 0.0, "stops short of the store")
	var near := BossCamPath.route(from, path, from)
	assert_eq(near.size(), BossCamPath.MIN_LEGS + 1, "even next to the cave there is a flight")
	assert_eq(BossCamPath.route(from, PackedVector3Array(), Vector3.ZERO).size(), 1)


func test_the_spline_passes_through_every_point_without_overshoot() -> void:
	var pts := BossCamPath.route(LaneMap.approach_point("far_nw"), LaneMap.path("far_nw"), Vector3(0, 0, -3))
	var line := BossCamPath.spline(pts)
	for i in pts.size():
		assert_true(line[i * BossCamPath.SAMPLES].distance_to(pts[i]) < 0.01, "through point %d" % i)
	for p in line:
		var best := INF
		for i in pts.size() - 1:
			best = minf(best, LaneMap.seg_dist(Vector2(p.x, p.z), Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z)))
		assert_true(best < 2.5, "stays by the lane (%.1f m)" % best)


func test_along_walks_the_line_by_metres() -> void:
	var line := PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0), Vector3(10, 0, 10)])
	var cum := BossCamPath.lengths(line)
	assert_eq(cum[2], 20.0)
	assert_true(BossCamPath.along(line, cum, 0.0).is_equal_approx(Vector3.ZERO))
	assert_true(BossCamPath.along(line, cum, 15.0).is_equal_approx(Vector3(10, 0, 5)))
	assert_true(BossCamPath.along(line, cum, 25.0).is_equal_approx(Vector3(10, 0, 15)), "runs on past the end")


func test_aim_matches_a_camera() -> void:
	var dir := Vector3(0.4, 0.5, -0.7).normalized()
	var a := BossCamPath.aim(dir)
	var forward := -Basis.from_euler(Vector3(a.y, a.x, 0.0)).z
	assert_true(forward.is_equal_approx(dir))


func test_a_boss_type_gets_its_entrance_once() -> void:
	var s := {"boss_intro_seen": []}
	assert_true(StoryDirector.claim_intro(s, "boss_kapre", false), "the first Kapre")
	assert_true(not StoryDirector.claim_intro(s, "boss_kapre", false), "a second one the same night or the next")
	assert_true(StoryDirector.claim_intro(s, "boss_aswang", false), "another type has its own")
	var reloaded: Dictionary = JSON.parse_string(JSON.stringify(s))
	assert_true(not StoryDirector.claim_intro(reloaded, "boss_kapre", false), "still seen after a reload")


func test_an_old_save_gets_the_entrance() -> void:
	var s := {}
	assert_true(StoryDirector.claim_intro(s, "boss_sitan", false))
	assert_eq(s.boss_intro_seen, ["boss_sitan"])


func test_a_boss_that_arrives_during_a_cutscene_is_not_marked() -> void:
	var s := {}
	assert_true(not StoryDirector.claim_intro(s, "boss_pontianak", true))
	assert_true(StoryDirector.claim_intro(s, "boss_pontianak", false), "it gets its entrance next time")


func test_only_bosses_with_a_card_get_one_and_the_test_flag_replays_it() -> void:
	var s := {}
	assert_true(not StoryDirector.claim_intro(s, "walker", false))
	assert_true(not s.has("boss_intro_seen"))
	for type in BossCamPath.CARDS:
		assert_true(StoryDirector.claim_intro(s, type, false), type)
		assert_true(StoryDirector.claim_intro(s, type, false, true), "forced")
	assert_eq((s.boss_intro_seen as Array).size(), BossCamPath.CARDS.size(), "a forced replay is not listed twice")


func test_what_the_wave_took_comes_back() -> void:
	var wave := DecayWave.new()
	var fence := Node3D.new()
	var flying_copy := Node3D.new()
	fence.visible = false
	wave._pieces.append({"source": fence, "copy": flying_copy})
	wave.restore()
	assert_true(fence.visible, "the real thing is shown again")
	assert_true(flying_copy.is_queued_for_deletion())
	assert_eq(wave._pieces.size(), 0)
	fence.free()
	flying_copy.free()
	wave.free()
