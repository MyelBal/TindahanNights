extends TestCase
## VitalsNotch: the bottom-centre health and rounds (user 2026-12-03).


func test_the_rounds_turn_from_white_to_red_as_the_magazine_empties() -> void:
	assert_eq(VitalsNotch.ammo_color(12, 12), VitalsNotch.WHITE, "full: white")
	assert_true(VitalsNotch.ammo_color(0, 12).is_equal_approx(VitalsNotch.EMPTY_RED), "empty: red")
	var prev_g := 2.0
	for a in range(12, -1, -1):
		var c := VitalsNotch.ammo_color(a, 12)
		assert_true(c.g <= prev_g + 0.0001, "warms steadily: %d rounds %s" % [a, c])
		prev_g = c.g
	assert_eq(VitalsNotch.ammo_color(0, 0), VitalsNotch.WHITE, "no magazine: no warning")


func test_a_reload_ends_with_a_pump_that_settles() -> void:
	assert_almost(VitalsNotch.pump_scale(-1.0), 1.0, 0.0001, "no pump")
	assert_almost(VitalsNotch.pump_scale(VitalsNotch.PUMP_SEC), 1.0, 0.0001, "settled")
	assert_true(VitalsNotch.pump_scale(VitalsNotch.PUMP_SEC * 0.3) > 1.2, "it swells")
	assert_eq(VitalsNotch.pump_pips(0.0, 12), 0, "the pips start empty")
	assert_eq(VitalsNotch.pump_pips(VitalsNotch.PUMP_SEC * 0.6, 12), 12, "and are all back by 60%")
	assert_eq(VitalsNotch.pump_pips(-1.0, 7), 7, "no pump: the rounds as they are")


func test_the_notch_stands_on_the_bottom_edge_and_leaves_the_phone_gun_button_its_gap() -> void:
	var pc := VitalsNotch.layout(Vector2(1600, 900), {})
	assert_almost(float(pc.bottom), 900.0, 0.001)
	assert_almost(float(pc.cx), 800.0, 0.001)
	var phone := VitalsNotch.layout(Vector2(1280, 720), {"center": Vector2(640, 635), "r": 53.0})
	assert_true(float(phone.gap) > 106.0, "wider than the gun button")
	assert_true(float(phone.top) > 635.0 and float(phone.top) < 688.0, "its top crosses the button")
	var pts := VitalsNotch.shape(800, 842, 900, 600, 30)
	assert_almost(pts[0].y, 900.0, 0.001, "starts on the edge")
	assert_almost(pts[pts.size() - 1].y, 900.0, 0.001, "ends on the edge")


func test_the_gun_sits_in_an_arch_of_the_notch_own_outline() -> void:
	var c := Vector2(800, 846)
	var pts := VitalsNotch.shape(800, 842, 900, 600, 30, 40.0, c)
	var highest := 900.0
	for p in pts:
		highest = minf(highest, p.y)
	assert_almost(highest, c.y - 40.0, 0.5, "the arch rises over the medallion")
	for p in pts:
		assert_true(p.y <= 900.001, "never below the screen edge")
	var phone := VitalsNotch.shape(640, 654, 720, 520, 24, 59.0, Vector2(640, 635))
	var top := 720.0
	for p in phone:
		top = minf(top, p.y)
	assert_almost(top, 635.0 - 59.0, 0.5, "a phone: over the gun button")
