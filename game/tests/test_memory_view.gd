extends TestCase
## MemoryView: the partner's screen runs the memory scene between the host's snapshots.

const DATA := {"classroom": ["a"], "talk": [], "montage": [], "bike_intro": []}


func _rules() -> Callable:
	return func(mem: Dictionary, dt: float, inp: Dictionary) -> void:
		MemoryRules.tick({"memory": mem, "money": 0}, dt, inp, DATA)


func _host(step: String, t: float, over := {}) -> Dictionary:
	var s := {"money": 0}
	MemoryRules.start(s)
	s.memory.step = step
	s.memory.t = t
	s.memory.merge(over, true)
	return s.memory


func test_the_scene_moves_between_snapshots() -> void:
	var v := MemoryView.new()
	var h := _host("pen", 0.2)
	var t0 := float(v.frame(h, 1.0 / 60.0, {}, 0.0, _rules()).t)
	var t1 := float(v.frame(h, 1.0 / 60.0, {}, 0.0, _rules()).t)
	assert_almost(t1 - t0, 1.0 / 60.0, 0.002, "the same snapshot, yet the clock runs")
	assert_almost(float(v.m.pen_ring), fmod(t1, 1.1), 0.0001, "the ring follows the drawn clock")


func test_a_snapshot_is_played_forward_by_the_delay() -> void:
	var v := MemoryView.new()
	var m := v.frame(_host("pen", 0.2), 0.0, {}, 0.1, _rules())
	assert_almost(float(m.t), 0.3, 0.002)
	m = MemoryView.new().frame(_host("pen", 0.2), 0.0, {}, 5.0, _rules())
	assert_almost(float(m.t), 0.2 + MemoryView.MAX_AHEAD, 0.002, "never further than MAX_AHEAD")


func test_a_correction_fades_in_instead_of_jumping() -> void:
	var v := MemoryView.new()
	var dt := 1.0 / 60.0
	v.frame(_host("pen", 0.2), dt, {}, 0.0, _rules())
	var before := float(v.frame(_host("pen", 0.2), dt, {}, 0.0, _rules()).t)   # a new dict: a new snapshot
	var host := _host("pen", 0.4)
	var after := float(v.frame(host, dt, {}, 0.0, _rules()).t)
	assert_true(after > before and after < 0.4, "between what was drawn and the host (%.3f)" % after)
	for i in 120:
		v.frame(host, dt, {}, 0.0, _rules())
	assert_almost(float(v.m.t), 0.4 + 121 * dt, 0.003, "and then it matches the host")


func test_a_big_correction_is_a_jump() -> void:
	var v := MemoryView.new()
	v.frame(_host("bike", 1.0, {"bike": 2.0}), 0.0, {}, 0.0, _rules())
	var m := v.frame(_host("bike", 1.0, {"bike": 9.0}), 0.0, {}, 0.0, _rules())
	assert_almost(float(m.bike), 9.0, 0.01, "7 m off: no fade")


func test_it_never_moves_to_the_next_part_on_its_own() -> void:
	var v := MemoryView.new()
	var h := _host("title", 3.95)
	for i in 30:
		v.frame(h, 1.0 / 60.0, {}, 0.0, _rules())
	assert_eq(str(v.m.step), "title", "the host moves the scene on")
	assert_true(float(v.m.t) <= 4.0 + 0.0001)


func test_my_pen_beat_lands_at_once_and_is_kept_until_the_host_has_it() -> void:
	var v := MemoryView.new()
	var dt := 1.0 / 60.0
	v.frame(_host("pen", 0.9), dt, {}, 0.0, _rules())
	var tap := {"her": MemInput.merge({}, {"q": [0.92, "pen:0"]}, "pen:0")}
	var m := v.frame(v.m, dt, tap, 0.0, _rules())   # same dict: not a new snapshot
	assert_true(v.hit, "the beat sounds now")
	assert_eq(int(m.pen), 1)
	m = v.frame(v.m, dt, tap, 0.0, _rules())
	assert_true(not v.hit, "one press, one beat")
	m = v.frame(_host("pen", 0.95), dt, {}, 0.0, _rules())   # the host has not had it yet
	assert_eq(int(m.pen), 1, "not taken back while it is on its way")
	for i in int(MemoryView.KEEP_HIT / dt) + 2:
		v.frame(v.m, dt, {}, 0.0, _rules())
	m = v.frame(_host("pen", 1.9), dt, {}, 0.0, _rules())
	assert_eq(int(m.pen), 0, "the host never counted it: its word stands")


func test_held_drops_taps_but_keeps_held_keys() -> void:
	var inp := {"her": MemInput.merge({"w": true}, {"q": [1.0, "pen:0"], "w": [1.0, "pen:0"]}, "pen:0")}
	var h := MemoryView._held(inp)
	assert_true(not bool(h.her.q), "a tap is gone after its first step")
	assert_true(bool(h.her.w), "a held key stays")
	assert_true(not h.her.has("q_at") and not h.her.has("q_tap"))


func test_the_last_beat_sounds_too() -> void:
	var v := MemoryView.new()
	var dt := 1.0 / 60.0
	v.frame(_host("pen", 0.9, {"pen": MemoryRules.PEN_HITS - 1}), dt, {}, 0.0, _rules())
	var tap := {"her": MemInput.merge({}, {"q": [0.92, "pen:0"]}, "pen:0")}
	v.frame(v.m, dt, tap, 0.0, _rules())
	assert_true(v.hit, "the fifth beat ends the pen part, and still sounds at once")
	assert_eq(str(v.m.step), "pen", "the next part is still the host's to start")
