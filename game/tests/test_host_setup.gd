extends TestCase
## The host screen (HostSetup) and what it sets: game mode, difficulty (DifficultyRules), addresses to copy;
## and the minimap no longer drawing the store past its rim.



func _screen(lan_only := false) -> HostSetup:
	var h := HostSetup.new()
	h.lan_only = lan_only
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
	assert_eq(copies, 3, "two addresses and the invite code")
	assert_true(shown.contains("Same Wi-Fi   192.168.1.20"))
	assert_true(shown.contains("Tailscale   100.80.1.2"))
	h.free()


func test_the_lan_only_screen_has_no_invite_code_or_tailscale() -> void:
	var h := _screen(true)
	var copies := 0
	for b in h.find_children("*", "Button", true, false):
		if (b as Button).text == "Copy":
			copies += 1
	assert_eq(copies, 1, "the Wi-Fi address only")
	var shown := _shown(h)
	assert_true(shown.contains("Same Wi-Fi   192.168.1.20"))
	assert_true(not shown.contains("100.80.1.2"), "no Tailscale address in version 1")
	assert_true(not shown.to_lower().contains("invite"), "no invite code in version 1")
	assert_true(shown.contains("finds this game by itself"))
	h.set_online({"state": "open"}, "K7QM")   # a late router answer changes nothing
	h.free()


func test_only_the_campaign_and_the_siege_are_open_for_now() -> void:
	var h := _screen()
	var open := []
	var soon := 0
	for b in h.find_children("*", "Button", true, false):
		var t := (b as Button).text
		if t.contains("coming soon"):
			soon += 1
			assert_true((b as Button).disabled, t + " cannot be picked")
		elif t == "Campaign" or t == "Endless Siege":
			open.append(t)
	assert_eq(open, ["Campaign", "Endless Siege"])
	assert_eq(soon, HostSetup.MODES.size() - 2)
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


func test_the_minimap_drops_slivers_it_cannot_draw() -> void:
	# A flat (zero-height) store rect, and one that only grazes the rim: nothing drawable comes back
	# (draw_colored_polygon raised "triangulation failed" on such pieces).
	var c := Vector2(100, 100)
	var flat := PackedVector2Array([Vector2(60, 100), Vector2(140, 100), Vector2(140, 100), Vector2(60, 100)])
	assert_eq(Ornate.clip_to_circle(flat, c, 90.0).size(), 0)
	var graze := PackedVector2Array([Vector2(189.9, 90), Vector2(260, 90), Vector2(260, 110), Vector2(189.9, 110)])
	for part in Ornate.clip_to_circle(graze, c, 90.0):
		assert_true(absf(Ornate.area(part)) >= Ornate.MIN_AREA)
	assert_almost(absf(Ornate.area(PackedVector2Array([Vector2.ZERO, Vector2(4, 0), Vector2(4, 3)]))), 6.0)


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


func _shown(h: HostSetup) -> String:
	var out := ""
	for n in h.find_children("*", "Label", true, false):
		out += (n as Label).text + "\n"
	return out


func test_the_host_screen_shows_the_invite_code_once_the_router_opens() -> void:
	var h := _screen()
	h.set_online({"state": "checking"}, "")
	assert_true(_shown(h).contains("Asking your router"))
	assert_eq(h._code_row.visible, false, "no code row while asking")
	h.set_online({"state": "open", "external_ip": "203.0.113.7"}, "K7QM-2D9X-4HRT-0BCA")
	assert_true(h._code_row.visible)
	assert_true(_shown(h).contains("Invite code   K7QM-2D9X-4HRT-0BCA"))
	assert_true(_shown(h).contains("Send this code"))
	h.free()


func test_every_router_answer_says_what_to_do() -> void:
	for state in ["cgnat", "no_router"]:
		var msg := HostSetup.online_message(state, false)
		assert_true(msg.contains("Tailscale"), state)
	assert_true(HostSetup.online_message("refused", true).contains("forward UDP port 7777"))
	assert_true(HostSetup.online_message("refused", true).contains("send the code"))
	assert_eq(HostSetup.online_message("refused", false).contains("send the code"), false)
	assert_true(HostSetup.online_message("martian", false).contains("Could not check"), "unknown fails closed")
	# Round 6: which side can host, said plainly, and what to do when this side cannot.
	assert_true(HostSetup.online_message("open", true).contains("You can host online"))
	assert_true(HostSetup.online_message("cgnat", false).contains("This PC cannot host online"))
	for state in ["cgnat", "no_router", "refused", "martian"]:
		var low := HostSetup.online_message(state, false).to_lower()
		assert_true(low.contains("ask your partner to host"), state)
		assert_true(low.contains("tailscale (free)"), state)
	var h := _screen()
	h.set_online({"state": "cgnat", "external_ip": "100.72.1.9"}, "")
	assert_eq(h._code_row.visible, false, "no code behind CGNAT")
	h.free()


func test_virtual_adapters_fold_behind_a_button_but_tailscale_stays_out() -> void:
	var h := HostSetup.new()
	h.lan_only = false
	h.addresses = PackedStringArray(["192.168.1.20", "192.168.112.1", "100.80.1.2", "172.20.0.1"])
	h.player_name = "Bea"
	h._ready()
	var toggle: Button = null
	for b in h.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Show other adapters"):
			toggle = b
	assert_true(toggle != null)
	assert_eq(toggle.text, "Show other adapters (2)")
	var visible_rows := []
	for n in h.find_children("*", "Label", true, false):
		if (n as Label).text.contains("   ") and _shown_up(n):
			visible_rows.append((n as Label).text)
	assert_eq(visible_rows, ["Same Wi-Fi   192.168.1.20", "Tailscale   100.80.1.2"])
	toggle.pressed.emit()
	assert_eq(toggle.text, "Hide other adapters")
	h.free()


## Visible as far as its own ancestors go (the test tree is not running, so is_visible_in_tree() is false).
func _shown_up(n: Node) -> bool:
	while n != null:
		if n is CanvasItem and not (n as CanvasItem).visible:
			return false
		n = n.get_parent()
	return true
