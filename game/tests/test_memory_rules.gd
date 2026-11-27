extends TestCase

const DATA := {
	"classroom": ["a", "b", "c"], "talk": [{"speaker": "him", "text": "x"}, {"speaker": "her", "text": "y"}],
	"montage": ["m1", "m2"], "bike_intro": ["b1"], "reward_money": 300,
}


func _run_ai(s: Dictionary, seconds: float) -> Array:
	var events := []
	var t := 0.0
	while t < seconds and s.memory.step != "done":
		var inputs := {"her": MemoryRules.ai_inputs("her", s.memory), "him": MemoryRules.ai_inputs("him", s.memory)}
		var ev := MemoryRules.tick(s, 0.05, inputs, DATA)
		if ev != "":
			events.append(ev)
		t += 0.05
	return events


func test_ai_can_play_the_whole_chapter() -> void:
	var s := {"money": 0}
	MemoryRules.start(s)
	var ev := _run_ai(s, 400.0)
	assert_eq(s.memory.step, "done")
	assert_true(ev.has("bike_done"))
	assert_true(ev.has("done"))
	assert_eq(s.money, 300)


func test_pen_needs_presses_in_the_window() -> void:
	var s := {"money": 0}
	MemoryRules.start(s)
	s.memory.step = "pen"
	for i in 200:
		MemoryRules.tick(s, 0.05, {"her": {"q": true}}, DATA)  # mashing: only counts inside the window
	assert_true(s.memory.pen >= 1)
	assert_true(s.memory.pen <= 10)


func test_bike_without_pedaling_goes_nowhere() -> void:
	var s := {"money": 0}
	MemoryRules.start(s)
	s.memory.step = "bike"
	for i in 100:
		MemoryRules.tick(s, 0.05, {"her": {}, "him": {}}, DATA)
	assert_eq(s.memory.bike, 0.0)


func test_press_time_takes_the_time_she_pressed_within_the_rewind() -> void:
	assert_almost(MemoryRules.press_time({"q": true}, 5.0), 5.0, 0.0001, "no time sent: judged now")
	assert_almost(MemoryRules.press_time({"q": true, "q_at": 4.8}, 5.0), 4.8, 0.0001)
	assert_almost(MemoryRules.press_time({"e_at": 4.9, "q_at": 4.7}, 5.0), 4.7, 0.0001, "the earliest key")
	assert_almost(MemoryRules.press_time({"q_at": 1.0}, 5.0), 5.0 - MemoryRules.MAX_REWIND, 0.0001, "never further back than the rewind")
	assert_almost(MemoryRules.press_time({"q_at": 9.0}, 5.0), 5.0, 0.0001, "never in the future")
	assert_almost(MemoryRules.press_time({"q_at": -3.0}, 0.1), 0.0, 0.0001, "never before the part began")
	assert_almost(MemoryRules.press_time({"f_at": 4.6}, 5.0), 5.0, 0.0001, "only the keys asked for")


func test_a_late_pen_press_counts_where_she_saw_the_ring() -> void:
	var s := {"money": 0}
	MemoryRules.start(s)
	s.memory.step = "pen"
	s.memory.t = 1.0   # she pressed at ring 1.0 (inside 0.75..1.05)
	MemoryRules.tick(s, 0.2, {"her": {}}, DATA)   # the host is at 1.2: the window has closed here
	var ev := MemoryRules.tick(s, 0.01, {"her": {"q": true, "q_at": 1.0}}, DATA)
	assert_eq(ev, "pen_hit", "judged at 1.0, not 1.21")
	assert_eq(int(s.memory.pen), 1)
	assert_eq(MemoryRules.tick(s, 0.01, {"her": {"q": true}}, DATA), "", "a press right after is inside the cooldown")


func test_a_pen_press_outside_the_window_still_misses() -> void:
	var s := {"money": 0}
	MemoryRules.start(s)
	s.memory.step = "pen"
	s.memory.t = 0.3
	assert_eq(MemoryRules.tick(s, 0.01, {"her": {"q": true, "q_at": 0.3}}, DATA), "")
	assert_eq(int(s.memory.pen), 0)
