extends TestCase
## The command center (DevRules, DevMode): a jump opens the right act and leaves only that night's memory to
## play; the calendar names every boss night and memory; the logo unlock needs five quick taps.


func test_a_jump_to_a_boss_night_opens_its_act_with_the_earlier_memories_seen() -> void:
	var s := StoreRules.new_game()
	var money := int(s.money)
	DevRules.jump(s, 6, true, [1, 2, 3, 4, 5, 6])
	assert_eq(int(s.day), 6, "December 6")
	assert_eq(CampaignRules.act(s), 0, "the first act's boss night")
	assert_eq(CampaignRules.night_kind(s), "boss", "the Kapre Lord's night")
	assert_eq(s.memories, [1, 2, 3, 4], "memories 1 to 4 seen; the Monthsary (9th) and memory 6 (after night 6) still to come")
	assert_eq(int(s.money), money + DevRules.COINS_PER_DAY * 5, "coins for the five days skipped")
	assert_true(StoreRules.resumes_at_night(s), "a night jump opens at nightfall")


func test_a_morning_jump_past_the_monthsary_and_into_the_finale() -> void:
	var s := StoreRules.new_game()
	DevRules.jump(s, 24, false, [1, 2, 3, 4, 5, 6])
	assert_eq(CampaignRules.act(s), CampaignRules.FINALE, "Christmas Eve is the finale")
	assert_eq(CampaignRules.night_kind(s), "finale", "the siege night")
	assert_true(s.memories.has(ChapterRules.MONTHSARY), "the Monthsary is behind us")
	assert_eq(str(s.phase), "day", "a morning jump opens the store")
	DevRules.jump(s, 99, false, [])
	assert_eq(int(s.day), DevRules.LAST_DAY, "a date past the month is held to its last day")


func test_the_calendar_names_the_boss_nights_and_the_memories() -> void:
	var rows := DevRules.calendar({1: "Memory 1", 5: "Monthsary", 6: "Memory 5"})
	assert_eq(rows.size(), DevRules.LAST_DAY, "one row per date")
	assert_true(str(rows[5].bosses).contains("Kapre Lord"), "the Kapre Lord on the 6th")
	assert_true(str(rows[14].bosses).contains("Aswang"), "the Aswang Matriarch on the 15th")
	assert_true(str(rows[23].bosses).contains("Sitan"), "every boss and Sitan on the 24th")
	assert_eq(rows[0].memories, ["Memory 1"], "memory 1 after the first night")
	assert_eq(rows[8].memories, ["Monthsary"], "the Monthsary on the 9th")
	assert_eq(rows[5].memories, ["Memory 5"], "memory 6 (shown as Memory 5) after night 6")


func test_every_phase_with_something_on_screen_has_a_skip() -> void:
	for phase in ["day", "summary", "night", "dawn", "memory", "expedition"]:
		assert_true(DevRules.skip_label(phase) != "", "%s can be skipped" % phase)
	assert_eq(DevRules.skip_label("ending"), "", "an unknown phase offers nothing (fail closed)")


func test_the_logo_unlock_needs_five_taps_inside_three_seconds() -> void:
	assert_true(not DevMode.unlocks([0.0, 0.5, 1.0, 1.5]), "four taps are not enough")
	assert_true(DevMode.unlocks([0.0, 0.5, 1.0, 1.5, 2.0]), "five quick taps")
	assert_true(not DevMode.unlocks([0.0, 1.0, 2.0, 3.0, 4.0]), "five slow taps")
	assert_true(DevMode.unlocks([0.0, 9.0, 9.5, 10.0, 10.5, 11.0]), "the last five count")


func test_the_title_memory_list_comes_from_the_data() -> void:
	var titles := DevRules.memory_titles()
	assert_true(titles.has(1) and titles.has(ChapterRules.MONTHSARY), "memory 1 and the Monthsary are in the data")


func test_a_jump_unlocks_every_gun_and_tower_line() -> void:
	var s := StoreRules.new_game()
	DevRules.jump(s, 4, true, [])
	for g in GunRules.GUNS:
		assert_eq(GunRules.lock_tag(s, g), "", "%s owned" % g)
	for t in TowerRules.ALL:
		assert_true(TowerRules.owned(s, t), "%s owned" % t)
	s.guns.pistol.level = 3
	DevRules.unlock_all(s)
	assert_eq(int(s.guns.pistol.level), 3, "a level already bought is kept")
	assert_eq((s.tower_owned as Array).count("turret"), 1, "no line listed twice")


func test_a_jump_has_heard_the_dawn_voices_of_the_nights_before_it() -> void:
	var s := StoreRules.new_game()
	DevRules.jump(s, 1, true, [])
	assert_eq(str(OmenRules.due(s, false).get("id", "")), "first", "December 1: its dawn still says the first line")
	s = StoreRules.new_game()
	DevRules.jump(s, 4, true, [])
	assert_true(OmenRules.due(s, false).is_empty(), "December 4: the first line was heard on the 1st, the Kapre Lord still stands")
	s = StoreRules.new_game()
	DevRules.jump(s, 10, false, [])
	assert_eq(CampaignRules.data(s).omens, ["first", "kapre"], "December 10: the first line and the Kapre Lord's are behind us")
