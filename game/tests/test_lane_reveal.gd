extends TestCase
## LaneReveal: a creature path is not in the ground before the night it opens; the night (or day) before, it
## is a ghost; pads along it come up with it (user: "dont lay out all paths from the very beginning").


func _s(day: int, phase: String) -> Dictionary:
	return {"day": day, "phase": phase, "towers": {}}


func test_the_first_two_paths_are_there_from_the_start_and_the_next_two_are_ghosts() -> void:
	var s := _s(1, "day")
	assert_eq(LaneReveal.revealed(s), ["south_w", "south_e"])
	assert_eq(LaneReveal.coming(s), [], "night 1 opens nothing new")
	s.phase = "night"
	assert_eq(LaneReveal.coming(s), ["west", "east"], "during night 1: night 2's paths show as ghosts")
	assert_eq(LaneReveal.state(s, "west"), "ghost")
	assert_eq(LaneReveal.state(s, "north_w"), "", "still in the ground, not even a ghost")


func test_a_path_rises_on_the_night_it_opens_and_stays() -> void:
	var s := _s(2, "day")
	assert_eq(LaneReveal.state(s, "west"), "ghost", "the morning before")
	s.phase = "night"
	assert_eq(LaneReveal.state(s, "west"), "open")
	for ph in ["dawn", "expedition"]:
		s.phase = ph
		assert_eq(LaneReveal.state(s, "west"), "open", ph)
	s.day = 3
	s.phase = "day"
	assert_eq(LaneReveal.state(s, "west"), "open", "the next day")
	assert_eq(LaneReveal.state(s, "north_w"), "", "night 3 opens nothing new: night 4's paths wait")
	s.phase = "night"
	assert_eq(LaneReveal.state(s, "north_w"), "ghost", "from night 3 on, night 4's paths show")


func test_every_path_is_open_from_night_six() -> void:
	var s := _s(6, "night")
	assert_eq(LaneReveal.revealed(s).size(), 10)
	assert_eq(LaneReveal.coming(s), [])


func test_every_path_has_an_origin_and_all_three_kinds_are_used() -> void:
	var kinds := {}
	for lane in LaneMap.ORDER:
		assert_true(LaneReveal.origin(lane) in ["cave", "thicket", "balete"], lane)
		kinds[LaneReveal.origin(lane)] = true
	assert_eq(kinds.size(), 3)


func test_each_ground_cell_belongs_to_one_path_and_rises_from_the_town_outward() -> void:
	var cells := LaneReveal.cells(0.25)
	var seen := {}
	for lane in cells:
		for c in cells[lane]:
			assert_true(not seen.has(c), "cell %s drawn twice" % c)
			seen[c] = true
	# The west path's own stretch starts where it leaves the south-west one and ends in the hills.
	var west: Dictionary = cells["west"]
	var near_town := Vector2i(floori(-10.0 / 0.25), floori(4.0 / 0.25))   # J2W, where it leaves the others
	var hills := LaneMap.approach_point("west")
	var far := Vector2i(floori(hills.x / 0.25), floori(hills.z / 0.25))
	assert_true(west.has(far) or west.has(far + Vector2i(1, 0)), "its trail out in the hills is its own")
	var at_far: float = west.get(far, west.get(far + Vector2i(1, 0), 0.0))
	assert_true(at_far > 0.9, "the hills end rises last (%.2f)" % at_far)
	if west.has(near_town):
		assert_true(float(west[near_town]) < 0.35)
	assert_true(cells["south_w"].has(Vector2i(0, 12)), "the trunk to the store is the first path's")


func test_a_pad_comes_up_with_its_path_and_a_pad_with_a_tower_never_hides() -> void:
	var keep := [TowerRules.pad_positions, TowerRules.lot_from]
	TowerRules.pad_positions = PackedVector3Array([Vector3(-15.0, 0.25, 5.4), Vector3(-6.5 + 2.4, 0.25, 13.0)])
	TowerRules.lot_from = 2
	assert_eq(LaneReveal.pad_lane(TowerRules.pad_positions[0]), "west")
	assert_eq(LaneReveal.pad_lane(TowerRules.pad_positions[1]), "south_w")
	var s := _s(1, "day")
	assert_true(not LaneReveal.pad_open(s, 0), "west is still in the ground")
	assert_true(LaneReveal.pad_open(s, 1))
	s.towers["0"] = {"type": "turret", "level": 1}
	assert_true(LaneReveal.pad_open(s, 0), "an old save's tower keeps its pad")
	s.towers.erase("0")
	s.money = 99999
	assert_eq(TowerRules.build(s, 0, "turret"), "closed", "no tower on a pad still in the ground")
	s.day = 2
	s.phase = "night"
	assert_true(LaneReveal.pad_open(s, 0))
	TowerRules.pad_positions = keep[0]
	TowerRules.lot_from = keep[1]
