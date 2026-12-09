extends TestCase
## Wave 2 creatures (Batibat, Bal-bal): complete in every table, when they come, their rules.

const WaveDirector := preload("res://scripts/wave_director.gd")
const NEW := ["batibat", "balbal"]


func test_every_kind_is_complete() -> void:
	for k in NEW:
		assert_true(Zombie.STATS.has(k), "stats for " + k)
		assert_true(FolkloreModels.NAMES.has(k), "name for " + k)
		assert_true(StoreRules.BOUNTY.has(k), "bounty for " + k)
		assert_true(DeathFx.PALETTES.has(k), "its own death colors: " + k)
		assert_true(CreatureBrain.DEBUT.has(k), "a debut card for " + k)
		assert_true(WaveDirector.UNLOCK.has(k), "a first wave for " + k)
		assert_true(TownRules.ROSTER.harbor.has(k), "the harbor swaps " + k)
		var r := FolkloreModels.build(k)
		assert_true(FolkloreModels.mesh_box(r.model).size.y > 0.5, k + " has a body")
		r.model.free()
		var z := Zombie.new()
		z.type = k
		assert_true(CreatureBrain.make(z) != null, "a brain for " + k)
		z.free()


func test_the_batibat_comes_from_night_nine() -> void:
	assert_true(not WaveDirector.newcomers(8).has("batibat"))
	assert_eq(int(WaveDirector.newcomers(9).batibat), 1)
	assert_eq(int(WaveDirector.newcomers(60).batibat), 3)
	assert_almost(float(Zombie.STATS.batibat.hp), float(Zombie.STATS.brute.hp) * 1.4)


func test_the_batibat_gets_up_in_time_or_when_the_tower_is_gone() -> void:
	assert_true(BatibatBrain.keeps_sitting(0.0, true))
	assert_true(not BatibatBrain.keeps_sitting(BatibatBrain.SIT_SEC, true))
	assert_true(not BatibatBrain.keeps_sitting(0.1, false))


func test_she_takes_more_only_while_sitting() -> void:
	var b := BatibatBrain.new()
	assert_eq(b.on_hit(10, ""), 10)
	b._sitting = true
	assert_eq(b.on_hit(10, ""), 15)


func test_a_tower_never_stays_asleep() -> void:
	var status := {}   # a Tower's (the script needs the game's singletons, so its rule is tested alone)
	BatibatBrain.set_sleep(status, BatibatBrain.HOLD)
	assert_true(status.has("sleep"))
	FinalBossRules.cleanse(status)
	assert_true(status.has("sleep"), "a purify is not her getting up")
	FinalBossRules.tick_status(status, BatibatBrain.HOLD + 0.01)
	assert_true(not status.has("sleep"), "no refresh: it wakes by itself")
	BatibatBrain.set_sleep(status, 5.0)
	BatibatBrain.set_sleep(status, 0.0)
	assert_true(not status.has("sleep"), "woken at once")
	assert_true(BatibatBrain.REFRESH < BatibatBrain.HOLD, "she refreshes before it runs out")


func test_the_balbal_flies_and_comes_from_night_twelve() -> void:
	assert_true("balbal" in FolkloreModels.FLYING)
	assert_true(not WaveDirector.newcomers(11).has("balbal"))
	assert_eq(int(WaveDirector.newcomers(12).balbal), 2)
	assert_eq(int(WaveDirector.newcomers(60).balbal), 5)
	assert_almost(float(Zombie.STATS.balbal.hp), float(Zombie.STATS.flyer.hp) * 1.2)


func test_the_balbal_eats_the_near_dead_three_times() -> void:
	assert_true(BalbalBrain.can_gulp("walker", 5.0, 0, 50, 100))
	assert_true(not BalbalBrain.can_gulp("walker", 5.1, 0, 50, 100), "too far to smell")
	assert_true(not BalbalBrain.can_gulp("walker", 1.0, 3, 50, 100), "three meals at most")
	assert_true(not BalbalBrain.can_gulp("walker", 1.0, 0, 100, 100), "no meal wasted at full health")
	assert_true(not BalbalBrain.can_gulp("walker", 1.0, 0, 0, 100), "the dead do not eat")
	for kind in ["balbal", "boss", "boss_kapre", "bakunawa"]:
		assert_true(not BalbalBrain.can_gulp(kind, 1.0, 0, 50, 100), "not " + kind)


func test_a_parol_lights_a_sigbin_only_in_reach_and_working() -> void:
	assert_true(SigbinBrain.lights("parol", 4.0, 5.0, true, {}))
	assert_true(not SigbinBrain.lights("parol", 5.1, 5.0, true, {}))
	assert_true(not SigbinBrain.lights("turret", 1.0, 5.0, true, {}))
	assert_true(not SigbinBrain.lights("parol", 1.0, 5.0, false, {}), "still down its shaft")
	assert_true(not SigbinBrain.lights("parol", 1.0, 5.0, true, {"stun": 1.0}))
	assert_true(not SigbinBrain.lights("parol", 1.0, 5.0, true, {"sleep": 0.5}))
	assert_true(SigbinBrain.revealed(99.0, 99.0, false, 99.0, true))
	assert_true(not SigbinBrain.revealed(99.0, 99.0, false, 99.0))
