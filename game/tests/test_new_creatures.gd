extends TestCase
## The Action update's creatures: stats, names, bounties, models, the brains' pure rules.

const NEW := ["bungisngis", "nuno", "bakunawa"]
const WaveDirector := preload("res://scripts/wave_director.gd")


func test_every_new_kind_is_complete() -> void:
	for k in NEW + ["sigbin"]:
		assert_true(Zombie.STATS.has(k), "stats for " + k)
		assert_true(FolkloreModels.NAMES.has(k), "name for " + k)
		assert_true(StoreRules.BOUNTY.has(k), "bounty for " + k)
		assert_eq(DeathFx.palette(k).size(), 5, "palette for " + k)
		var r := FolkloreModels.build(k)
		assert_true(r.meshes.size() > 0, "a model for " + k)
		assert_true(FolkloreModels.mesh_box(r.model).size.y > 0.3, k + " has height")
		r.model.free()
	assert_eq(int(StoreRules.BOUNTY.bakunawa), 0, "the event pays for the serpent, not the bounty")
	assert_true(not "bakunawa".begins_with("boss"), "no boss prefix: no pillar, crown or boss music")
	assert_true("bakunawa" in FolkloreModels.FLYING, "the serpent flies")


func test_no_new_kind_is_in_night_one_and_a_few_come_later() -> void:
	assert_true(not WaveDirector.newcomers(1).has("nuno"))
	assert_true(not WaveDirector.newcomers(1).has("bungisngis"))
	assert_true(not WaveDirector.newcomers(2).has("bungisngis"))
	var n3: Dictionary = WaveDirector.newcomers(3)
	assert_eq(int(n3.nuno), 2)
	assert_eq(int(n3.bungisngis), 2)
	assert_true(not WaveDirector.newcomers(9).has("bakunawa"), "the serpent is an event, never a wave kind")


func test_the_harbor_swaps_both() -> void:
	var roster := TownRules.roster({"town": "harbor"})
	assert_eq(roster.bungisngis, "jiangshi")
	assert_eq(roster.nuno, "toyol")


func test_the_rock_is_not_a_final_boss_skill() -> void:
	assert_true(FinalBossRules.SKILLS.has("rock"))
	assert_true(not "rock" in FinalBossRules.SKILL_ORDER, "or the final boss would cast it")
	var st := {}
	assert_true(FinalBossRules.afflict(st, "rock"))
	assert_almost(float(st.stun), 4.0)


func test_make_gives_each_kind_its_own_brain_and_the_rest_none() -> void:
	var expect := {"sigbin": "SigbinBrain", "bungisngis": "BungisngisBrain", "nuno": "NunoBrain", "bakunawa": "BakunawaBrain"}
	for k in expect:
		var z := Zombie.new()
		z.type = k
		var b := CreatureBrain.make(z)
		assert_true(b != null and b.get_script().get_global_name() == expect[k], "brain for " + k)
		z.free()
	for k in ["walker", "brute", "santelmo", "boss"]:
		var z := Zombie.new()
		z.type = k
		assert_true(CreatureBrain.make(z) == null, "no brain for " + k)
		z.free()


func test_a_sigbin_is_seen_at_its_edges() -> void:
	assert_true(SigbinBrain.revealed(6.9, 9.0, false, 30.0), "a player at 6.9 m")
	assert_true(not SigbinBrain.revealed(7.1, 9.0, false, 30.0), "a player at 7.1 m")
	assert_true(SigbinBrain.revealed(20.0, 2.4, false, 30.0), "hit 2.4 s ago")
	assert_true(not SigbinBrain.revealed(20.0, 2.6, false, 30.0), "hit 2.6 s ago")
	assert_true(SigbinBrain.revealed(20.0, 9.0, true, 30.0), "burning")
	assert_true(SigbinBrain.revealed(20.0, 9.0, false, 9.9), "near the store: towers get a fair shot")
	assert_true(not SigbinBrain.revealed(20.0, 9.0, false, 10.1))


func test_a_laughing_giant_is_dazed_by_a_head_hit_and_throws_otherwise() -> void:
	assert_eq(BungisngisBrain.next("laugh", 0.5, true, true), "dazed")
	assert_eq(BungisngisBrain.next("laugh", 0.5, true, false), "laugh")
	assert_eq(BungisngisBrain.next("laugh", 1.4, true, false), "throw")
	assert_eq(BungisngisBrain.next("throw", 0.7, true, false), "walk")
	assert_eq(BungisngisBrain.next("dazed", 2.9, true, false), "dazed")
	assert_eq(BungisngisBrain.next("dazed", 3.0, true, false), "walk")
	assert_eq(BungisngisBrain.next("walk", 7.0, false, false), "walk", "no target: it keeps walking")
	assert_eq(BungisngisBrain.next("walk", 7.0, true, false), "laugh")
	assert_eq(BungisngisBrain.next("sulk", 99.0, true, true), "walk", "an unknown state fails closed")


func test_a_nuno_never_digs_on_the_store_leg_and_always_comes_up() -> void:
	assert_eq(NunoBrain.next("mound", 7.0, 0.0, true), "walk")
	assert_eq(NunoBrain.next("mound", 7.0, 0.0, false), "dig")
	assert_eq(NunoBrain.next("mound", 6.9, 0.0, false), "mound")
	assert_eq(NunoBrain.next("dig", 2.4, 20.0, false), "dig", "at least 2.5 s")
	assert_eq(NunoBrain.next("dig", 3.0, 10.0, false), "dig", "and at least 11 m")
	assert_eq(NunoBrain.next("dig", 2.5, 11.0, false), "rise")
	assert_eq(NunoBrain.next("dig", 0.1, 0.0, true), "rise", "the lane ran out: up it comes, targetable")
	assert_eq(NunoBrain.next("dig", 12.0, 0.0, false), "rise", "stuck underground for 12 s: it surfaces anyway")
	assert_eq(NunoBrain.next("rise", 0.8, 0.0, false), "mound")
	assert_eq(NunoBrain.next("bogus", 0.0, 0.0, false), "walk")
