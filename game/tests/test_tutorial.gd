extends TestCase


func test_keycaps_turn_braces_into_keys() -> void:
	var out := TutorialUI.keycaps("Press {B} then {Shift}.")
	assert_true(out.contains("[b] B [/b]"))
	assert_true(out.contains("[b] Shift [/b]"))
	assert_true(not out.contains("{"))
	assert_eq(TutorialUI.keycaps("no keys"), "no keys")


func test_every_page_has_a_picture_and_text() -> void:
	assert_true(TutorialUI.PAGES.size() >= 10)
	for p in TutorialUI.PAGES:
		assert_true(str(p[0]) != "" and str(p[2]).length() > 40, str(p[0]))
		assert_true(ResourceLoader.exists("res://tutorial/%s.jpg" % p[1]), "picture for " + str(p[0]))


func test_tutorial_keeps_the_memories_a_surprise() -> void:
	for p in TutorialUI.PAGES:
		assert_true(not str(p[2]).to_lower().contains("memor"), str(p[0]))
