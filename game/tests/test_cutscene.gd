extends TestCase
## The cutscene kit: its pure rules, one-at-a-time, and `finished` exactly once. The runner builds nodes before the
## tree runs (they are never `inside_tree`, so `_ready` does not run): what the scene takes from the world and gives
## back (3D, camera, lock, mouse, HUD layers) is checked in the game window (--scene=ID), not here.


## A stage with the two things a spec's stage must have.
class FakeStage extends Node3D:
	var cam := Camera3D.new()
	var last_t := -1.0

	func _ready() -> void:
		add_child(cam)

	func scene_time(t: float, _delta: float) -> void:
		last_t = t


func _spec(id := "t", length := 2.0) -> CutsceneSpec:
	var sp := CutsceneSpec.new()
	sp.id = id
	sp.length = length
	sp.stage = FakeStage.new()
	return sp


func test_line_at_before_in_and_after() -> void:
	var lines := [[1.0, 2.0, "hello"]]
	assert_eq(CutsceneSpec.line_at(lines, 0.5).text, "")
	assert_eq(CutsceneSpec.line_at(lines, 1.0).text, "hello")
	assert_almost(CutsceneSpec.line_at(lines, 1.0).alpha, 0.0)
	assert_almost(CutsceneSpec.line_at(lines, 2.0).alpha, 1.0)
	assert_true(CutsceneSpec.line_at(lines, 2.9).alpha < 1.0, "fades out at the end")
	assert_eq(CutsceneSpec.line_at(lines, 3.0).text, "", "the line ends at at + seconds")
	assert_eq(CutsceneSpec.line_at([], 1.0).text, "")


func test_every_cue_is_due_exactly_once_over_uneven_steps() -> void:
	var cues := [[0.0, "a", 0.0, 0.0], [0.5, "b", 0.0, 0.0], [1.0, "c", 0.0, 0.0], [2.5, "d", 0.0, 0.0]]
	var steps := [0.03, 0.1, 0.0, 0.31, 0.5, 0.07, 0.09, 0.7, 0.25, 0.99]
	var t := 0.0
	var prev := -1.0   # the kit starts below zero so a cue at 0.0 fires
	var fired := {}
	for st in steps:
		t += float(st)
		for c in CutsceneSpec.cues_due(cues, prev, t):
			fired[c[1]] = int(fired.get(c[1], 0)) + 1
		prev = t
	for k in ["a", "b", "c", "d"]:
		assert_eq(fired.get(k, 0), 1, "cue %s" % k)


func test_a_second_scene_is_refused_and_its_stage_freed() -> void:
	var host := Node.new()
	tree.root.add_child(host)
	var first := Cutscene.play(host, _spec("one"))
	assert_true(first != null)
	assert_true(Cutscene.is_playing())
	var stage2 := FakeStage.new()
	var sp2 := _spec("two")
	sp2.stage.free()
	sp2.stage = stage2
	assert_true(Cutscene.play(host, sp2) == null, "one at a time")
	assert_true(not is_instance_valid(stage2), "the refused spec's stage is freed")
	first.skip()
	assert_true(not Cutscene.is_playing())
	host.free()


func test_finished_fires_once_however_it_ends() -> void:
	var host := Node.new()
	tree.root.add_child(host)
	var cs := Cutscene.play(host, _spec("x"))
	var count := [0, true]
	cs.finished.connect(func(_id: String, skipped: bool) -> void:
		count[0] += 1
		count[1] = skipped)
	cs.skip()
	cs.skip()
	assert_eq(count[0], 1)
	assert_true(bool(count[1]))
	host.free()


func test_unknown_stage_is_refused() -> void:
	var host := Node.new()
	tree.root.add_child(host)
	var sp := CutsceneSpec.new()   # no stage at all
	assert_true(Cutscene.play(host, sp) == null)
	assert_true(Cutscene.play(host, null) == null)
	host.free()
