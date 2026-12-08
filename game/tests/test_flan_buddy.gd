extends TestCase
## Flan Buddy's pure rules: who she is, where it stands behind her, when it naps, where it waits at night.


func test_it_follows_the_player_with_her_look() -> void:
	assert_eq(FlanBuddy.pick_her({"1": "him", "2": "her"}), "2")
	assert_eq(FlanBuddy.pick_her({"2": "her", "1": "him"}), "2")


func test_in_solo_it_follows_the_host() -> void:
	assert_eq(FlanBuddy.pick_her({"1": "him"}), "1")
	assert_eq(FlanBuddy.pick_her({"7": "him", "1": "him"}), "1")
	assert_eq(FlanBuddy.pick_her({"5": "him"}), "5", "no host and no her: the only one there")
	assert_eq(FlanBuddy.pick_her({}), "")


func test_two_hers_pick_the_same_one_everywhere() -> void:
	assert_eq(FlanBuddy.pick_her({"9": "her", "3": "her"}), FlanBuddy.pick_her({"3": "her", "9": "her"}))


func test_it_stands_behind_her_and_to_her_right() -> void:
	var spot := FlanBuddy.anchor(Vector3(10, 0.5, 10), Vector2(0, -1))   # she walks north (-z)
	assert_almost(spot.z, 11.2, 0.001, "1.2 m behind")
	assert_almost(spot.x, 10.45, 0.001, "to her right")
	assert_almost(spot.y, 0.5, 0.001, "on her floor")
	var east := FlanBuddy.anchor(Vector3.ZERO, Vector2(1, 0))
	assert_almost(east.x, -1.2, 0.001)
	assert_almost(Vector2(east.x, east.z).length(), sqrt(1.2 * 1.2 + 0.45 * 0.45), 0.001)


func test_no_heading_still_gives_a_spot() -> void:
	var spot := FlanBuddy.anchor(Vector3.ZERO, Vector2.ZERO)
	assert_true(is_finite(spot.x) and is_finite(spot.z))
	assert_almost(Vector2(spot.x, spot.z).length(), sqrt(1.2 * 1.2 + 0.45 * 0.45), 0.001)


func test_it_never_stands_between_her_and_what_she_looks_at() -> void:
	var her := Vector3(2, 0, 2)
	var look := Vector2(0, -1)
	var in_front := Vector3(2, 0, 0.8)
	assert_true(FlanBuddy.blocks_view(her, look, in_front))
	assert_true(not FlanBuddy.blocks_view(her, look, Vector3(2, 0, 3.2)), "behind her is fine")
	assert_true(not FlanBuddy.blocks_view(her, look, Vector3(2, 0, -3)), "far ahead is fine")
	assert_true(not FlanBuddy.blocks_view(her, Vector2.ZERO, in_front), "no known look: nothing to block")
	var moved := FlanBuddy.view_safe(her, look, in_front)
	assert_true(not FlanBuddy.blocks_view(her, look, moved), "moved out of her view")
	assert_almost(Vector2(moved.x - her.x, moved.z - her.z).length(), sqrt(1.0 + 0.36), 0.001)
	assert_eq(FlanBuddy.view_safe(her, look, Vector3(2, 0, 3.2)), Vector3(2, 0, 3.2))


func test_it_naps_after_twelve_seconds_of_her_standing_still() -> void:
	assert_true(not FlanBuddy.should_nap(0.0))
	assert_true(not FlanBuddy.should_nap(11.9))
	assert_true(FlanBuddy.should_nap(12.0))
	assert_true(FlanBuddy.should_nap(60.0))


func test_it_pops_to_her_when_more_than_eight_metres_behind() -> void:
	assert_true(not FlanBuddy.should_teleport(8.0))
	assert_true(FlanBuddy.should_teleport(8.1))


func test_it_runs_faster_the_further_it_is_and_stops_when_there() -> void:
	assert_eq(FlanBuddy.run_speed(0.0, 0.05), 0.0)
	assert_true(FlanBuddy.run_speed(0.0, 1.0) > 0.0)
	assert_true(FlanBuddy.run_speed(3.0, 2.0) > FlanBuddy.run_speed(3.0, 0.5))
	assert_almost(FlanBuddy.run_speed(6.0, 30.0), 8.0, 0.001, "never faster than 8 m/s")


func test_at_night_it_waits_inside_the_store_by_the_window() -> void:
	var small := FlanBuddy.night_spot({}, false)
	assert_true(StoreNav.STORE_ZONE.has_point(Vector2(small.x, small.z)), "inside the store")
	assert_true(StoreNav.clear_at(small, FlanBuddy.BODY_R), "not inside a shelf")
	for tier in [2, 3, 4, 5]:
		var layout := StoreLayout.build(tier)
		var spot := FlanBuddy.night_spot(layout, true)
		var r: Rect2 = layout.rect
		assert_true(r.has_point(Vector2(spot.x, spot.z)), "tier %d: inside the store" % tier)
		assert_true(not StoreLayout.blocked(layout, spot), "tier %d: not inside a shelf" % tier)


func test_the_glaze_edge_is_uneven_and_stays_on_the_head() -> void:
	var lo := 9.0
	var hi := 0.0
	for i in 64:
		var t := FlanBuddy.rim_theta(TAU * float(i) / 64.0)
		lo = minf(lo, t)
		hi = maxf(hi, t)
	assert_true(hi - lo > 0.2, "the edge runs up and down")
	assert_true(lo > 0.5 and hi < 1.5, "above the equator, so it is a cap and not a shell")


func test_the_face_is_drawn_once_and_has_a_nose_and_a_mouth() -> void:
	var tex := FlanBuddy.face_texture()
	assert_true(tex == FlanBuddy.face_texture(), "one texture for every pet")
	var img := tex.get_image()
	var nose := img.get_pixel(img.get_width() / 2, int(img.get_height() * 0.667))   # 0.15 rad below the eyes
	assert_true(nose.r > 0.7 and nose.g < 0.4 and nose.a > 0.9, "a red heart nose at the middle of the face: %s" % str(nose))
	assert_true(img.get_pixel(2, 2).a < 0.05, "the corners are clear")


func test_gilding_skips_a_see_through_part_and_comes_off_again() -> void:
	var root := Node3D.new()
	var solid := MeshInstance3D.new()
	solid.mesh = BoxMesh.new()
	var face := MeshInstance3D.new()
	face.mesh = BoxMesh.new()
	var clear := StandardMaterial3D.new()
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	face.material_override = clear
	root.add_child(solid)
	root.add_child(face)
	PlushToy.gild(root, true)
	assert_true(solid.material_overlay != null, "the body turns gold")
	assert_true(face.material_overlay == null, "the drawn face does not")
	PlushToy.gild(root, false)
	assert_true(solid.material_overlay == null)
	root.free()
