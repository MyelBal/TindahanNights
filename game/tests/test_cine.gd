extends TestCase


func test_mouths_move_with_the_words_then_rest() -> void:
	var open := 0
	for i in 26:
		if Cine.mouth_open(i * 0.1):
			open += 1
	assert_true(open >= 8, "flaps while the line starts (%d)" % open)
	assert_true(not Cine.mouth_open(3.0), "still once the line is said")
	assert_true(not Cine.mouth_open(1.3), "a breath mid-line")


func test_the_dialogue_camera_never_looks_through_the_listener() -> void:
	assert_true(Cine._seg_dist(Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(0, 0, 2)) < 0.01)
	assert_true(absf(Cine._seg_dist(Vector3(1, 0, 1), Vector3(0, 0, 0), Vector3(0, 0, 2)) - 1.0) < 0.01)


func test_the_lines_keep_the_real_events() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/memory_chapter1.json"))
	assert_eq(d.talk.size(), 4, "the pen talk keeps its four lines")
	assert_true(str(d.ending).begins_with("That day, we became good friends."))
