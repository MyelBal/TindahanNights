extends TestCase
## Chapter 6, "Our First Noche Buena": the script's shape and rules (the stage itself needs the autoloads: look at it).

const PATH := "res://data/memory_chapter6.json"
const MAX_LINE := 80


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _all_lines(data: Dictionary) -> Array:
	var out: Array = []
	for b in data.beats:
		out.append_array(b.get("lines", []))
		for o in b.get("options", []):
			out.append_array(o.get("lines", []))
	return out


func test_header_is_the_signed_one() -> void:
	var d := _data()
	assert_eq(str(d.title), "Memory 5")
	assert_eq(str(d.subtitle), "Our First Noche Buena")
	assert_eq(int(d.unlock_after_night), 6)
	assert_eq(int(d.reward_money), 600)
	assert_true(not FileAccess.get_file_as_string(PATH).contains("PLACEHOLDER"), "no placeholder left")


func test_beats_follow_the_story_order() -> void:
	var kinds: Array = []
	for b in _data().beats:
		kinds.append(str(b.kind))
	assert_eq(kinds, ["narrate", "walk_together", "choice", "dialogue",
		"timed_press", "timed_press", "timed_press", "timed_press", "timed_press",
		"together", "look", "narrate", "choice", "together", "dialogue", "narrate"])


func test_dawns_come_first_then_midnight() -> void:
	var beats: Array = _data().beats
	for i in beats.size():
		assert_eq(str(beats[i].set), "simbang_gabi" if i < 11 else "noche_buena", "beat %d" % i)


func test_every_line_is_short() -> void:
	for l in _all_lines(_data()):
		var text := str(l.text) if l is Dictionary else str(l)
		assert_true(text.length() <= MAX_LINE, "over %d characters: %s" % [MAX_LINE, text])


func test_every_choice_has_two_or_three_options_with_replies() -> void:
	var choices := 0
	for b in _data().beats:
		if str(b.kind) != "choice":
			continue
		choices += 1
		var opts: Array = b.options
		assert_true(opts.size() >= 2 and opts.size() <= 3, "2-3 options")
		for o in opts:
			assert_true(str(o.label) != "" and (o.lines as Array).size() > 0, "%s answers" % o.label)
	assert_eq(choices, 2, "the stall and the gift")


func test_the_five_folds_add_one_point_each_and_take_turns() -> void:
	var points: Array = []
	var roles: Array = []
	for b in _data().beats:
		if str(b.kind) == "timed_press":
			points.append(int(b.point))
			roles.append(str(b.role))
	assert_eq(points, [0, 1, 2, 3, 4])
	assert_eq(roles, ["him", "her", "him", "her", "him"], "they make it together")


func test_it_is_due_after_chapter_four_without_the_monthsary() -> void:
	assert_eq(ChapterRules.chapter_due({"day": 6, "memories": [1, 2, 3, 4]}, [2, 3, 4, 5, 6]), 6)
