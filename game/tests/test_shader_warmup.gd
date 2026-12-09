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


## A shader first used in the middle of play is compiled then: a stall. Every shader file is compiled at startup,
## by the town's own build (voxel, grass, water) or by ShaderWarmup.compile_shaders().
func test_every_shader_is_compiled_at_startup() -> void:
	var by_town := ["voxel.gdshader", "grass.gdshader", "water.gdshader"]
	var late := {}
	for sh in ShaderWarmup.late_shaders():
		late[sh.resource_path.get_file()] = true
	var files := 0
	for f in DirAccess.get_files_at("res://shaders"):
		if f.ends_with(".gdshader"):
			files += 1
			assert_true(late.has(f) or f in by_town, f + " is compiled at startup")
	assert_true(files >= 10, "the shader folder was read")
