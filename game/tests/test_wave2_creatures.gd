extends TestCase
## Wave 2 creatures (Batibat, Bal-bal): complete in every table, when they come, their rules.

const WaveDirector := preload("res://scripts/wave_director.gd")
const NEW := ["batibat"]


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
