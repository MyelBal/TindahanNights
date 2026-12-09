extends LiveCase
## The command center's Skip on a store day sends the line home first, as a day's end waits for it to: the
## customers once stood at the counter all night.


func test_skipping_a_day_sends_the_line_home() -> void:
	await open_world(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 3:
		gs.s.queue.append(StoreRules.make_customer(gs.s, rng))
	gs.touch()
	await frames(2)
	assert_eq(gs.s.queue.size(), 3)
	world.dev_action("skip", "")
	assert_eq(gs.s.queue.size(), 0, "the line went home")
	for k in gs.s.get("lines", {}):
		assert_eq((gs.s.lines[k] as Array).size(), 0, "every window's line too")
	assert_true(str(gs.s.phase) != "day", "and the day is over")
	await close_world()
