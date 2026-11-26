extends TestCase
## Names on Host and Join (NameRules, JoinSetup), the loading screen's timing (LoadingScreen), putting a box
## back (StoreRules.put_back), the first-person lift (FPArms) and the patted player's motion (ReactionRules).


func test_a_name_is_cleaned_the_same_on_every_peer() -> void:
	assert_eq(NameRules.clean("  Bea   Cruz \n"), "Bea Cruz")
	assert_eq(NameRules.clean("a\tb\u0007c"), "abc")
	assert_eq(NameRules.clean("Abcdefghijklmnopqrstuvwxyz").length(), NameRules.MAX_LEN)
	assert_eq(NameRules.clean("   "), "")
	assert_eq(NameRules.ok("\n\n"), false)
	assert_eq(NameRules.shown(""), "Partner")
	assert_eq(NameRules.shown(" Migs "), "Migs")


func _join_screen(player_name: String, address: String) -> JoinSetup:
	var j := JoinSetup.new()
	j.player_name = player_name
	j.address = address
	j._ready()
	return j


func test_join_asks_for_a_name_and_an_address_and_joins_once() -> void:
	var j := _join_screen("", "")
	var got := []
	j.join.connect(func(a: String, n: String) -> void: got.append([a, n]))
	assert_true(j._join_btn.disabled, "nothing typed: Join waits")
	assert_true(j._note.text.contains("name"))
	j._name_edit.text = " Bea "
	j._name_edit.text_changed.emit(j._name_edit.text)
	assert_true(j._join_btn.disabled, "a name but no address")
	j._addr_edit.text = " 192.168.1.20 "
	j._addr_edit.text_changed.emit(j._addr_edit.text)
	assert_eq(j._join_btn.disabled, false)
	j._on_join()
	j._on_join()   # a double click
	assert_eq(got, [["192.168.1.20", "Bea"]])
	j.failed("No game at that address.")
	assert_eq(j._note.text, "No game at that address.")
	j._on_join()   # after a failure the player may try again
	assert_eq(got.size(), 2)
	j.free()


func test_the_join_screen_remembers_the_last_name_and_address() -> void:
	var j := _join_screen("Bea", "10.0.0.5")
	assert_eq(j._name_edit.text, "Bea")
	assert_eq(j._addr_edit.text, "10.0.0.5")
	assert_eq(j._join_btn.disabled, false)
	j.free()


func test_the_loading_screen_turns_only_when_ready_and_after_the_calm_part() -> void:
	assert_eq(LoadingScreen.phase(30.0, -1.0), "calm", "not ready: the sunset stays (a slow connection)")
	assert_eq(LoadingScreen.phase(1.0, 0.5), "calm", "ready at once: the calm part still runs")
	var r := LoadingScreen.CALM_MIN
	assert_eq(LoadingScreen.phase(r + 0.1, 0.5), "reveal")
	var lunge := r + LoadingScreen.REVEAL_SEC
	assert_eq(LoadingScreen.phase(lunge + 0.1, 0.5), "lunge")
	assert_eq(LoadingScreen.phase(lunge + LoadingScreen.LUNGE_SEC + 0.1, 0.5), "black")
	assert_eq(LoadingScreen.phase(lunge + LoadingScreen.LUNGE_SEC + LoadingScreen.BLACK_SEC + 0.1, 0.5), "done")
	var late := r + 4.0
	assert_eq(LoadingScreen.phase(late - 0.1, late), "calm", "ready late: the turn starts then")
	assert_eq(LoadingScreen.phase(late + 0.5, late), "reveal")
	assert_almost(LoadingScreen.reveal_at(late), late)
	assert_almost(LoadingScreen.reveal_at(1.0), LoadingScreen.CALM_MIN)
	assert_almost(LoadingScreen.reveal_at(-1.0), -1.0)


func test_the_story_runs_its_whole_length_unless_skipped() -> void:
	assert_eq(LoadingScreen.STORY_SPAN.size(), LoadingScreen.STORY.size(), "a span per line")
	assert_almost(LoadingScreen.CALM_MIN, LoadingScreen.line_start(LoadingScreen.STORY.size()))
	assert_eq(LoadingScreen.story_at(0.1).index, -1, "the sunset alone first")
	var first := LoadingScreen.story_at(LoadingScreen.STORY_LEAD + 3.0)
	assert_eq(first.index, 0)
	assert_almost(first.alpha, 1.0)
	assert_almost(first.local, 3.0)
	assert_eq(LoadingScreen.story_at(LoadingScreen.line_start(1) + 0.5).index, 1)
	var last := LoadingScreen.line_start(LoadingScreen.STORY.size() - 1) + 1.0
	assert_eq(LoadingScreen.story_at(last).index, LoadingScreen.STORY.size() - 1, "the last line is shown")
	assert_eq(LoadingScreen.story_at(LoadingScreen.CALM_MIN + 0.1).index, -1, "and then no more")
	# Skipping: the story's time becomes "now", but the turn still plays in full.
	assert_eq(LoadingScreen.phase(5.0, 0.5, 4.9), "reveal", "skipped at 4.9 s: the turn starts")
	assert_eq(LoadingScreen.phase(5.0, 6.0, 4.9), "calm", "skipped before the game is ready: still waits for it")


func test_every_story_line_stays_long_enough_to_read() -> void:
	for i in LoadingScreen.STORY.size():
		var held: float = float(LoadingScreen.STORY_SPAN[i]) - LoadingScreen.STORY_EASE * 2.0
		assert_true(held >= 4.5, "line %d is fully up 4.5 s or more" % i)
		assert_true(str(LoadingScreen.STORY[i]).length() / held <= 17.0, "line %d reads at 17 characters a second or slower" % i)


func test_the_frame_dips_to_black_only_at_the_cuts_between_shots() -> void:
	var cut := LoadingScreen.line_start(2)
	assert_almost(LoadingScreen.cut_dip(cut), 1.0)
	assert_almost(LoadingScreen.cut_dip(cut + LoadingScreen.CUT_DIP), 0.0)
	assert_almost(LoadingScreen.cut_dip(LoadingScreen.line_start(1) + 3.0), 0.0, 0.001)
	assert_almost(LoadingScreen.cut_dip(LoadingScreen.STORY_LEAD), 0.0, 0.001)   # the first line opens from the fade-in, not a cut


func test_the_iris_opens_softly_from_closed_to_full() -> void:
	assert_almost(LoadingScreen.iris(0.0), 0.0)
	assert_almost(LoadingScreen.iris(1.0), 1.0)
	assert_almost(LoadingScreen.iris(0.5), 0.5)
	assert_true(LoadingScreen.iris(0.1) < 0.1, "starts slow")
	assert_true(LoadingScreen.iris(0.9) > 0.9, "settles slow")
	assert_almost(LoadingScreen.iris(2.0), 1.0)


func test_only_space_and_enter_skip() -> void:
	assert_true(LoadingScreen.is_skip_key(KEY_SPACE))
	assert_true(LoadingScreen.is_skip_key(KEY_ENTER))
	assert_true(not LoadingScreen.is_skip_key(KEY_ESCAPE), "Esc does not skip")
	assert_true(not LoadingScreen.is_skip_key(KEY_W))


func test_skipping_mid_turn_changes_nothing() -> void:
	var s := LoadingScreen.new()
	s.set("_t", 3.0)
	s.skip()
	assert_almost(float(s.get("_calm_min")), 3.0)   # skip during the story: the turn comes when ready
	s.set("_ready_at", 0.5)
	s.set("_t", 3.5)   # now mid-reveal
	s.skip()
	assert_almost(float(s.get("_calm_min")), 3.0)   # a second skip mid-turn does not move it
	s.free()


func test_tips_rise_in_hold_and_drift_out_one_after_another() -> void:
	var a := LoadingScreen.tip_at(0.0)
	assert_almost(a.alpha, 0.0)
	assert_true(float(a.rise) > 0.0, "starts below its line")
	var mid := LoadingScreen.tip_at(LoadingScreen.TIP_SEC * 0.5)
	assert_almost(mid.alpha, 1.0)
	assert_almost(mid.rise, 0.0)
	var late := LoadingScreen.tip_at(LoadingScreen.TIP_SEC - 0.05)
	assert_true(float(late.rise) < 0.0, "drifts up as it goes")
	assert_eq(LoadingScreen.tip_at(LoadingScreen.TIP_SEC + 0.5).index, 1)
	assert_eq(LoadingScreen.tip_at(LoadingScreen.TIP_SEC * LoadingScreen.TIPS.size()).index, 0, "they come round again")
	assert_eq(LoadingScreen.tip_at(0.5, 3).index, 3)


func _store() -> Dictionary:
	var s := StoreRules.new_game()
	s.bodega["sardinas"] = 12
	return s


func test_a_box_goes_back_on_its_shelf_unopened() -> void:
	var s := _store()
	var on_shelf := int(s.shelf.get("sardinas", 0))
	assert_eq(StoreRules.grab_crate(s, 1, "sardinas"), "ok")
	assert_eq(StoreRules.put_back(s, 1, "pandesal"), "bad", "another product's shelf: the box stays in hand")
	assert_eq(s.carrying.get("1", ""), "sardinas")
	assert_eq(StoreRules.put_back(s, 1, "sardinas"), "ok")
	assert_eq(s.carrying.get("1", ""), "", "hands free")
	assert_eq(int(s.bodega.sardinas), 12, "nothing was used up")
	assert_eq(int(s.shelf.get("sardinas", 0)), on_shelf, "nothing went on the store shelf")
	assert_eq(s.last_stock, "sardinas", "the first-person box is pushed onto the shelf, not dropped")
	assert_eq(StoreRules.put_back(s, 1, "sardinas"), "none", "a second click does nothing")
	assert_eq(int(s.bodega.sardinas), 12)


func test_putting_back_is_one_players_box_only() -> void:
	var s := _store()
	StoreRules.grab_crate(s, 1, "sardinas")
	StoreRules.grab_crate(s, 2, "sardinas")
	assert_eq(StoreRules.put_back(s, 2, "sardinas"), "ok")
	assert_eq(s.carrying.get("1", ""), "sardinas", "the partner's box stays in their hands")


func test_the_click_that_lifts_a_box_no_longer_pulls_the_right_hand_away() -> void:
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	var arms := FPArms.new()
	cam.add_child(arms)
	arms.setup(Color("e0b090"), Color("3a7bd5"))
	arms.reach()   # the click on the bodega box plays a reach first
	assert_true(arms._hand_tw != null and arms._hand_tw.is_valid())
	arms.set_carry("sardinas")
	assert_eq(arms._hand_tw.is_valid(), false, "the reach is stopped: both hands belong to the box")
	cam.free()


func test_a_patted_player_hops_and_is_held_still_for_the_reaction() -> void:
	var hop := ReactionRules.motion("excited", 0.1)
	assert_true(hop.x > 0.0, "an excited hop lifts the body (and her view with it)")
	assert_almost(ReactionRules.motion("excited", 0.0).x, 0.0)
	assert_true(ReactionRules.motion("worried", 0.5).w != 0.0, "worried looks around")
	assert_true(ReactionRules.motion("teary", 1.0).z > 0.0, "teary looks down")
	assert_true(ReactionRules.motion("whatever", 0.3).y != 0.0, "an unknown mood still plays the plain wiggle")
	assert_true(ReactionRules.REACT_SEC >= 2.0, "long enough for the partner's stroke")
