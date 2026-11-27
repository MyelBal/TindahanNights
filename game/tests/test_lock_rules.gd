extends TestCase
## LockRules.pick_ahead: the creature nearest the way you look, ahead or beside, never behind, within reach.

const LOOK := Vector2(0, -1)


func _c(x: float, z: float, ok := true) -> Dictionary:
	return {"to": Vector2(x, z), "ok": ok}


func test_the_one_nearest_the_way_you_look_wins_not_the_nearest_in_metres() -> void:
	var cands := [_c(3, -1), _c(0.5, -12), _c(-6, -6)]
	assert_eq(LockRules.pick_ahead(cands, LOOK), 1, "almost straight ahead, though farther")


func test_beside_counts_and_behind_never_does() -> void:
	assert_eq(LockRules.pick_ahead([_c(5, 0.3)], LOOK), 0, "level with you, just behind the shoulder line: beside")
	assert_eq(LockRules.pick_ahead([_c(0, 4), _c(-1, 3)], LOOK), -1, "behind you")


func test_out_of_reach_dead_or_skipped_is_never_picked() -> void:
	assert_eq(LockRules.pick_ahead([_c(0, -(LockRules.REACH + 1.0))], LOOK), -1)
	assert_eq(LockRules.pick_ahead([_c(0, -5, false), _c(2, -5)], LOOK), 1)
	assert_eq(LockRules.pick_ahead([], LOOK), -1)


func test_near_equal_angles_go_to_the_nearer_creature() -> void:
	var cands := [_c(0.2, -15), _c(-0.3, -4)]
	assert_eq(LockRules.pick_ahead(cands, LOOK), 1)


func test_no_view_direction_picks_nothing() -> void:
	assert_eq(LockRules.pick_ahead([_c(0, -3)], Vector2.ZERO), -1)
