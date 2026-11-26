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


func test_heads_never_overlap() -> void:
	var ha := Vector3(0, 1.2, 0)
	var hb := Vector3(0.5, 1.25, 0.1)
	var push := Cine.apart(ha, hb, Cine.HEAD_GAP)
	var d := (hb + push) - (ha - push)
	d.y = 0.0
	assert_almost(d.length(), Cine.HEAD_GAP, 0.001)
	assert_vec_almost(Cine.apart(ha, Vector3(1.4, 1.2, 0), Cine.HEAD_GAP), Vector3.ZERO)


func test_camera_grammar_cranes_pushes_and_closes() -> void:
	var goal := Transform3D(Basis.looking_at(Vector3(0, -0.2, -1), Vector3.UP), Vector3(0, 1.6, 5))
	var target := goal.origin + (-goal.basis.z) * 4.0
	var est := Cine.grammar(goal, 0.0, 0.0, "narrate", true, 0.0)
	assert_true(est.origin.y > goal.origin.y + 3.0, "outdoors a new place opens high")
	assert_true(est.origin.z > goal.origin.z + 4.0, "...and back")
	assert_true((-est.basis.z).dot((target - est.origin).normalized()) > 0.999, "still looking at the set's subject")
	var settled := Cine.grammar(goal, Cine.EST_SEC, 0.0, "narrate", true, 0.0)
	assert_vec_almost(settled.origin, goal.origin)
	assert_vec_almost(Cine.grammar(goal, 0.0, 0.0, "narrate", false, 0.0).origin, goal.origin)
	var pushed := Cine.grammar(goal, 10.0, 20.0, "narrate", true, 0.0)
	assert_almost(pushed.origin.distance_to(goal.origin), Cine.PUSH_MAX, 0.001)
	assert_true(Cine.grammar(goal, 10.0, 5.0, "narrate", true, 5.0).origin.y > goal.origin.y + 2.5, "closing crane rises")
	assert_vec_almost(Cine.grammar(goal, 0.0, 3.0, "dialogue", true, 5.0).origin, goal.origin)
	assert_almost(Cine.establish_fov(45.0, 0.0), 57.0, 0.01)
	assert_almost(Cine.establish_fov(45.0, Cine.EST_SEC), 45.0, 0.01)


func test_mouths_follow_the_babble_voice() -> void:
	var text := "Hey. Close your eyes."
	var plan := Babble.plan(text, int(Cine.VOICES.him[1]))
	var first: Dictionary = plan[0]
	assert_true(Cine.mouth_open_for("him", text, float(first.t) + 0.01), "open on a syllable")
	var gap := float(first.t) + float(first.len) * 0.9
	assert_true(not Cine.mouth_open_for("him", text, gap), "shut between syllables")
	assert_true(not Cine.mouth_open_for("him", text, Babble.duration(text) + 0.5), "shut after the line")
	assert_true(Babble.base_hz(int(Cine.VOICES.her[1]), false, str(Cine.VOICES.her[0])) > Babble.base_hz(int(Cine.VOICES.him[1]), false, str(Cine.VOICES.him[0])), "her voice is higher")


func test_a_body_between_the_lens_and_the_couple_blocks_the_shot() -> void:
	var cam := Vector3(0, 1.4, 0)
	var her := Vector3(0, 1.0, -6.0)
	assert_true(Cine.blocks(Vector3(0.2, 1.1, -3.0), cam, her), "a classmate right in the line")
	assert_true(not Cine.blocks(Vector3(1.5, 1.1, -3.0), cam, her), "off to the side")
	assert_true(not Cine.blocks(Vector3(0, 1.1, 2.0), cam, her), "behind the camera")
	assert_true(not Cine.blocks(her + Vector3(0.1, 0, 0), cam, her), "the subject is not in its own way")
