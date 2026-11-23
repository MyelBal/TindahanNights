extends TestCase


func test_button_has_every_state_styled() -> void:
	var b := UiKit.button("Buy", UiKit.GOLD)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		assert_true(b.has_theme_stylebox_override(st), st)
	assert_eq(b.custom_minimum_size.y, 48.0)
	b.free()


func test_pressed_board_sinks_and_disabled_is_muted() -> void:
	var b := UiKit.button("Go", UiKit.TEAL, "lg")
	var n := b.get_theme_stylebox("normal") as StyleBoxFlat
	var p := b.get_theme_stylebox("pressed") as StyleBoxFlat
	var d := b.get_theme_stylebox("disabled") as StyleBoxFlat
	assert_true(p.shadow_offset.y < n.shadow_offset.y, "the lip shrinks when pressed")
	assert_almost(p.content_margin_top, n.content_margin_top + UiKit.LIP - UiKit.LIP_PRESSED)
	assert_true(d.bg_color != n.bg_color)
	assert_eq(b.custom_minimum_size.y, 56.0)
	b.free()


func test_ink_contrasts_with_the_board() -> void:
	assert_eq(UiKit.ink_for(UiKit.GOLD), UiKit.PLUM)
	assert_eq(UiKit.ink_for(UiKit.PLUM), UiKit.CREAM)
	assert_eq(UiKit.ink_for(UiKit.RED), UiKit.CREAM)


func test_panel_has_accent_stripe() -> void:
	var p := UiKit.panel(UiKit.TEAL)
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(sb.get_meta("accent"), UiKit.TEAL)
	assert_true(sb.border_width_top > 0)
	assert_true(p.get_node_or_null("Ornament") != null, "inner frame and stars")
	p.free()


func test_buttons_take_an_icon() -> void:
	var b := UiKit.button("Resume", UiKit.GOLD, "md")
	UiKit.add_icon(b, "play")
	var found := false
	for c in b.get_children():
		if c is UiKit.IconRect and c.kind == "play":
			found = true
	assert_true(found, "icon child added")
	assert_true(b.get_theme_stylebox("normal").content_margin_left >= 44.0, "text moved right of the icon")
	b.free()


func test_icon_kinds_are_unique_and_cover_the_menus() -> void:
	var seen := {}
	for k in Icons.KINDS:
		assert_true(not seen.has(k), "duplicate kind " + k)
		seen[k] = true
	for k in ["play", "book", "flag", "gear", "keys", "door", "power", "back", "speaker", "note", "mouse"]:
		assert_true(seen.has(k), k + " is drawn")


func test_settings_toggle_has_icon_and_cream_text() -> void:
	var pm := PauseMenu.new()
	var hits := []
	var row: Control = pm._toggle("Fullscreen", true, func(on: bool) -> void: hits.append(on), "screen")
	var icon: UiKit.IconRect = null
	var check: CheckButton = null
	for c in row.get_children():
		if c is UiKit.IconRect:
			icon = c
		elif c is CheckButton:
			check = c
	assert_true(icon != null and icon.kind == "screen", "icon at the left")
	assert_true(check != null and check.button_pressed, "switch starts on")
	assert_eq(check.get_theme_color("font_color"), PauseMenu.CREAM)
	check.button_pressed = false
	assert_eq(hits, [false], "callback gets the new state")
	row.free()
	pm.free()



func test_eyelids_close_on_an_almond_curve() -> void:
	var h := 900.0
	for u in [-1.0, -0.3, 0.0, 0.6, 1.0]:
		assert_almost(EyeBlink.lid_edge(u, 1.0, h, true), h * 0.5, 0.01)
		assert_almost(EyeBlink.lid_edge(u, 1.0, h, false), h * 0.5, 0.01)
	assert_true(EyeBlink.lid_edge(0.0, 0.0, h, true) < 0.0, "open: the top lid is off screen in the middle")
	assert_true(EyeBlink.lid_edge(1.0, 0.0, h, true) > 0.0, "open: the corners stay shaded (almond eye)")
	assert_true(EyeBlink.lid_edge(0.0, 0.5, h, true) < EyeBlink.lid_edge(0.0, 0.5, h, false), "half shut: still a gap")
