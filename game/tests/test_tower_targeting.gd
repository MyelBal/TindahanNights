extends TestCase
## TowerRules.pick_target (dictionary list) and pick_target_arrays (the array form the towers use) share one rule.


func test_both_forms_pick_the_same_creature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for round in 200:
		var n := rng.randi_range(0, 12)
		var list: Array = []
		var pos := PackedVector3Array()
		var prog := PackedFloat64Array()
		var hp := PackedFloat64Array()
		var air := PackedByteArray()
		for i in n:
			# Coarse values on purpose, so progress / hp / distance ties happen.
			var p := Vector3(float(rng.randi_range(-6, 6)), 0.0, float(rng.randi_range(-6, 6)))
			var pr := float(rng.randi_range(0, 4))
			var h := float(rng.randi_range(1, 4) * 10)
			var a := rng.randf() < 0.3
			list.append({"pos": p, "progress": pr, "hp": h, "air": a})
			pos.append(p)
			prog.append(pr)
			hp.append(h)
			air.append(1 if a else 0)
		var from := Vector3(float(rng.randi_range(-3, 3)), 0.0, float(rng.randi_range(-3, 3)))
		var range_m := float(rng.randi_range(2, 9))
		for mode in TowerRules.MODES:
			for air_ok in [true, false]:
				var a_pick := TowerRules.pick_target(from, range_m, list, mode, air_ok)
				var b_pick := TowerRules.pick_target_arrays(pos, prog, hp, air, from, range_m, mode, air_ok)
				assert_eq(b_pick, a_pick, "round %d %s air=%s" % [round, mode, str(air_ok)])
				assert_eq(_reference(list, from, range_m, mode, air_ok), a_pick, "reference, round %d %s" % [round, mode])


func test_taken_indices_are_left_out() -> void:
	var pos := PackedVector3Array([Vector3(1, 0, 0), Vector3(2, 0, 0)])
	var prog := PackedFloat64Array([5.0, 3.0])
	var hp := PackedFloat64Array([10.0, 10.0])
	var air := PackedByteArray([0, 0])
	assert_eq(TowerRules.pick_target_arrays(pos, prog, hp, air, Vector3.ZERO, 10.0), 0)
	assert_eq(TowerRules.pick_target_arrays(pos, prog, hp, air, Vector3.ZERO, 10.0, "first", true, {0: true}), 1)
	assert_eq(TowerRules.pick_target_arrays(pos, prog, hp, air, Vector3.ZERO, 10.0, "first", true, {0: true, 1: true}), -1)


## The rule written out independently (sort by score, lowest index first among ties), to pin the shared code.
func _reference(list: Array, from: Vector3, range_m: float, mode: String, air_ok: bool) -> int:
	var best := -1
	var best_score := 0.0
	for i in list.size():
		var e: Dictionary = list[i]
		var d := Vector2(e.pos.x - from.x, e.pos.z - from.z).length()
		if d > range_m or (e.air and not air_ok):
			continue
		var score: float = -d if mode == "near" else (float(e.hp) if mode == "strong" else float(e.progress))
		if best < 0 or score > best_score:
			best = i
			best_score = score
	return best
