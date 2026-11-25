extends TestCase


func test_the_opening_runs_beat_by_beat_into_the_light() -> void:
	var total := CapsuleRules.opening_length()
	assert_true(total > 7.0 and total < 12.0, "long enough to feel, short enough to wait for")
	assert_eq(CapsuleRules.beat_at(0.0)[0], "wide")
	assert_eq(CapsuleRules.beat_at(CapsuleRules.beat_start("kneel") + 0.1)[0], "kneel")
	assert_eq(CapsuleRules.beat_at(CapsuleRules.beat_start("lid") + 0.8)[0], "lid")
	assert_eq(CapsuleRules.beat_at(total + 1.0)[0], "done")
	var w := CapsuleRules.flash_window()
	assert_true(w.x >= CapsuleRules.beat_start("lid") and w.y <= total, "the chapters flash while the light pours out")


func test_the_wall_keeps_clear_of_the_letter_and_fits_many_cards() -> void:
	for n in [1, 3, 6, 15, 30]:
		var slots := CapsuleRules.wall_slots(n)
		assert_eq(slots.size(), n)
		var seen := {}
		for v: Vector3 in slots:
			assert_true(absf(v.x) - 0.31 * v.z > 1.8, "a card never sits behind the letter")
			assert_true(v.y >= 0.5 and v.y <= 3.75, "inside the view")
			var key := "%.2f,%.2f" % [v.x, v.y]
			assert_true(not seen.has(key), "two cards never share a slot (n=%d)" % n)
			seen[key] = true
	assert_true(CapsuleRules.wall_slots(30)[0].z < CapsuleRules.wall_slots(6)[0].z, "many cards hang smaller")


func test_wall_order_posters_time_and_stepping() -> void:
	var d := {"photos": ["photo_001.jpg", "photo_002.png"], "videos": ["video_001.ogv"]}
	var items := CapsuleRules.wall_items(d)
	assert_eq(items[0], ["video", "video_001.ogv"], "videos first")
	assert_eq(items.size(), 3)
	assert_eq(CapsuleRules.poster("video_001.ogv"), "video_001.ogv.jpg")
	assert_eq(CapsuleRules.time_text(75.4), "1:15")
	assert_eq(CapsuleRules.time_text(-3.0), "0:00")
	assert_eq(CapsuleRules.step(0, -1, 5), 4, "previous from the first wraps to the last")
	assert_eq(CapsuleRules.step(4, 1, 5), 0)
	assert_eq(CapsuleRules.step(0, 1, 0), 0)
