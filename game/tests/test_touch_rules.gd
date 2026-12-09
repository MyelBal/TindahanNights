extends TestCase
## TouchRules: the phone controls' arithmetic.


func test_the_stick_reads_nothing_in_its_dead_zone_and_full_at_the_rim() -> void:
	var o := Vector2(100, 100)
	assert_eq(TouchRules.stick(o, o + Vector2(5, 0), 100.0), Vector2.ZERO)
	assert_almost(TouchRules.stick(o, o + Vector2(100, 0), 100.0).x, 1.0)
	assert_almost(TouchRules.stick(o, o + Vector2(0, -300), 100.0).y, -1.0, 0.001, "past the rim it stays at 1")
	var half := TouchRules.stick(o, o + Vector2(57, 0), 100.0).x
	assert_true(half > 0.4 and half < 0.6, "gentle in the middle: %s" % half)


func test_pushed_to_the_rim_the_move_stick_runs() -> void:
	assert_true(not (TouchRules.sprinting(Vector2(0.6, 0))))
	assert_true(TouchRules.sprinting(Vector2(0, -1)))


func test_the_knob_stays_in_its_ring() -> void:
	assert_eq(TouchRules.knob(Vector2.ZERO, Vector2(300, 0), 50.0), Vector2(50, 0))
	assert_eq(TouchRules.knob(Vector2.ZERO, Vector2(20, 0), 50.0), Vector2(20, 0))


func test_a_pinch_spreading_zooms_in_and_a_twist_turns() -> void:
	var g := TouchRules.pinch(Vector2(0, 0), Vector2(100, 0), Vector2(-50, 0), Vector2(150, 0))
	assert_almost(float(g.zoom), 2.0)
	assert_almost(float(g.twist), 0.0)
	var t := TouchRules.pinch(Vector2(0, 0), Vector2(100, 0), Vector2(0, 0), Vector2(0, 100))
	assert_almost(float(t.twist), PI * 0.5, 0.001, "a quarter turn clockwise on screen")
	var same := TouchRules.pinch(Vector2(5, 5), Vector2(5, 5), Vector2(5, 5), Vector2(6, 5))
	assert_almost(float(same.zoom), 1.0, 0.001, "fingers on one spot: no jump")


func test_a_phone_draws_the_ui_bigger_a_pc_and_a_tablet_as_designed() -> void:
	# A 6.5" phone: 2400x1080 at 420 dpi (2.6" tall).
	var phone := TouchRules.ui_scale(Vector2(2400, 1080), 420.0, 1)
	assert_true(phone > 1.1 and phone < 1.4, "phone %s" % phone)
	var canvas_h := 900.0 / phone
	assert_true(canvas_h >= TouchRules.UI_MIN_H - 0.5, "never squeezed below the minimum: %s" % canvas_h)
	# Every phone shape keeps a canvas at least 1280x720, so no screen runs off an edge (user 2026-12-03).
	for win: Vector2 in [Vector2(2400, 1080), Vector2(1920, 1080), Vector2(2520, 1080), Vector2(1600, 720), Vector2(2048, 1536)]:
		for pref in 3:
			var f := TouchRules.ui_scale(win, 420.0, pref)
			var base_h := maxf(900.0, 1600.0 * win.y / win.x)
			var cv := Vector2(base_h / f * win.x / win.y, base_h / f)
			assert_true(cv.x >= TouchRules.UI_MIN_W - 0.5 and cv.y >= TouchRules.UI_MIN_H - 0.5, "%s size %d: canvas %s" % [win, pref, cv])
	assert_true(TouchRules.ui_scale(Vector2(1920, 1080), 300.0, 2) > TouchRules.ui_scale(Vector2(1920, 1080), 300.0, 0),
		"large is bigger than small where the screen leaves room")
	assert_almost(TouchRules.ui_scale(Vector2(1920, 1080), 96.0, 1), 1.0, 0.001, "a PC monitor")
	var tablet := TouchRules.ui_scale(Vector2(2560, 1600), 280.0, 1)
	assert_true(tablet >= 1.0 and tablet < 1.25, "a 10\" tablet stays close to the design: %s" % tablet)
	assert_almost(TouchRules.ui_scale(Vector2.ZERO, 420.0, 1), 1.0, 0.001, "no window yet")


func test_each_moment_shows_only_the_buttons_that_mean_something() -> void:
	assert_true(TouchRules.buttons({}).is_empty(), "a menu: no controls")
	var tp := TouchRules.buttons({"mode": "tp", "can_build": true, "guns": 3, "heal": true, "can_view": true})
	for b in ["fire", "reload", "heal", "pause", "more", "view", "gun"]:
		assert_true(tp.has(b), b)
	for b in ["build", "map"]:
		assert_true(not tp.has(b), b + ": the game's own mode button and minimap take that tap")
	assert_true(not tp.has("ads"), "no sights overhead")
	var fp := TouchRules.buttons({"mode": "fp", "guns": 3})
	assert_true(fp.has("ads") and fp.has("lock") and not fp.has("view"))
	var store := TouchRules.buttons({"mode": "store", "pet": true})
	assert_true(not store.has("use"), "the store: a tap on the shelf or window uses it")
	assert_true(TouchRules.buttons({"mode": "store", "door": true}).has("use"), "at a town shop's door by day: USE goes in")
	assert_true(store.has("carry") and store.has("wear") and store.has("bag") and not store.has("fire"))
	var mem := TouchRules.buttons({"mode": "memory"})
	assert_eq(mem, ["pause"] as Array[String], "a memory: the phone plays its part by itself")
	assert_true(tp.has("use"), "overhead by day or in the forest: USE")
	var night := TouchRules.buttons({"mode": "tp", "use": false})
	assert_true(not night.has("use") and night.has("fire"), "a night fight with nobody to revive: no USE")
	assert_true(not TouchRules.has_stick("memory") and not TouchRules.has_stick("down") and TouchRules.has_stick("tp"))
	assert_eq(TouchRules.buttons({"mode": "down"}), ["pause"] as Array[String])
	for b in tp + fp + store + mem:
		assert_true(TouchRules.ACTIONS.has(b) or b in ["pause", "more", "gun"], "every button presses something: " + b)


func test_every_button_presses_an_action_the_game_has() -> void:
	# (Game.KEYS read as text: loading the autoload's script here would compile the whole game.)
	var keys := FileAccess.get_file_as_string("res://autoload/game.gd")
	for b in TouchRules.ACTIONS:
		var a: String = TouchRules.ACTIONS[b]
		assert_true(keys.contains('"%s": [KEY_' % a) or a in ["shoot", "aim", "interact"], b + " -> " + a)


func test_key_hints_read_as_the_buttons_on_a_phone() -> void:
	assert_eq(TouchRules.touchify("[F] Talk"), "[USE] Talk")
	assert_eq(TouchRules.touchify("Press [B] to build, [Esc] to stop"), "Press [BUILD] to build, [Back] to stop")
	assert_eq(TouchRules.touchify("Right-click to lock on"), "Hold AIM to lock on")
	assert_eq(TouchRules.touchify("Click a tower"), "Tap a tower")
	assert_eq(TouchRules.touchify("Nothing to change here."), "Nothing to change here.")
	assert_eq(TouchRules.touchify("[Click] Restock Coke"), "[Tap] Restock Coke", "the store: tap the shelf itself")
	assert_eq(TouchRules.touchify("Click the window to serve"), "Tap the window to serve")
	assert_eq(TouchRules.touchify("Hold [Right mouse] to lock on"), "Hold [AIM] to lock on")
	assert_eq(TouchRules.touchify("[b]Bold[/b] [i]x[/i]"), "[b]Bold[/b] [i]x[/i]", "rich text tags are not keys")


func test_a_button_on_a_phone_drops_its_key() -> void:
	assert_eq(TouchRules.strip_keys("Shutter  [G]"), "Shutter")
	assert_eq(TouchRules.strip_keys("Call next wave  [N]  +₱20"), "Call next wave  +₱20")
	assert_eq(TouchRules.strip_keys("Pause  [Esc]"), "Pause")
	assert_eq(TouchRules.strip_keys("[b]Buy[/b]"), "[b]Buy[/b]", "lower-case rich text tags stay")
	assert_eq(TouchRules.strip_keys("Slot [12]"), "Slot [12]", "a number that is not a key stays")


func test_a_touch_script_parses_in_time_order_and_skips_bad_parts() -> void:
	var s := TouchRules.parse_script("2:up:0:0.2,0.8;1:down:0:0.2,0.8;1.5:drag:0:0.25,0.7;x:bad;3:jump:0:1,1")
	assert_eq(s.size(), 3)
	assert_eq(str(s[0].kind), "down")
	assert_eq(s[1].at, Vector2(0.25, 0.7))
	assert_eq(int(s[2].i), 0)


func test_a_moved_button_keeps_its_corner_on_another_phone() -> void:
	var phone := Rect2(0, 0, 1268, 571)
	var u := 222.0
	var fire := Vector2(1170, 473)
	var e := TouchRules.layout_entry(fire, phone, u, 1.2)
	assert_eq(TouchRules.layout_pos(e, phone, u), fire, "back where it was put")
	assert_almost(float(e.s), 1.2)
	# A narrower phone (16:9): still the same distance in from the bottom-right corner.
	var narrow := Rect2(0, 0, 1015, 571)
	var p := TouchRules.layout_pos(e, narrow, u)
	assert_almost(narrow.end.x - p.x, phone.end.x - fire.x, 0.01)
	assert_almost(narrow.end.y - p.y, phone.end.y - fire.y, 0.01)
	# The middle of the bottom edge stays in the middle.
	var mid := TouchRules.layout_pos(TouchRules.layout_entry(Vector2(634, 520), phone, u), narrow, u)
	assert_almost(mid.x, 1015.0 * 0.5 + (634 - 1268 * 0.5), 0.01)
	# Never off the screen, never too small or too big.
	var far := TouchRules.layout_pos({"ax": 1.0, "ay": 1.0, "dx": 3.0, "dy": 3.0}, narrow, u)
	assert_true(narrow.has_point(far) or far == narrow.end, "clamped: %s" % far)
	assert_almost(float(TouchRules.layout_entry(fire, phone, u, 9.0).s), TouchRules.LAYOUT_MAX_S)
	assert_eq(TouchRules.layout_pos({}, phone, u), Vector2.ZERO, "an empty entry is the top-left corner, not a crash")


func test_a_phone_s_memory_prompt_keeps_the_story_and_drops_what_to_press() -> void:
	assert_eq(TouchRules.pilot_prompt("Hold F... she's kind of cute."), "She's kind of cute.")
	assert_eq(TouchRules.pilot_prompt("Walk home together. Both hold W and stay close."), "Walk home together.")
	assert_eq(TouchRules.pilot_prompt("Spin the pen! Press Q and E when the ring flashes."), "Spin the pen!")
	assert_eq(TouchRules.pilot_prompt("Hold each other. Both hold F."), "Hold each other.")
	assert_eq(TouchRules.pilot_prompt("Hold W to pedal. A and D to keep your balance."), "", "all instruction: nothing")
	assert_eq(TouchRules.pilot_prompt("[F] next"), "")
	assert_eq(TouchRules.pilot_prompt("Waiting for him..."), "Waiting for him...")
	assert_eq(TouchRules.pilot_prompt("A gift for Wendy. WOW!"), "A gift for Wendy. WOW!", "a bare A and letters in words stay")


func test_the_games_key_sentences_name_buttons_on_a_phone() -> void:
	var key := RegEx.create_from_string("(?<![\\w'])[BFGKLPTVX](?![\\w'])|keys 1|click|mouse|\\([CH]\\)")
	for text: String in ["Hold F to revive your partner!", "Build phase! Press B to place towers on the glowing pads.",
			"The shutter is down. Press G to open it.", "Tindera: \"That's no customer! Shut the window!\" (G)",
			"First person: look with the mouse, click to shoot. T to go back.", "pick the five you bring (keys 1-5).",
			"New ride: Bike! Press X outside to ride.", "Your arms are full. Put the other one down first (P).",
			"Throw tsinelas with G at night.", "At night, L aims the lightning and left click strikes.",
			"The bolo replaces the walis (V).", "Ipo-ipo (V): 40 damage.", "Dash (C): 0.2 s burst.", "Heal pulse (H): +30.",
			"Hold one up (K) and Bruno comes to you; click to give it."]:
		var got := TouchRules.touchify(text)
		assert_true(got != text and key.search(got) == null, "%s -> %s" % [text, got])
	assert_eq(TouchRules.touchify("Mingming   [Right-click] Pet panel"), "Mingming   [WEAR] Pet panel")


func test_rewording_a_reworded_text_changes_nothing() -> void:
	for k: String in TouchRules.HINTS:
		var v: String = TouchRules.HINTS[k]
		assert_eq(TouchRules.touchify(v), v, k)
		assert_eq(TouchRules.touchify(TouchRules.touchify(k)), TouchRules.touchify(k), k)


func test_aim_assist_pulls_toward_a_close_creature_and_never_past_it() -> void:
	assert_eq(TouchRules.aim_assist([], 0.1), Vector2.ZERO)
	assert_eq(TouchRules.aim_assist([Vector2(8, 0)], 0.1), Vector2.ZERO, "outside the cone")
	var turn := TouchRules.aim_assist([Vector2(3, 0), Vector2(-5, 0)], 0.02)
	assert_true(turn.x > 0.0 and turn.x < 3.0 and turn.y == 0.0, "toward the nearest: %s" % turn)
	assert_eq(TouchRules.aim_assist([Vector2(3, 0)], 5.0), Vector2(3, 0), "a long frame stops on it")
	assert_almost(TouchRules.look_friction([Vector2(2, 0)]), 0.6)
	assert_almost(TouchRules.look_friction([Vector2(5, 0)]), 1.0)


func test_aim_is_a_switch_not_held() -> void:
	assert_true(not TouchRules.HELD.has("ads"), "a tap puts the sights up, the next takes them down")
	assert_true(TouchRules.HELD.has("fire"))


func test_a_panel_too_big_for_the_screen_is_drawn_smaller_until_it_fits() -> void:
	assert_almost(UiFit.scale_for(Vector2(1000, 600), Vector2(1280, 720)), 1.0, 0.001, "fits: as designed")
	assert_almost(UiFit.scale_for(Vector2(1328, 777), Vector2(1280, 720)), 720.0 / 777.0, 0.001, "the tighter side wins")
	assert_almost(UiFit.scale_for(Vector2(4000, 3000), Vector2(1280, 720)), UiFit.MIN_SCALE, 0.001, "never unreadably small")
	var root := Control.new()
	root.size = Vector2(1280, 720)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(box)
	# What its content needs is passed in: a Control knows its minimum size only inside a running tree.
	UiFit.fit(box, root.size, Vector2(1400, 800))
	assert_almost(box.scale.x, 0.9, 0.001)
	assert_true(box.size.x * box.scale.x <= 1280.5 and box.size.y * box.scale.y <= 720.5, "drawn inside the screen")
	UiFit.fit(box, root.size, Vector2(600, 400))
	assert_almost(box.scale.x, 1.0, 0.001, "fits again: back as it was")
	assert_almost(box.anchor_right, 1.0, 0.001)
	root.free()


func test_the_fight_buttons_never_move_when_use_comes_and_goes() -> void:
	var far := {"mode": "tp", "use": false, "heal": true, "melee": true, "throw": true}
	var near := far.duplicate()
	near["use"] = true
	var a := TouchRules.ring(TouchHud.RING, TouchRules.buttons(far), "fire")
	var b := TouchRules.ring(TouchHud.RING, TouchRules.buttons(near), "fire")
	assert_eq(a, b)
	assert_true(b.find("use") < 4, "USE sits in the inner ring")


func test_outside_a_fight_no_place_is_kept_for_use() -> void:
	var names := TouchRules.buttons({"mode": "store"})
	assert_true(not TouchRules.ring(TouchHud.RING, names, "").has("use"))
