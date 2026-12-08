extends TestCase
## The left-handed preset: one mirror, used by the controls and by everything that keeps clear of them.

const SAFE := Rect2(60, 20, 1500, 690)   # a notch on the left, a smaller one on the right


func test_the_mirror_swaps_sides_inside_the_safe_area_and_undoes_itself() -> void:
	var p := Vector2(160, 600)
	var q := TouchRules.hand(p, SAFE, true)
	assert_eq(q, Vector2(1460, 600))
	assert_eq(TouchRules.hand(q, SAFE, true), p)
	assert_eq(TouchRules.hand(p, SAFE, false), p)


func test_a_mirrored_box_keeps_its_size_and_its_distance_from_the_other_edge() -> void:
	var r := Rect2(SAFE.position.x + 12, 156, 80, 80)
	var m := TouchRules.hand_rect(r, SAFE, true)
	assert_eq(m.size, r.size)
	assert_almost(SAFE.end.x - m.end.x, 12.0)
	assert_eq(m.position.y, r.position.y)
	assert_eq(TouchRules.hand_rect(r, SAFE, false), r)


## The autoloads are not in the runner's tree: the HUD gets the two Touch settings its layout reads.
class FakeTouch extends Node:
	var layout := {}
	var left_handed := false


class OwnTouchHud extends TouchHud:
	var touch := FakeTouch.new()

	func _touch() -> Node:
		return touch


## Every button, the stick and the drawer of the real TouchHud, both hands.
func test_every_control_changes_sides_and_stays_on_the_screen() -> void:
	var hud := OwnTouchHud.new()
	hud._ctx = hud._edit_ctx()
	hud._ctx["fight"] = true
	hud._u = 160.0
	hud._safe = SAFE
	hud._drawer_open = true
	hud._layout()
	var right: Dictionary = hud._btn.duplicate(true)
	var rows: Array = hud._drawer_rects.duplicate(true)
	var stick := hud._move_home()
	hud.touch.left_handed = true
	hud._layout()
	assert_eq(hud._btn.keys(), right.keys())
	for n: String in right:
		assert_true(hud._btn[n].c.is_equal_approx(TouchRules.hand(right[n].c, SAFE, true)), n)
		assert_true(SAFE.has_point(hud._btn[n].c), n)
	assert_true(hud._move_home().is_equal_approx(TouchRules.hand(stick, SAFE, true)))
	assert_true(hud._move_home().x > SAFE.get_center().x)
	assert_true(hud._btn.fire.c.x < SAFE.get_center().x)
	assert_true(not rows.is_empty())
	for i in rows.size():
		assert_true(hud._drawer_rects[i][0].is_equal_approx(TouchRules.hand_rect(rows[i][0], SAFE, true)), str(i))
	# A button the player moved keeps its right-handed place in the file and changes sides with the rest.
	hud.touch.layout["main"] = TouchRules.layout_entry(Vector2(900, 400), SAFE, 160.0)
	hud._layout()
	assert_true(hud._btn.fire.c.is_equal_approx(TouchRules.hand(Vector2(900, 400), SAFE, true)), str(hud._btn.fire.c))
	hud.touch.free()
	hud.free()
