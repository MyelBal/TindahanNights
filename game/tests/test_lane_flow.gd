extends TestCase


func test_new_paths_are_the_ones_opened_tonight() -> void:
	assert_eq(LaneFlow.new_lanes(1), LaneMap.lanes_for_night(1), "the first night: all new")
	for n in [2, 3, 4, 6]:
		for l in LaneFlow.new_lanes(n):
			assert_true(not LaneMap.lanes_for_night(n - 1).has(l), "%s was not open the night before" % l)
			assert_true(LaneMap.lanes_for_night(n).has(l))


func test_one_small_group_glides_to_the_store_and_repeats() -> void:
	var lanes := LaneMap.lanes_for_night(6)
	var cyc := LaneFlow.longest(lanes)
	var store: Vector3 = LaneMap.TRUNK[LaneMap.TRUNK.size() - 1]
	for lane in lanes:
		var g := LaneFlow.group(lane, 3.0, cyc)
		assert_eq(g.size(), LaneFlow.GROUP, "always the same few chevrons (no flood, no flicker)")
		for m in g:
			if float(m.alpha) > 0.0:
				assert_true(LaneMap.dist_to_lanes(m.pos) < 0.2, "on its path")
	# Moving toward the store over time, smoothly (small steps per frame).
	var lane: String = lanes[0]
	var last := INF
	var t := 0.0
	var moved := false
	var period0 := (cyc + LaneFlow.GROUP * LaneFlow.GAP) / LaneFlow.SPEED + LaneFlow.PAUSE
	while t < period0 - LaneFlow.PAUSE - 0.1:   # one run, from setting off to the store
		var m: Dictionary = LaneFlow.group(lane, t, cyc)[0]
		if float(m.alpha) > 0.0:
			var d := (m.pos as Vector3).distance_to(store)
			if last < INF:
				assert_true(d <= last + 0.01, "never jumps back mid-run")
				moved = moved or d < last
			last = d
		t += 1.0 / 60.0
	assert_true(moved, "it glides")
	# In step: at the same moment the lead chevrons of two paths are the same distance from the store.
	var period := (cyc + LaneFlow.GROUP * LaneFlow.GAP) / LaneFlow.SPEED + LaneFlow.PAUSE
	var near_store := period - LaneFlow.PAUSE - (LaneFlow.GROUP * LaneFlow.GAP + 2.0) / LaneFlow.SPEED
	var a: Dictionary = LaneFlow.group("south_w", near_store, cyc)[0]
	var b: Dictionary = LaneFlow.group("south_e", near_store, cyc)[0]
	assert_true(absf((a.pos as Vector3).distance_to(store) - (b.pos as Vector3).distance_to(store)) < 0.3, "arriving together")
	# And it repeats.
	var again: Dictionary = LaneFlow.group(lane, near_store + period, cyc)[0]
	var first: Dictionary = LaneFlow.group(lane, near_store, cyc)[0]
	assert_true((again.pos as Vector3).distance_to(first.pos) < 0.01, "every cycle the same")


func test_arrows_on_one_spot_share_one_label_and_a_new_path_wins() -> void:
	# On the trunk the in-step arrows of several paths sit together: their labels garbled each other.
	var at := {"a": Vector3(0, 0, 0), "b": Vector3(0.4, 0, 0), "c": Vector3(10, 0, 0)}
	var show := LaneFlow.labelled(at, ["b"])
	assert_eq(show, {"b": true, "a": false, "c": true})
	assert_eq(LaneFlow.labelled(at, []), {"a": true, "b": false, "c": true}, "no new path: a steady pick by name")
	assert_eq(LaneFlow.labelled({}, []), {})


func test_tonights_arrows_never_stack_two_labels() -> void:
	var lanes := LaneMap.lanes_for_night(6)
	var cyc := LaneFlow.longest(lanes)
	for t in [0.5, 4.0, 9.0, 15.0, 22.0]:
		var at := {}
		for lane in lanes:
			var m: Dictionary = LaneFlow.group(lane, t, cyc)[0]
			if float(m.alpha) > 0.0:
				at[lane] = m.pos
		var show := LaneFlow.labelled(at, LaneFlow.new_lanes(6))
		var spots: Array = []
		for lane in show:
			if show[lane]:
				for q in spots:
					assert_true((at[lane] as Vector3).distance_to(q) >= LaneFlow.LABEL_MERGE, "t=%s: %s too close" % [t, lane])
				spots.append(at[lane])
