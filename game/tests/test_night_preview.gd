extends TestCase
## The build phase's incoming line (NightPreview): short enough for one line, bosses never dropped.


func test_a_big_night_keeps_bosses_and_the_biggest_kinds() -> void:
	# Night 6 as seen on screen: nine kinds wrapped the line mid-name.
	var counts := {"walker": 57, "duwende": 24, "runner": 45, "flyer": 25, "brute": 28, "santelmo": 8,
		"sigbin": 4, "boss": 1, "boss_kapre": 1}
	var l := NightPreview.line(counts)
	assert_true(l.begins_with("1 "), "a boss leads: " + l)
	assert_true(l.contains("Tikbalang King") and l.contains("Kapre Lord"), l)
	assert_true(l.contains("57 Aswang") and l.contains("45 Tiyanak"), l)
	assert_true(l.contains("+36 more"), "the three smallest kinds (24 + 8 + 4) are summed: " + l)
	assert_true(l.length() < 90, "fits store_ui's one-line limit: %d" % l.length())
	assert_eq(l.split(", ").size(), NightPreview.MAX_KINDS + 1)


func test_a_small_night_lists_everything() -> void:
	var l := NightPreview.line({"walker": 6, "runner": 2, "flyer": 0})
	assert_eq(l, "6 %s, 2 %s" % [FolkloreModels.display_name("walker"), FolkloreModels.display_name("runner")])
	assert_eq(NightPreview.line({}), "")
