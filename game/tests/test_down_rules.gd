extends TestCase
## DownRules: a downed player always gets back up (user test 2026-11-27 round 6: both stayed lying down).


func test_alone_you_get_up_by_yourself() -> void:
	assert_true(DownRules.can_get_up_alone([]))


func test_a_standing_partner_revives_you_instead() -> void:
	assert_eq(DownRules.can_get_up_alone([false]), false)


func test_when_the_whole_team_is_down_everyone_gets_up_on_the_timer() -> void:
	assert_true(DownRules.can_get_up_alone([true]))


func test_every_safe_stretch_starts_with_everyone_standing() -> void:
	for e in ["day_start", "memory_start", "memory_end", "expedition_start"]:
		assert_true(DownRules.restores_on(e), e)
	for e in ["night_start", "kill", "result", ""]:
		assert_eq(DownRules.restores_on(e), false, e)


func test_safe_phases_never_keep_anyone_down() -> void:
	for p in ["day", "summary", "memory", "menu"]:
		assert_true(Player.safe_phase(p), p)
	for p in ["night", "expedition", "dawn"]:
		assert_eq(Player.safe_phase(p), false, p)
