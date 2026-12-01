extends TestCase


func test_plan_covers_every_round_creature_and_tower() -> void:
	var items := ShaderWarmup.plan()
	var seen := {}
	for it in items:
		seen["%s:%s:%s" % [it.kind, it.key, str(it.get("max", it.get("level", "")))]] = true
	for gun in GunRules.LOOKS:
		assert_true(seen.has("bullet:%s:false" % gun) and seen.has("bullet:%s:true" % gun), "round %s, both looks" % gun)
	for type in ShaderWarmup.ZombieScript.STATS:
		assert_true(seen.has("creature:%s:" % type), "creature %s" % type)
	for type in TowerRules.ALL:
		assert_true(seen.has("tower:%s:1" % type) and seen.has("tower:%s:3" % type), "tower %s" % type)
	for sh in FxKit.SHADERS:
		assert_true(seen.has("fx:%s:" % sh), "effect shader " + sh)
	assert_true(seen.has("flash:flash:") and seen.has("flash:debris:"))
	assert_true(seen.has("material:voxel:") and seen.has("material:grass:"))
