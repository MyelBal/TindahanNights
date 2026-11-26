extends TestCase
## The final boss night's rules (docs/FINAL_BOSS.md): when he comes, the stage machine, the cutscene beats,
## his skills' targets, tower statuses, purify, and the rot.


func _finale() -> Dictionary:
	var s := {"day": 24, "night": {}}
	CampaignRules.data(s)["act"] = CampaignRules.FINALE
	return s


func test_he_is_summoned_only_on_the_finale_and_only_once() -> void:
	var s := _finale()
	assert_eq(FinalBossRules.boss_for(s), "boss_sitan")
	assert_true(FinalBossRules.should_summon(s), "finale, nothing summoned yet")
	assert_true(FinalBossRules.advance(s, "", "summon"))
	assert_true(not FinalBossRules.should_summon(s), "already summoned")
	assert_true(not FinalBossRules.advance(s, "", "summon"), "a second summon is refused")
	var normal := {"day": 10, "night": {}}
	assert_true(not FinalBossRules.should_summon(normal), "an ordinary night ends as before")
	var harbor := _finale()
	harbor["town"] = "harbor"
	if TownRules.id(harbor) == "harbor":
		assert_true(not FinalBossRules.should_summon(harbor), "a town without a final boss ends its finale the old way")


func test_the_stage_machine_moves_one_step_at_a_time() -> void:
	var s := _finale()
	assert_true(not FinalBossRules.advance(s, "", "awake"), "cannot skip the summon")
	assert_true(FinalBossRules.advance(s, "", "summon"))
	assert_true(not FinalBossRules.advance(s, "", "summon"), "replayed")
	assert_true(FinalBossRules.advance(s, "summon", "awake"))
	assert_true(FinalBossRules.advance(s, "awake", "down"))
	assert_true(not FinalBossRules.advance(s, "down", "x"), "nothing after down")
	assert_true(not FinalBossRules.advance(s, "bogus", "summon"), "unknown stage fails closed")
	assert_eq(FinalBossRules.stage(s), "down")


func test_his_lane_is_the_last_sub_boss_cave() -> void:
	assert_eq(FinalBossRules.pick_lane("north", ["south_w", "north"]), "north")
	assert_eq(FinalBossRules.pick_lane("", ["south_w", "north"]), "south_w")
	assert_eq(FinalBossRules.pick_lane("gone", ["east"]), "east", "a lane not open tonight falls back")


func test_hp_scales_with_night_and_players() -> void:
	assert_eq(FinalBossRules.hp(1.0, 1), FinalBossRules.HP_BASE)
	assert_eq(FinalBossRules.hp(2.0, 1), FinalBossRules.HP_BASE * 2)
	assert_eq(FinalBossRules.hp(1.0, 2), int(FinalBossRules.HP_BASE * 1.5))


func test_cutscene_beats_and_lines() -> void:
	assert_eq(FinalBossRules.beat_at(0.0), "dark")
	assert_eq(FinalBossRules.beat_at(7.6), "burst")
	assert_eq(FinalBossRules.beat_at(30.0), "awake")
	var sp := float(FinalBossRules.BEATS.speak)
	assert_eq(FinalBossRules.line_at(sp - 0.1, "boss_sitan"), -1)
	assert_eq(FinalBossRules.line_at(sp + 0.1, "boss_sitan"), 0)
	assert_eq(FinalBossRules.line_at(sp + FinalBossRules.LINE_SEC * 2 + 0.1, "boss_sitan"), 2)
	assert_eq(FinalBossRules.line_at(sp + FinalBossRules.LINE_SEC * 3 + 0.1, "boss_sitan"), -1)
	assert_true(sp + FinalBossRules.LINE_SEC * 3 <= float(FinalBossRules.BEATS.bleed), "every line is said before the sky bleeds")


func test_skills_hit_towers_in_reach_and_skip_warded_ones() -> void:
	var at := Vector3.ZERO
	var towers := [
		{"pad": 1, "pos": Vector3(5, 0, 0), "level": 1},
		{"pad": 2, "pos": Vector3(15, 0, 0), "level": 3},
		{"pad": 3, "pos": Vector3(0, 0, 8), "level": 2, "warded": true},
		{"pad": 4, "pos": Vector3(22, 0, 0), "level": 3},
	]
	assert_eq(FinalBossRules.skill_targets("gaze", at, towers), [1], "12 m")
	assert_eq(FinalBossRules.skill_targets("blight", at, towers), [1, 2], "18 m, the warded one spared")
	assert_eq(FinalBossRules.skill_targets("unmaking", at, towers), [2], "the highest level, nearest first")
	assert_eq(FinalBossRules.skill_targets("nope", at, towers), [], "unknown skill fails closed")


func test_statuses_stop_or_weaken_fire_and_purify_clears_them() -> void:
	var st := {}
	assert_true(FinalBossRules.afflict(st, "gaze"))
	assert_eq(FinalBossRules.fire_mult(st).rate, 0.0, "stunned: no shots")
	FinalBossRules.tick_status(st, 6.0)
	assert_eq(FinalBossRules.fire_mult(st).dmg, 1.0, "the stun wore off")
	FinalBossRules.afflict(st, "blight")
	assert_eq(FinalBossRules.fire_mult(st).dmg, FinalBossRules.BLIGHT_DMG)
	assert_true(FinalBossRules.afflicted(st))
	FinalBossRules.cleanse(st)
	assert_true(not FinalBossRules.afflicted(st), "purified")
	assert_true(not FinalBossRules.afflict(st, "unmaking"), "the ward shrugs it off")
	FinalBossRules.tick_status(st, FinalBossRules.WARD_SEC + 0.1)
	assert_true(st.is_empty(), "everything counted down")


func test_purify_cooldown_by_level_and_reach() -> void:
	assert_true(FinalBossRules.purify_cd(1) > FinalBossRules.purify_cd(2), "faster with levels")
	assert_true(FinalBossRules.purify_cd(3) < FinalBossRules.purify_cd(2), "evolved fastest")
	assert_eq(FinalBossRules.purify_cd(9), FinalBossRules.purify_cd(3), "clamped")
	var hit := FinalBossRules.purify_targets(Vector3.ZERO, 6.0, [{"pad": 1, "pos": Vector3(4, 0, 0)}, {"pad": 2, "pos": Vector3(9, 0, 0)}])
	assert_eq(hit, [1])
	assert_true(FinalBossRules.PURIFIERS.has("parol") and FinalBossRules.PURIFIERS.has("kampana") and FinalBossRules.PURIFIERS.size() == 2, "only these two purify")


func test_the_rot_rolls_out_from_the_cave_and_heals_back() -> void:
	assert_eq(FinalBossRules.rot_radius(0.0), 0.0)
	assert_eq(FinalBossRules.rot_radius(10.0), 10.0 * FinalBossRules.ROT_SPEED)
	assert_eq(FinalBossRules.rot_radius(1e6), FinalBossRules.ROT_MAX)
	assert_eq(FinalBossRules.rot_at(5.0, 30.0), 1.0, "well inside the front")
	assert_eq(FinalBossRules.rot_at(40.0, 30.0), 0.0, "beyond the front")
	assert_true(FinalBossRules.rot_at(27.0, 30.0) > 0.0 and FinalBossRules.rot_at(27.0, 30.0) < 1.0, "the soft edge")
	assert_eq(FinalBossRules.heal_radius(100.0, 0.0), 100.0)
	assert_eq(FinalBossRules.heal_radius(100.0, FinalBossRules.HEAL_SEC), 0.0)


func test_the_final_boss_is_the_biggest_creature_and_has_his_own_model() -> void:
	var Z = load("res://scripts/zombie.gd")
	for boss in FinalBossRules.BOSS.values():
		assert_true(Z.STATS.has(boss), "stats for " + boss)
		for k in Z.STATS:
			if k != boss:
				assert_true(float(Z.STATS[boss].scale) > float(Z.STATS[k].scale), "%s bigger than %s" % [boss, k])
		assert_true(FolkloreModels.NAMES.has(boss), "named")
		var r := FolkloreModels.build(boss)
		for part in ["head", "body", "arm_l", "arm_r", "leg_l", "leg_r"]:
			assert_true(r.has(part) and r[part] is Node3D, "%s has %s" % [boss, part])
		var gold := 0
		for c in (r.head as Node3D).get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh and ((c as MeshInstance3D).mesh.material as StandardMaterial3D).albedo_color == Color("ffd166"):
				gold += 1
		assert_eq(gold, 0, "no gold boss crown: his own crown of thorns")
		(r.model as Node3D).free()
