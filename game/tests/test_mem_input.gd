extends TestCase
## MemInput: memory keys go only when they change, a press is never lost, and the host trusts nothing odd.


func _keys(over := {}) -> Dictionary:
	var k := {"w": false, "a": false, "d": false, "f": false, "q": false, "e": false}
	k.merge(over, true)
	return k


func test_first_update_always_sends_then_only_changes() -> void:
	var mi := MemInput.new()
	assert_true(not mi.update(_keys(), [], 0.0, "pen:0").is_empty(), "the first packet claims the role")
	assert_true(mi.update(_keys(), [], 0.1, "pen:0").is_empty(), "nothing changed: nothing sent")
	var p := mi.update(_keys({"w": true}), [], 0.2, "pen:0")
	assert_true(bool(p.held.w))
	assert_eq(p.taps.w, [0.2, "pen:0"], "a new press is also a tap, with the time and part I saw")
	assert_true(mi.update(_keys({"w": true}), [], 0.3, "pen:0").is_empty(), "still held: nothing new")
	assert_true(not bool(mi.update(_keys(), [], 0.4, "pen:0").held.w), "the release goes too")


func test_tap_only_keys_are_never_held() -> void:
	var mi := MemInput.new()
	mi.update(_keys(), ["q", "e"], 0.0, "pen:0")
	var p := mi.update(_keys({"q": true}), ["q", "e"], 1.0, "pen:0")
	assert_true(not bool(p.held.q), "holding Q is not a beat every tick")
	assert_eq(p.taps.q, [1.0, "pen:0"])
	assert_true(mi.update(_keys({"q": true}), ["q", "e"], 1.1, "pen:0").is_empty())
	mi.update(_keys(), ["q", "e"], 1.2, "pen:0")
	assert_eq(mi.update(_keys({"q": true}), ["q", "e"], 1.3, "pen:0").taps.q, [1.3, "pen:0"], "pressed again: a new beat")


func test_reset_sends_at_once_again() -> void:
	var mi := MemInput.new()
	mi.update(_keys(), [], 0.0, "x:0")
	mi.reset()
	assert_true(not mi.update(_keys(), [], 0.0, "x:0").is_empty())


func test_step_key_names_the_part() -> void:
	assert_eq(MemInput.step_key({"step": "pen"}), "pen:0")
	assert_eq(MemInput.step_key({"beat": 3}), ":3")
	assert_true(MemInput.step_key({"step": "beat", "beat": 2}) != MemInput.step_key({"step": "beat", "beat": 3}))


func test_clean_fails_closed() -> void:
	assert_eq(MemInput.clean({"q": true}, {"q": [1.5, "pen:0"]}), {"held": {"q": true}, "taps": {"q": [1.5, "pen:0"]}})
	assert_eq(MemInput.clean({"q": true}, {"q": [1, "pen:0"]}).taps.q, [1.0, "pen:0"], "an int time is a time")
	assert_true(MemInput.clean({"x": true}, {}).is_empty(), "unknown key")
	assert_true(MemInput.clean({"q": 1}, {}).is_empty(), "held must be a bool")
	assert_true(MemInput.clean({}, {"q": [1.0]}).is_empty(), "a tap is [time, part]")
	assert_true(MemInput.clean({}, {"q": ["a", "pen:0"]}).is_empty())
	assert_true(MemInput.clean({}, {"q": [1.0, 5]}).is_empty())
	assert_true(MemInput.clean([], {}).is_empty())
	assert_true(MemInput.clean({}, null).is_empty())


func test_merge_latches_a_tap_for_its_part_only() -> void:
	var m := MemInput.merge({"w": true}, {"q": [2.5, "pen:0"], "e": [2.0, "gaze:0"]}, "pen:0")
	assert_true(bool(m.w))
	assert_true(bool(m.q), "the tap is a press this tick")
	assert_almost(float(m.q_at), 2.5, 0.0001)
	assert_true(bool(m.get("q_tap", false)), "not held: only this tick")
	assert_true(not bool(m.e), "a tap for a part that is over is dropped")
	assert_true(not m.has("e_at"))
	var held := MemInput.merge({"f": true}, {"f": [1.0, "beat:2"]}, "beat:2")
	assert_true(not held.has("f_tap"), "held as well: it stays pressed")
	assert_almost(float(held.f_at), 1.0, 0.0001)
