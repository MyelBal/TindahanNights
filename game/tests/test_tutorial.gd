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


func test_no_page_speaks_keyboard_on_a_phone() -> void:
	for i in TutorialUI.PAGES.size():
		var text := TutorialUI.page_text(i, true)
		var low := text.to_lower()
		assert_true(text.length() > 40, "page %d" % i)
		for word in ["{", "click", "mouse", "memor", "tailscale", "arrow key"]:
			assert_true(not low.contains(word), "page %d says %s" % [i, word])
		assert_eq(TouchRules.touchify(text), text, "page %d: the relabel pass must leave it alone" % i)
	assert_eq(TutorialUI.page_text(1, false), TutorialUI.PAGES[1][2], "a PC reads as before")


func test_tutorial_keeps_the_memories_a_surprise() -> void:
	for p in TutorialUI.PAGES:
		assert_true(not str(p[2]).to_lower().contains("memor"), str(p[0]))
