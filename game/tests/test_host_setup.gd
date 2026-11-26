extends TestCase
## The host screen (HostSetup) and what it sets: game mode, difficulty (DifficultyRules), addresses to copy;
## and the minimap no longer drawing the store past its rim.



func _screen() -> HostSetup:
	var h := HostSetup.new()
	h.addresses = PackedStringArray(["192.168.1.20", "100.80.1.2"])
	h.player_name = "Bea"
	h._ready()   # the test tree is not running, so build it by hand (as test_zombie_logic does)
	return h


func test_difficulty_levels_scale_hp_and_damage_and_fail_closed() -> void:
	assert_almost(DifficultyRules.hp_mult({}), 1.0)
	assert_almost(DifficultyRules.hp_mult({"difficulty": "easy"}), 0.75)
	assert_true(DifficultyRules.hp_mult({"difficulty": "hard"}) > 1.0)
	assert_true(DifficultyRules.dmg_mult({"difficulty": "hard"}) > 1.0)
	assert_almost(DifficultyRules.hp_mult({"difficulty": "godmode"}), 1.0)   # unknown reads as normal
	var s := {"difficulty": "hard"}
	assert_eq(DifficultyRules.set_level(s, "sideways"), "bad")
	assert_eq(s.difficulty, "hard", "a bad level changes nothing")
	assert_eq(DifficultyRules.set_level(s, "easy"), "ok")
	assert_eq(DifficultyRules.id(s), "easy")


func test_the_host_screen_lists_each_address_with_a_copy_button() -> void:
	var h := _screen()
	var copies := 0
	var shown := ""
	for n in h.find_children("*", "Label", true, false):
		shown += (n as Label).text + "\n"
	for b in h.find_children("*", "Button", true, false):
		if (b as Button).text == "Copy":
			copies += 1
	assert_eq(copies, 2)
	assert_true(shown.contains("Same Wi-Fi   192.168.1.20"))
	assert_true(shown.contains("Tailscale   100.80.1.2"))
	h.free()


func test_only_the_campaign_mode_is_open_for_now() -> void:
	var h := _screen()
	var open := []
	var soon := 0
	for b in h.find_children("*", "Button", true, false):
		var t := (b as Button).text
		if t.contains("coming soon"):
			soon += 1
			assert_true((b as Button).disabled, t + " cannot be picked")
		elif t == "Campaign":
			open.append(t)
	assert_eq(open, ["Campaign"])
	assert_eq(soon, HostSetup.MODES.size() - 1)
	assert_eq(h.mode, "campaign")
	assert_eq(h.difficulty, "normal")
	h.free()


func test_start_hosting_fires_once_until_it_fails() -> void:
	var h := _screen()
	var got := []
	h.start.connect(func(m: String, d: String) -> void: got.append([m, d]))
	h.difficulty = "hard"
	h._on_start()
	h._on_start()   # a double click
	assert_eq(got, [["campaign", "hard"]])
	h.failed("port busy")
	h._on_start()   # after a failure the host may try again
	assert_eq(got.size(), 2)
	h.free()


func test_the_minimap_clips_a_big_store_to_its_circle() -> void:
	var c := Vector2(100, 100)
	var square := PackedVector2Array([Vector2(150, 150), Vector2(260, 150), Vector2(260, 260), Vector2(150, 260)])
	var parts := Ornate.clip_to_circle(square, c, 90.0)
	assert_eq(parts.size(), 1, "the corner inside the rim")
	for p in parts[0]:
		assert_true(p.distance_to(c) <= 90.5, "%s is inside the rim" % p)
	var outside := PackedVector2Array([Vector2(300, 300), Vector2(320, 300), Vector2(320, 320)])
	assert_eq(Ornate.clip_to_circle(outside, c, 90.0).size(), 0)


func test_hosting_waits_for_a_name() -> void:
	var h := HostSetup.new()
	h.addresses = PackedStringArray(["192.168.1.20"])
	h._ready()
	var got := []
	h.start.connect(func(m: String, d: String) -> void: got.append([m, d]))
	assert_true(h._start_btn.disabled, "no name yet: Start hosting waits")
	h._on_start()
	assert_eq(got.size(), 0)
	h._name_edit.text_changed.emit("  Bea  ")
	assert_eq(h.player_name, "Bea")
	assert_eq(h._start_btn.disabled, false)
	h._on_start()
	assert_eq(got.size(), 1)
	h.free()
