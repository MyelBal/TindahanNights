extends TestCase
## TowerLift: towers rise out of their trapdoors at night in the order they were built, and sink again
## (last built first) once the players are back in the store.


func test_up_from_the_night_until_the_store_opens() -> void:
	for ph in ["night", "dawn", "expedition"]:
		assert_true(TowerLift.up_in(ph), ph)
	for ph in ["day", "summary", "menu"]:
		assert_true(not TowerLift.up_in(ph), ph)


func test_they_rise_in_build_order_and_sink_last_built_first() -> void:
	var up := TowerLift.delays(["7", "2", "9"], true)
	assert_true(float(up["7"]) < float(up["2"]) and float(up["2"]) < float(up["9"]))
	assert_almost(float(up["7"]), 0.0)
	var down := TowerLift.delays(["7", "2", "9"], false)
	assert_true(float(down["9"]) < float(down["2"]) and float(down["2"]) < float(down["7"]))


func test_a_big_town_still_rises_within_the_spread() -> void:
	var keys := []
	for i in 60:
		keys.append(str(i))
	var d := TowerLift.delays(keys, true)
	assert_true(float(d["59"]) <= TowerLift.MAX_SPREAD + 0.001)


func test_the_doors_open_before_the_lift_and_close_after_it() -> void:
	var early := TowerLift.at(true, TowerLift.LIFT_FROM)
	assert_true(float(early.doors) > 0.8, "doors open")
	assert_almost(float(early.lift), 0.0)
	var done := TowerLift.at(true, TowerLift.RISE_SEC)
	assert_almost(float(done.lift), 1.0)
	assert_true(not bool(done.busy))
	var mid := TowerLift.at(false, TowerLift.LIFT_DOWN * 0.5)
	assert_almost(float(mid.doors), 1.0, 0.01, "still open while it goes down")
	var shut := TowerLift.at(false, TowerLift.SINK_SEC)
	assert_almost(float(shut.lift), 0.0)
	assert_almost(float(shut.doors), 0.0)


func test_waiting_keeps_it_where_it_was() -> void:
	assert_almost(float(TowerLift.at(true, -1.0).lift), 0.0)
	assert_almost(float(TowerLift.at(false, -1.0).lift), 1.0)
