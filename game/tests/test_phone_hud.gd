extends TestCase


## The two phone canvases the game is checked at, with a notch inset on one.
const SAFE_RECTS := [Rect2(0, 0, 1600, 720), Rect2(60, 20, 1500, 690)]


func test_the_boss_bar_starts_under_the_phones_wave_chips() -> void:
	for safe: Rect2 in SAFE_RECTS:
		var chips_end := safe.position.y + HudRows.TOUCH_TOP + HudRows.TIMER_DROP + HudRows.TOUCH_ROW_H
		var bar := FinalBossBar.place(safe, true)
		var name_top := bar.position.y - FinalBossBar.NAME_RISE * FinalBossBar.PHONE_SCALE
		assert_true(name_top >= chips_end, "name %.0f chips %.0f" % [name_top, chips_end])
		assert_true(safe.encloses(bar), str(bar))


func test_the_boss_bar_starts_under_the_pcs_wave_timer() -> void:
	var bar := FinalBossBar.place(Rect2(0, 0, 1600, 900), false)
	assert_true(bar.position.y - FinalBossBar.NAME_RISE >= HudRows.PC_TIMER_Y + HudRows.PC_TIMER_H, str(bar))
	assert_almost(bar.get_center().x, 800.0)


func test_a_small_button_grows_to_a_fingertip_and_a_big_one_is_left_alone() -> void:
	var small := Button.new()
	small.custom_minimum_size = Vector2(40, 48)
	TouchRules.fit_tap(small)
	assert_eq(small.custom_minimum_size, Vector2(64, 64))
	var big := CheckButton.new()
	big.custom_minimum_size = Vector2(250, 86)
	TouchRules.fit_tap(big)
	assert_eq(big.custom_minimum_size, Vector2(250, 86))
	small.free()
	big.free()


func test_two_names_on_one_spot_part_by_a_line() -> void:
	for y in [-40.0, -8.0, 0.0, 8.0, 20.0, 40.0]:
		var gap := Vector2(12, y)
		var lift := Player.name_lift(gap, 100.0)
		assert_almost(absf(gap.y - lift), Player.NAME_LINE)   # up is positive, the screen's y runs down


func test_names_apart_stay_where_they_are() -> void:
	assert_almost(Player.name_lift(Vector2(140, 0), 100.0), 0.0)
	assert_almost(Player.name_lift(Vector2(0, 60), 100.0), 0.0)


func test_a_pc_draws_an_even_share_of_a_fast_screen() -> void:
	assert_eq(GraphicsQuality.pc_fps(60.0), 60)
	assert_eq(GraphicsQuality.pc_fps(75.0), 75)
	assert_eq(GraphicsQuality.pc_fps(120.0), 60)
	assert_eq(GraphicsQuality.pc_fps(144.0), 72)
	assert_eq(GraphicsQuality.pc_fps(165.0), 83)
	assert_eq(GraphicsQuality.pc_fps(0.0), 60, "unknown")
