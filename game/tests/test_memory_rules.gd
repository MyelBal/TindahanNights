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
