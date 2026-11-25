extends TestCase


func test_levels_climb_in_cost() -> void:
	assert_eq(GraphicsQuality.NAMES.size(), GraphicsQuality.LEVELS.size())
	assert_eq(GraphicsQuality.HINTS.size(), GraphicsQuality.LEVELS.size())
	for i in range(1, GraphicsQuality.LEVELS.size()):
		var a: Dictionary = GraphicsQuality.LEVELS[i - 1]
		var b: Dictionary = GraphicsQuality.LEVELS[i]
		assert_true(float(b.scale) >= float(a.scale), "render scale never drops going up")
		assert_true(int(b.shadow_size) >= int(a.shadow_size) and float(b.shadow_dist) >= float(a.shadow_dist), "shadows never shrink going up")
		assert_true(float(b.grass) >= float(a.grass) and float(b.grass_radius) >= float(a.grass_radius), "grass never thins going up")
		for k in ["ssao", "ssil", "fog", "glow", "dof", "fxaa"]:
			assert_true(not a[k] or b[k], "%s stays on once a lower level has it" % k)
	var smooth := GraphicsQuality.info(GraphicsQuality.SMOOTH)
	assert_true(float(smooth.scale) < 0.8 and not smooth.ssao and not smooth.ssil and not smooth.fog and int(smooth.omni_atlas) == 0,
		"Smooth drops the costly effects for low-end PCs")
	var ultra := GraphicsQuality.info(GraphicsQuality.ULTRA)
	assert_true(ultra.ssil and ultra.ssao and ultra.fog, "Ultra has everything")


func test_levels_clamp_and_old_settings_map() -> void:
	assert_eq(GraphicsQuality.clamp_level(-3), GraphicsQuality.SMOOTH)
	assert_eq(GraphicsQuality.clamp_level(9), GraphicsQuality.ULTRA)
	assert_eq(GraphicsQuality.from_legacy(true), GraphicsQuality.ULTRA, "the old 'high quality' switch had everything on")
	assert_eq(GraphicsQuality.from_legacy(false), GraphicsQuality.SMOOTH)


func test_env_follows_the_level_and_cinematic_keeps_glow() -> void:
	var env := Environment.new()
	env.glow_enabled = true
	env.ssao_enabled = true
	GraphicsQuality.apply_env(env, GraphicsQuality.SMOOTH)
	assert_true(not env.ssao_enabled and not env.glow_enabled and not env.volumetric_fog_enabled)
	GraphicsQuality.apply_env(env, GraphicsQuality.ULTRA)
	assert_true(env.ssao_enabled and env.ssil_enabled and env.glow_enabled and env.volumetric_fog_enabled)
	var cine := Environment.new()
	cine.glow_enabled = true
	cine.ssao_enabled = true
	GraphicsQuality.apply_env(cine, GraphicsQuality.SMOOTH, true)
	assert_true(cine.glow_enabled and not cine.ssao_enabled, "a cinematic scene keeps its glow, drops SSAO")
	GraphicsQuality.apply_env(cine, GraphicsQuality.ULTRA, true)
	assert_true(not cine.volumetric_fog_enabled, "a cinematic scene never gains effects it didn't ask for")
