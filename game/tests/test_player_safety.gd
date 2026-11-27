extends TestCase
## Who can be hurt is decided by the phase, not by the camera view.


func test_store_hours_and_memories_are_safe() -> void:
	for ph in ["menu", "day", "summary", "memory"]:
		assert_true(Player.safe_phase(ph), ph)


func test_fights_hurt_whatever_the_view() -> void:
	for ph in ["night", "dawn", "expedition"]:
		assert_true(not Player.safe_phase(ph), ph)
	assert_true(not Player.safe_phase("someday"), "an unknown phase is not a safe one (fail closed)")
