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


func test_his_house_tour_takes_every_standing_house_then_the_store() -> void:
	var s := _finale()
	var tour := FinalBossRules.house_tour(s, "south_w")
	assert_eq(tour.size(), HouseRules.HOUSES.size(), "every neighbor's house")
	var ids := []
	for st in tour:
		ids.append(int(st.id))
		assert_true(int(st.wp) >= 0 and int(st.wp) < LaneMap.path("south_w").size())
	ids.sort()
	assert_eq(ids, range(HouseRules.HOUSES.size()), "each once")
	var first := HouseRules.center(int(tour[0].id))
	for id in HouseRules.HOUSES.size():
		assert_true(_d(LaneMap.path("south_w")[0], first) <= _d(LaneMap.path("south_w")[0], HouseRules.center(id)) + 0.01, "nearest to his cave first")
	s.houses[str(tour[0].id)].hp = 0
	assert_eq(FinalBossRules.house_tour(s, "south_w").size(), HouseRules.HOUSES.size() - 1, "a ruin is skipped")
	for id in HouseRules.HOUSES.size():
		s.houses[str(id)].hp = 0
	assert_eq(FinalBossRules.house_tour(s, "south_w"), [], "nothing left: straight to the store")


func _d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## User: "make sure that you strategically planned that this is possible to beat ... but requires really good
## setup of towers and railguns". His HP at the finale against the damage a defense deals over his walk (house
## tour, then the store): EXPOSE is the share of that time a tower has him in reach and is not stunned or
## blighted. Two evolved railguns with support win; one railgun alone, or a row of level-2 turrets, do not.
const EXPOSE := 0.5


func test_a_strong_defense_beats_him_and_a_weak_one_does_not() -> void:
	var s := _finale()
	var zs: GDScript = load("res://scripts/zombie.gd")
	var st: Dictionary = zs.STATS["boss_sitan"]
	var house_sec := ceilf(float(HouseRules.HP) / float(st.dmg)) * float(zs.ATTACK_COOLDOWN)
	var secs := FinalBossRules.fight_seconds(s, "south_w", float(st.speed), house_sec)
	assert_true(secs > 60.0, "a long walk: time to fight him (%d s)" % int(secs))
	var hp := FinalBossRules.hp(preload("res://scripts/wave_director.gd").hp_mult(24, 24), 1)
	var parol := 1.0 + float(TowerRules.stats("parol", 3).buff)
	var strong := (2.0 * TowerRules.dps("railgun", 3) + 2.0 * TowerRules.dps("turret", 3, "b") + TowerRules.dps("cannon", 3) \
			+ TowerRules.dps("airfield", 3)) * parol * EXPOSE
	var one_rail := TowerRules.dps("railgun", 3) * parol * EXPOSE
	var turrets := 6.0 * TowerRules.dps("turret", 2) * EXPOSE
	assert_true(strong * secs > hp, "a strong defense: %d dealt vs %d HP" % [int(strong * secs), hp])
	assert_true(one_rail * secs < hp, "one railgun is not enough: %d vs %d" % [int(one_rail * secs), hp])
	assert_true(turrets * secs < hp, "level-2 turrets are not enough: %d vs %d" % [int(turrets * secs), hp])


func test_both_twin_caves_break_and_the_pit_opens_between_them() -> void:
	var both := FinalBossRules.broken_caves("south_w")
	both.sort()
	assert_eq(both, ["south_e", "south_w"])
	assert_almost(FinalBossRules.pit_at("south_w").x, FinalBossRules.pit_at("south_e").x, 0.01, "one pit whichever of the two he takes")
	assert_eq(FinalBossRules.broken_caves("east"), ["east"], "a lone cave breaks alone")
	assert_almost(FinalBossRules.pit_r("east"), FinalBossRules.ONE_R)
	assert_eq(FinalBossRules.broken_caves("nowhere"), ["nowhere"], "an unknown lane breaks no one else's")
	for lane in LaneMap.ORDER:
		var pit := FinalBossRules.pit_at(lane)
		for l in FinalBossRules.broken_caves(lane):
			assert_true(_d(pit, CaveMouth.spawn_point(l)) < FinalBossRules.pit_r(lane), "the pit swallows cave " + l)
		assert_true(_d(FinalBossRules.pit_side(lane, 1.5), pit) > FinalBossRules.pit_r(lane), "he blinks back beside it, not over it")
		assert_true(_d(FinalBossRules.pit_side(lane, 1.5), LaneMap.path(lane)[0]) < _d(pit, LaneMap.path(lane)[0]), "on the town side")


func test_his_climb_fits_its_beat_and_ends_where_the_host_stands_him() -> void:
	var b := FinalBossRules.BEATS
	assert_true(SitanClimb.END <= float(b.speak) - float(b.burst), "done before he speaks")
	assert_almost(FinalBossRules.REST_OUT, SitanClimb.REST_Z)
	var p := SitanClimb.pose_at(SitanClimb.END)
	assert_almost(float(p.y), 0.0, 0.02, "standing on the ground")
	assert_almost(float(p.z), SitanClimb.REST_Z, 0.02)
	p = SitanClimb.pose_at(0.0)
	assert_true(float(p.y) < -12.0, "all of him is under the ground when it breaks (%.1f)" % float(p.y))


func test_his_climb_never_jumps() -> void:
	var last := SitanClimb.pose_at(0.0)
	var dt := 1.0 / 120.0
	for i in range(1, int(SitanClimb.END / dt)):
		var p := SitanClimb.pose_at(i * dt)
		for k in p:
			var d := absf(float(p[k]) - float(last[k]))
			assert_true(d < (0.35 if k in ["y", "z"] else 0.3), "%s jumps %.2f at %.2f s" % [k, d, i * dt])
		last = p


func test_his_planted_claw_stays_on_the_rim_while_he_hauls() -> void:
	for i in 40:
		var c := SitanClimb.CLAW_HIT + 0.02 + (SitanClimb.FOOT_HIT - 0.45 - SitanClimb.CLAW_HIT) * i / 40.0
		var p := SitanClimb.pose_at(c)
		var hip := Vector2(float(p.z), float(p.y) + SitanClimb.HIP)
		var shoulder := hip + Vector2(sin(float(p.lean)), cos(float(p.lean))) * SitanClimb.TORSO
		var a := float(p.arm_l) + float(p.lean)
		var hand := shoulder + Vector2(-sin(a), -cos(a)) * SitanClimb.ARM
		assert_true(hand.distance_to(Vector2(SitanClimb.GRIP_Z, 0.0)) < 0.12, "hand at %s, %.2f s" % [hand, c])


func test_his_planted_foot_stays_put_while_he_rises_over_it() -> void:
	for i in 30:
		var c := SitanClimb.FOOT_HIT + 0.2 + (SitanClimb.FOOT2_HIT - 0.1 - SitanClimb.FOOT_HIT - 0.2) * i / 30.0
		var p := SitanClimb.pose_at(c)
		var foot := Vector2(float(p.z) - sin(float(p.leg_l)) * SitanClimb.HIP, float(p.y) + SitanClimb.HIP - cos(float(p.leg_l)) * SitanClimb.HIP)
		assert_true(foot.distance_to(Vector2(SitanClimb.FOOT_Z, 0.0)) < 0.3, "foot at %s, %.2f s" % [foot, c])


func test_his_goons_come_in_bounded_packs() -> void:
	var zs: GDScript = load("res://scripts/zombie.gd")
	assert_eq(FinalBossRules.goons_due(0.0, -1.0), 0, "none before the ground breaks")
	assert_true(FinalBossRules.GOON_FIRST_AT >= float(FinalBossRules.BEATS.burst))
	assert_eq(FinalBossRules.goons_due(float(FinalBossRules.BEATS.speak), -1.0), FinalBossRules.GOON_FIRST, "the first pack is out as he speaks")
	assert_eq(FinalBossRules.goons_due(24.0, 0.0), FinalBossRules.GOON_FIRST)
	assert_eq(FinalBossRules.goons_due(24.0, FinalBossRules.GOON_EVERY), FinalBossRules.GOON_FIRST + FinalBossRules.GOON_PACK)
	assert_eq(FinalBossRules.goons_due(24.0, 1.0e6), FinalBossRules.GOON_TOTAL, "never more than the total")
	assert_eq(FinalBossRules.goon("nobody", "south_w", 0), {}, "an unknown boss brings none")
	assert_eq(FinalBossRules.goon("boss_sitan", "south_w", FinalBossRules.GOON_TOTAL), {})
	var hp := 0
	for i in FinalBossRules.GOON_TOTAL:
		var g := FinalBossRules.goon("boss_sitan", "south_w", i)
		assert_true(zs.STATS.has(g.type) and not str(g.type).begins_with("boss"), "a real creature, never a boss: " + str(g.type))
		assert_true(not (g.type in FolkloreModels.FLYING), "they climb: no flyers")
		assert_true(LaneMap.LANES.has(g.lane))
		assert_true(_d(g.at, FinalBossRules.pit_at("south_w")) < FinalBossRules.pit_r("south_w") + 0.5, "at the pit")
		hp += int(zs.STATS[g.type].hp)
	assert_true(hp < FinalBossRules.HP_BASE * 0.1, "all of them together are under a tenth of his health (%d)" % hp)


func test_his_death_scene_runs_kneel_crack_burst_title_end() -> void:
	assert_eq(FinalBossRules.death_beat_at(0.0), "kneel")
	assert_eq(FinalBossRules.death_beat_at(3.2), "crack")
	assert_eq(FinalBossRules.death_beat_at(5.0), "burst")
	assert_eq(FinalBossRules.death_beat_at(7.0), "title")
	assert_eq(FinalBossRules.death_beat_at(99.0), "end")
	assert_true(float(FinalBossRules.DEATH_BEATS.burst) + FinalBossRules.HEAL_SEC <= float(FinalBossRules.DEATH_BEATS.end) + 0.01,
			"the rot has healed before the dawn")
	var lines := FinalBossRules.all_lines("boss_sitan")
	assert_eq(lines.size(), FinalBossRules.LINES.boss_sitan.size() + 1, "his entrance lines, then his last")
	assert_eq(lines[lines.size() - 1], FinalBossRules.DEATH_LINE.boss_sitan)


func test_he_blinks_to_each_house_and_casting_roots_him() -> void:
	var s := _finale()
	var share := FinalBossRules.stall_share()
	assert_true(share > 0.2 and share < 0.6, "casting roots him for a real share of his walk (%.2f)" % share)
	var walk := FinalBossRules.walk_seconds(Array(LaneMap.path("south_w")), 0.8)
	var all := FinalBossRules.fight_seconds(s, "south_w", 0.8, 2.0)
	var n := FinalBossRules.house_tour(s, "south_w").size()
	assert_almost(all, walk / (1.0 - share) + n * (FinalBossRules.BLINK_SEC + 2.0) + FinalBossRules.BLINK_SEC, 0.01,
			"a blink and a smash per house, a blink home, then the lane")
	for id in HouseRules.HOUSES.size():
		s.houses[str(id)].hp = 0
	assert_almost(FinalBossRules.fight_seconds(s, "south_w", 0.8, 2.0), walk / (1.0 - share), 0.01, "no house left: no blinks")


func _speaking() -> Dictionary:
	return {"day": 25, "night": {"final": {"stage": "summon"}}}


func test_a_skip_vote_counts_once_a_player_and_only_for_this_speech() -> void:
	var s := _speaking()
	assert_eq(FinalBossRules.vote_skip(s, 1, 25, 3.0), "ok")
	assert_eq(FinalBossRules.vote_skip(s, 1, 25, 3.0), "again", "a double hold is one vote")
	assert_eq(s.night.final.skip, [1])
	assert_eq(FinalBossRules.vote_skip(s, 7, 24, 3.0), "late", "another night's vote")


func test_one_of_two_holding_skips_nothing() -> void:
	var s := _speaking()
	FinalBossRules.vote_skip(s, 1, 25, 3.0)
	assert_true(not FinalBossRules.skip_agreed(s, [1, 7], 10.0))
	assert_eq(FinalBossRules.skip_votes(s, [1, 7]), 1)
	FinalBossRules.vote_skip(s, 7, 25, 10.0)
	assert_true(FinalBossRules.skip_agreed(s, [1, 7], 10.0))
	assert_true(not FinalBossRules.skip_agreed(s, [1, 7], float(FinalBossRules.BEATS.awake)), "it happens once")


func test_a_partner_who_leaves_is_taken_out_of_the_count() -> void:
	var s := _speaking()
	FinalBossRules.vote_skip(s, 1, 25, 3.0)
	assert_true(FinalBossRules.skip_agreed(s, [1], 8.0), "the one who stayed already held")
	var other := _speaking()
	FinalBossRules.vote_skip(other, 7, 25, 3.0)
	assert_true(not FinalBossRules.skip_agreed(other, [1], 8.0), "a vote that left is not the host's")


func test_a_vote_after_he_wakes_or_before_he_comes_is_refused() -> void:
	var s := _speaking()
	assert_eq(FinalBossRules.vote_skip(s, 1, 25, float(FinalBossRules.BEATS.awake)), "late", "the flight is not the speech")
	for stage in ["", "awake", "down", "nonsense"]:
		s.night.final.stage = stage
		assert_eq(FinalBossRules.vote_skip(s, 1, 25, 3.0), "late", stage)
		assert_true(not FinalBossRules.skip_agreed(s, [1], 3.0), stage)
	assert_eq(FinalBossRules.vote_skip({"day": 25}, 1, 25, 3.0), "late")


func test_the_skip_request_is_known_only_by_night_with_the_day_seen() -> void:
	assert_eq(RequestRules.refusal("final_skip", [25], "night"), "")
	assert_eq(RequestRules.refusal("final_skip", [25], "day"), "phase")
	assert_eq(RequestRules.refusal("final_skip", [], "night"), "args")
	assert_eq(RequestRules.refusal("final_skip", ["25"], "night"), "args")


func _hold() -> FinalSkipHold:
	var h := FinalSkipHold.new()
	h.step(FinalSkipHold.SHOW_AT)
	return h


func test_only_a_held_press_votes_and_only_once() -> void:
	var h := _hold()
	var votes := [0]
	h.held.connect(func() -> void: votes[0] += 1)
	h.press("finger0")
	h.step(0.3)
	h.release("finger0")
	h.step(1.0)
	assert_eq(votes[0], 0, "a tap does nothing")
	h.press("finger0")
	h.step(0.5)
	h.step(0.5)
	h.press("finger0")
	h.step(1.0)
	assert_eq(votes[0], 1)
	h.free()


func test_what_was_down_before_the_hint_or_under_a_menu_does_not_count() -> void:
	var h := FinalSkipHold.new()
	h.press("key32")
	h.step(FinalSkipHold.SHOW_AT + 2.0)
	assert_true(not h.voted, "held since before the scene")
	h.press("key32")
	h.step(0.5)
	h.step(0.5, true)
	assert_true(not h.voted, "a menu opened")
	assert_eq(h.progress(), 0.0)
	h.free()
