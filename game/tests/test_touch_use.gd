extends TestCase
## TouchUse: what the phone's USE button says at night.


func test_nothing_to_do_hides_the_button() -> void:
	assert_eq(TouchUse.label(false, "", false, INF), "")


func test_each_thing_names_itself() -> void:
	assert_eq(TouchUse.label(true, "", false, INF), "Revive")
	assert_eq(TouchUse.label(false, "up", false, INF), "Climb")
	assert_eq(TouchUse.label(false, "down", false, INF), "Climb down")
	assert_eq(TouchUse.label(false, "", true, INF), "Pat")


func test_a_downed_partner_wins_over_the_ladder_and_a_pat() -> void:
	assert_eq(TouchUse.label(true, "up", true, INF), "Revive")
	assert_eq(TouchUse.label(false, "down", true, INF), "Climb down")


func test_a_creature_close_by_hides_pat_but_never_revive_or_the_ladder() -> void:
	assert_eq(TouchUse.label(false, "", true, 9.0), "")
	assert_eq(TouchUse.label(false, "", true, 11.0), "Pat")
	assert_eq(TouchUse.label(true, "", true, 2.0), "Revive")
	assert_eq(TouchUse.label(false, "up", true, 2.0), "Climb")
