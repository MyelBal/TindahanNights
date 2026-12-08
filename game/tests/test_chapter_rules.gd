extends TestCase


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/memory_chapter2.json"))


## Plays a chapter with a helpful "player": holds W and F, taps F on timed beats, picks the first option.
func _play(s: Dictionary, data: Dictionary, max_steps := 4000) -> int:
	var steps := 0
	while not s.memory.get("done", false) and steps < max_steps:
		var b := ChapterRules.beat(data, s.memory)
		var press := true
		if str(b.get("kind", "")) == "timed_press":
			press = float(s.memory.t) > float(b.get("at", 2.5)) + 0.2
		var inp := {"w": true, "f": press, "a": false, "d": false, "q": true, "e": false}
		ChapterRules.tick(s, 0.1, {"her": inp, "him": inp}, data)
		steps += 1
	return steps


func test_chapter_two_data_is_complete() -> void:
	var d := _data()
	assert_eq(d.subtitle, "The Spark")
	var sets := {}
	for b in d.beats:
		assert_true(b.has("set") and b.has("kind"), "every beat names its set and kind")
		sets[b.set] = true
	for need in ["online_class", "classroom", "school_gate", "sidewalk_sunset", "alley_gate"]:
		assert_true(sets.has(need), "chapter 2 visits " + need)


func test_chapter_two_plays_to_the_end() -> void:
	var s := {"day": 3, "memories": [1]}
	ChapterRules.start(s, 2)
	var steps := _play(s, _data())
	assert_true(s.memory.done, "finished (%d steps)" % steps)
	assert_true(steps < 3000, "in reasonable time")


func test_walk_together_needs_both() -> void:
	var data := {"beats": [{"set": "x", "kind": "walk_together", "sec": 1.0, "lines": []}]}
	var s := {}
	ChapterRules.start(s, 2)
	for i in 30:
		ChapterRules.tick(s, 0.1, {"her": {"w": true}, "him": {"w": false}}, data)
	assert_eq(float(s.memory.meter), 0.0, "one walking alone does not move the scene")
	for i in 12:
		ChapterRules.tick(s, 0.1, {"her": {"w": true}, "him": {"w": true}}, data)
	assert_true(s.memory.done)


func test_timed_press_misses_then_hits() -> void:
	var data := {"beats": [{"set": "x", "kind": "timed_press", "at": 1.0, "width": 0.5}]}
	var s := {}
	ChapterRules.start(s, 2)
	assert_eq(ChapterRules.tick(s, 0.5, {"him": {"f": true}}, data), "", "too early")
	ChapterRules.tick(s, 1.1, {"him": {}}, data)
	assert_eq(float(s.memory.t), 0.0, "missed the window: it comes again")
	ChapterRules.tick(s, 1.2, {"him": {}}, data)
	assert_eq(ChapterRules.tick(s, 0.05, {"him": {"f": true}}, data), "done")


func test_a_late_timed_press_counts_when_it_was_pressed() -> void:
	var data := {"beats": [{"set": "x", "kind": "timed_press", "at": 1.0, "width": 0.5}]}
	var s := {}
	ChapterRules.start(s, 2)
	ChapterRules.tick(s, 1.45, {"him": {}}, data)
	assert_eq(ChapterRules.tick(s, 0.1, {"him": {"f": true, "f_at": 1.3}}, data), "done", "the host is past the window, she pressed inside it")
	var s2 := {}
	ChapterRules.start(s2, 2)
	ChapterRules.tick(s2, 0.9, {"him": {}}, data)
	assert_eq(ChapterRules.tick(s2, 0.2, {"him": {"f": true, "f_at": 0.9}}, data), "", "pressed at 0.9: too early, even if it lands in the window")


func test_choice_plays_the_picked_lines() -> void:
	var s := {}
	ChapterRules.start(s, 2)
	var data := {"beats": [{"set": "x", "kind": "choice", "role": "him", "options": [
		{"label": "A", "lines": ["a1"]}, {"label": "B", "lines": ["b1", "b2"]}]}]}
	ChapterRules.tick(s, 0.7, {"him": {"d": true}}, data)
	assert_eq(int(s.memory.choice), 1)
	ChapterRules.tick(s, 0.7, {"him": {"f": true}}, data)
	assert_eq(ChapterRules.current_line(data, s.memory).text, "b1")


func test_chapter_due_after_its_night() -> void:
	assert_eq(ChapterRules.chapter_due({"day": 2, "memories": [1]}, [2, 3]), 2)
	assert_eq(ChapterRules.chapter_due({"day": 2, "memories": [1, 2]}, [2, 3]), 0, "3 waits for day 3")
	assert_eq(ChapterRules.chapter_due({"day": 3, "memories": []}, [2]), 0, "chapter 1 first")


func test_the_monthsary_is_never_due_by_night() -> void:
	assert_eq(ChapterRules.chapter_due({"day": 9, "memories": [1, 2, 3, 4]}, [2, 3, 4, 5]), 0)
	assert_eq(ChapterRules.chapter_due({"day": 6, "memories": [1, 2, 3, 4]}, [2, 3, 4, 5, 6]), 6, "6 chains from 4")
	assert_eq(ChapterRules.chapter_due({"day": 5, "memories": [1, 2, 3, 4]}, [5, 6]), 0, "6 still waits for night 6")
	assert_eq(ChapterRules.chapter_due({"day": 6, "memories": [1, 2, 3, 4, 5]}, [2, 3, 4, 5, 6]), 6, "an old save that saw 5")


func test_a_memory_over_the_closing_screen_gives_it_back() -> void:
	var s := {"day": 3, "phase": "summary"}
	ChapterRules.start(s, ChapterRules.MONTHSARY)
	assert_true(not ChapterRules.back_to_closing(s), "a chapter from dawn goes on to the next day")
	assert_eq(s.phase, "memory")
	s.memory[ChapterRules.BACK] = "summary"
	assert_true(ChapterRules.back_to_closing(s))
	assert_eq(s.phase, "summary", "the night is still to come")
	assert_eq(int(s.day), 3)


func test_the_monthsary_is_not_numbered_and_six_reads_as_five() -> void:
	var all := ChapterRules.load_all()
	assert_eq(str(all[5].title), "Happy Monthsary ♥")
	assert_eq(str(all[5].subtitle), "The ninth")
	assert_eq(str(all[6].title), "Memory 5")


func test_ai_partner_finishes_a_chapter_alone() -> void:
	var s := {"day": 2, "memories": [1]}
	ChapterRules.start(s, 2)
	var data := _data()
	var steps := 0
	while not s.memory.done and steps < 4000:
		ChapterRules.tick(s, 0.1, {"her": ChapterRules.ai_inputs("her", s.memory, data),
			"him": ChapterRules.ai_inputs("him", s.memory, data)}, data)
		steps += 1
	assert_true(s.memory.done, "AI alone plays chapter 2 through (%d steps)" % steps)
	assert_eq(s.memory.step, "done")


func test_load_all_finds_chapter_two() -> void:
	var all := ChapterRules.load_all()
	assert_true(all.has(2), "chapter 2 script loads")
	assert_true(not all.has(1), "chapter 1 is the hand-made one")


func test_every_chapter_script_is_playable() -> void:
	var all := ChapterRules.load_all()
	assert_true(all.has(3), "chapter 3 script loads")
	for ch in all:
		var data: Dictionary = all[ch]
		assert_true(str(data.get("subtitle", "")) != "", "chapter %d has a subtitle" % ch)
		for b in data.beats:
			assert_true(b.has("set") and b.has("kind"), "chapter %d: every beat names its set and kind" % ch)
			assert_true(ChapterStage.SETS.has(str(b.set)), "chapter %d: set %s is built by ChapterStage" % [ch, b.set])
		var s := {"day": ch, "memories": range(1, ch)}
		ChapterRules.start(s, ch)
		var steps := 0
		while not s.memory.done and steps < 12000:   # (a capsule nobody answers: CAPSULE_IDLE)
			ChapterRules.tick(s, 0.1, {"her": ChapterRules.ai_inputs("her", s.memory, data),
				"him": ChapterRules.ai_inputs("him", s.memory, data)}, data)
			steps += 1
		assert_true(s.memory.done, "chapter %d plays through with the AI (%d steps)" % [ch, steps])


func test_storm_chapter_ends_clearing() -> void:
	var d: Dictionary = ChapterRules.load_all()[3]
	assert_eq(d.subtitle, "The Storm")
	assert_eq(str(d.beats[d.beats.size() - 1].weather), "clearing", "the rain stops at the end")
	var said_love := false
	for b in d.beats:
		for l in b.get("lines", []):
			if l is Dictionary and str(l.text) == "I love you.":
				said_love = true
	assert_true(said_love, "he says it out loud once")


func test_tap_counts_presses_not_holding() -> void:
	var data := {"beats": [{"set": "x", "kind": "tap", "taps": 4, "lines": []}]}
	var s := {}
	ChapterRules.start(s, 4)
	for i in 10:
		ChapterRules.tick(s, 0.1, {"her": {"f": true}, "him": {"f": false}}, data)
	assert_almost(float(s.memory.meter), 0.25, 0.001, "holding F counts once")
	for i in 3:
		ChapterRules.tick(s, 0.1, {"her": {"f": false}, "him": {"f": false}}, data)
		ChapterRules.tick(s, 0.1, {"her": {"f": true}, "him": {"f": true}}, data)
	assert_true(s.memory.done, "both tapping fills the team total")


func test_capsule_beat_waits_for_f_after_its_time() -> void:
	var data := {"beats": [{"set": "x", "kind": "capsule", "sec": 2.0}]}
	var s := {}
	ChapterRules.start(s, 5)
	ChapterRules.tick(s, 1.0, {"her": {"f": true}, "him": {"f": true}}, data)
	assert_true(not s.memory.done, "too early: they are still reading")
	ChapterRules.tick(s, 1.5, {"her": {}, "him": {}}, data)
	assert_true(not s.memory.done, "nobody pressed F")
	ChapterRules.tick(s, 0.1, {"her": {"f": true}}, data)
	assert_true(s.memory.done)


func _capsule() -> Array:
	var s := {}
	ChapterRules.start(s, 5)
	return [s, {"beats": [{"set": "x", "kind": "capsule", "sec": 2.0}]}]


func test_one_reader_never_shuts_the_letter_on_the_other() -> void:
	var c := _capsule()
	var s: Dictionary = c[0]
	ChapterRules.tick(s, 2.5, {"her": {}, "him": {}}, c[1])
	for i in 100:   # he keeps pressing: still one reader
		ChapterRules.tick(s, 0.5, {"her": {}, "him": {"f": i % 2 == 0}}, c[1])
	assert_true(not s.memory.done, "she is still reading")
	assert_true(ChapterRules.waits_for_partner(s.memory, "him"))
	assert_true(not ChapterRules.waits_for_partner(s.memory, "her"))
	ChapterRules.tick(s, 0.1, {"her": {"f": true}, "him": {}}, c[1])
	assert_true(s.memory.done, "both have read it")


func test_a_partner_who_never_answers_does_not_hold_it_forever() -> void:
	var c := _capsule()
	var s: Dictionary = c[0]
	ChapterRules.tick(s, 2.5, {"her": {}, "him": {"f": true}}, c[1])
	ChapterRules.tick(s, ChapterRules.CAPSULE_WAIT - 1.0, {"her": {}, "him": {}}, c[1])
	assert_true(not s.memory.done)
	ChapterRules.tick(s, 1.5, {"her": {}, "him": {}}, c[1])
	assert_true(s.memory.done)


func test_alone_the_letter_stays_until_the_reader_goes_on() -> void:
	var c := _capsule()
	var s: Dictionary = c[0]
	for i in 600:   # ten minutes of a very long letter
		ChapterRules.tick(s, 1.0, {"her": ChapterRules.ai_inputs("her", s.memory, c[1]), "him": {}}, c[1])
	assert_true(not s.memory.done, "the AI partner never closes it")
	ChapterRules.tick(s, 0.1, {"her": ChapterRules.ai_inputs("her", s.memory, c[1]), "him": {"f": true}}, c[1])
	assert_true(s.memory.done, "and never keeps the reader waiting")


func test_square_crop_is_square() -> void:
	var img := Image.create(120, 60, false, Image.FORMAT_RGBA8)
	var sq := ChapterStage._square(img, 40)
	assert_eq(sq.get_size(), Vector2i(40, 40))


func test_christmas_has_its_own_street_not_the_monthsary_garden() -> void:
	var all := ChapterRules.load_all()
	var eve: Dictionary = all[6]
	var garden_sets := {}
	for b in all[5].beats:
		garden_sets[str(b.set)] = true
	var lights_parol := false
	for b in eve.beats:
		assert_true(not garden_sets.has(str(b.set)), "no chapter 5 set in chapter 6")
		if str(b.kind) == "together" and str(b.set) == "noche_buena":
			lights_parol = str(b.get("prompt", "")).to_lower().contains("parol")
	assert_true(lights_parol, "they light the big parol together")
