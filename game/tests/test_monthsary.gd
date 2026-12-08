extends TestCase

const NINTH := {"year": 2026, "month": 12, "day": 9}


func _town(night: int, town := "barangay") -> Dictionary:
	return {"town": town, "day": night, "town_day0": 1, "phase": "day"}


func test_only_the_ninth_counts() -> void:
	assert_true(not MonthsaryRules.is_ninth({"year": 2026, "month": 12, "day": 8}))
	assert_true(MonthsaryRules.is_ninth(NINTH))
	assert_true(not MonthsaryRules.is_ninth({"year": 2026, "month": 12, "day": 10}))
	assert_true(not MonthsaryRules.is_ninth({}), "no date, no celebration")


func test_alone_then_together_in_one_month() -> void:
	var s := _town(3)
	assert_eq(MonthsaryRules.due(s, NINTH, false), ["2026-12"])
	assert_true(MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_eq(MonthsaryRules.due(s, NINTH, false), [], "alone twice: nothing")
	assert_eq(MonthsaryRules.due(s, NINTH, true), ["2026-12", "2026-12+"], "together still plays once")
	assert_true(MonthsaryRules.celebrate(s, ["2026-12", "2026-12+"]))
	assert_eq(MonthsaryRules.due(s, NINTH, true), [])


func test_together_first_then_alone_is_nothing() -> void:
	var s := _town(3)
	MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, true))
	assert_eq(MonthsaryRules.due(s, NINTH, false), [])
	assert_eq(MonthsaryRules.due(s, NINTH, true), [])


func test_twice_in_a_row_and_the_next_month() -> void:
	var s := _town(3)
	assert_true(MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, false)))
	assert_true(not MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, false)), "nothing new the second time")
	assert_eq(MonthsaryRules.due(s, {"year": 2027, "month": 1, "day": 9}, false), ["2027-01"])
	assert_eq(MonthsaryRules.due(s, {"year": 2027, "month": 1, "day": 9}, true), ["2027-01", "2027-01+"])


func test_the_games_own_ninth_is_the_barangays() -> void:
	var s := _town(9)
	assert_eq(MonthsaryRules.due(s, {}, false), ["game"])
	assert_eq(MonthsaryRules.due(s, {}, true), ["game", "game+"])
	assert_eq(MonthsaryRules.due(_town(9, "harbor"), {}, true), [], "night 9 in the harbor is not it")
	assert_eq(MonthsaryRules.due(_town(8), {}, true), [])
	var menu := _town(9)
	menu.phase = "menu"
	assert_eq(MonthsaryRules.due(menu, {}, false), [], "not on the title")


func test_an_old_save_with_none_of_the_keys() -> void:
	var s := {"day": 9}
	assert_eq(MonthsaryRules.due(s, NINTH, false), ["2026-12"])
	s.monthsary_seen = "broken"
	assert_eq(MonthsaryRules.due(s, NINTH, false), ["2026-12"], "a wrong type counts as none")
	assert_true(MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_eq(s.monthsary_seen, ["2026-12"])


func test_celebrate_hangs_one_lantern_only() -> void:
	var s := {}
	assert_true(MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_true(not MonthsaryRules.celebrate(s, ["2026-12"]))
	assert_true(MonthsaryRules.celebrate(s, ["2026-12", "2026-12+"]))
	assert_eq(s.story_keepsakes, ["lantern"])
	assert_true(not MonthsaryRules.celebrate({}, []), "no keys, no lantern")


func test_together_means_two_peers() -> void:
	assert_true(not MonthsaryRules.is_together({}))
	assert_true(not MonthsaryRules.is_together({"peers": [1]}))
	assert_true(MonthsaryRules.is_together({"peers": [1, 2]}))


# The gift (the capsule memory) is a date, not a chapter: it plays on a real ninth whatever the progress.
func test_the_gift_is_due_on_the_ninth_with_nothing_seen() -> void:
	var s := {"day": 1, "memories": []}
	assert_eq(MonthsaryRules.capsule_due(s, NINTH, false, true), ["2026-12"])
	assert_eq(MonthsaryRules.capsule_due({}, NINTH, true, true), ["2026-12", "2026-12+"], "an old save has no list")


func test_the_gift_is_only_the_real_ninth() -> void:
	for day in [8, 10]:
		assert_eq(MonthsaryRules.capsule_due(_town(3), {"year": 2026, "month": 12, "day": day}, true, true), [])
	assert_eq(MonthsaryRules.capsule_due(_town(9), {}, true, true), [], "the game's own ninth night is not the date")


func test_no_capsule_no_gift() -> void:
	assert_eq(MonthsaryRules.capsule_due(_town(3), NINTH, true, false), [])


func test_the_gift_alone_then_together_plays_twice() -> void:
	var s := _town(3)
	assert_true(MonthsaryRules.mark_capsule(s, MonthsaryRules.capsule_due(s, NINTH, false, true)))
	assert_eq(MonthsaryRules.capsule_due(s, NINTH, false, true), [], "once a month alone")
	assert_true(MonthsaryRules.mark_capsule(s, MonthsaryRules.capsule_due(s, NINTH, true, true)))
	assert_eq(MonthsaryRules.capsule_due(s, NINTH, true, true), [])
	assert_eq(MonthsaryRules.capsule_due(s, {"year": 2027, "month": 1, "day": 9}, false, true), ["2027-01"], "next month again")
	assert_eq(s.get("story_keepsakes", []), [], "the lantern belongs to the hill, not the capsule")


func test_the_gift_together_then_alone_plays_once() -> void:
	var s := _town(3)
	MonthsaryRules.mark_capsule(s, MonthsaryRules.capsule_due(s, NINTH, true, true))
	assert_eq(MonthsaryRules.capsule_due(s, NINTH, false, true), [])
	assert_true(not MonthsaryRules.mark_capsule(s, ["2026-12"]), "marked already")


func test_the_hill_seen_does_not_spend_the_gift() -> void:
	var s := _town(3)
	MonthsaryRules.celebrate(s, MonthsaryRules.due(s, NINTH, true))
	assert_eq(MonthsaryRules.capsule_due(s, NINTH, true, true), ["2026-12", "2026-12+"], "a capsule filled later still plays")


func test_eight_lanterns_mirror_and_ninth_is_the_centre() -> void:
	for i in range(1, 8):
		var p := MonthsaryRules.heart_point(i)
		var m := MonthsaryRules.heart_point(8 - i)
		assert_almost(p.x, -m.x, 0.001, "lantern %d mirrors %d" % [i, 8 - i])
		assert_almost(p.y, m.y, 0.001)
	assert_eq(MonthsaryRules.heart_point(8), Vector2.ZERO, "the ninth goes to the middle")


func test_the_heart_has_a_cleft_and_a_tip() -> void:
	var cleft := MonthsaryRules.heart_point(0)
	var tip := MonthsaryRules.heart_point(4)
	assert_almost(cleft.x, 0.0, 0.001)
	assert_almost(tip.x, 0.0, 0.001)
	var top := 0.0
	for p in MonthsaryRules.heart_half_outline():
		top = maxf(top, p.y)
		assert_true(p.y >= tip.y - 0.001, "the tip is the lowest point")
	assert_true(top - cleft.y > 0.3, "the top centre dips well below the lobes")


func test_eight_distinct_points_in_order_evenly_spaced() -> void:
	var line := _whole_outline()
	var along: Array[float] = []
	for i in 8:
		along.append(_arc_at(line, MonthsaryRules.heart_point(i)))
	var total := _length(line)
	for i in 8:
		assert_almost(along[i], total * float(i) / 8.0, total * 0.01, "lantern %d sits an eighth further round" % i)
		for j in i:
			assert_true(MonthsaryRules.heart_point(i).distance_to(MonthsaryRules.heart_point(j)) > 0.5)


func test_the_outline_passes_through_every_lantern() -> void:
	var line := _whole_outline()
	for i in 8:
		var p := MonthsaryRules.heart_point(i)
		var best := INF
		for k in line.size() - 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])))
		assert_true(best <= 0.02, "outline is %f from lantern %d" % [best, i])


func test_the_lanterns_come_to_rest_on_the_drawn_heart() -> void:
	var stage := MonthsaryStage.new()
	var seen := {}
	for i in 8:
		var at: Vector3 = stage._lantern_state(i, MonthsaryStage.DRAW_FROM)[0]
		var local := MonthsaryStage.heart_basis().inverse() * (at - MonthsaryStage.HEART_AT) / MonthsaryStage.HEART_R
		var place: int = MonthsaryRules.RELEASE_PLACES[i]
		seen[place] = true
		assert_true(Vector2(local.x, local.y).distance_to(MonthsaryRules.heart_point(place)) <= 0.02, "lantern %d is on its place" % i)
	assert_eq(seen.size(), 8, "each place gets one lantern")
	stage.free()


func test_the_camera_faces_the_heart_straight_on() -> void:
	var view := (MonthsaryStage.HEART_LOOK - MonthsaryStage.HEART_CAM).normalized()
	assert_almost(view.dot(MonthsaryStage.heart_basis().z), -1.0, 0.001)


func _whole_outline() -> PackedVector2Array:
	var half := MonthsaryRules.heart_half_outline()
	var line := half.duplicate()
	for k in range(half.size() - 2, -1, -1):
		line.append(Vector2(-half[k].x, half[k].y))
	return line


func _length(line: PackedVector2Array) -> float:
	var d := 0.0
	for k in line.size() - 1:
		d += line[k].distance_to(line[k + 1])
	return d


## How far round the closed line (from its start) the point nearest to p is.
func _arc_at(line: PackedVector2Array, p: Vector2) -> float:
	var run := 0.0
	var best := INF
	var at := 0.0
	for k in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])
		if p.distance_to(q) < best - 0.0001:
			best = p.distance_to(q)
			at = run + line[k].distance_to(q)
		run += line[k].distance_to(line[k + 1])
	return at
