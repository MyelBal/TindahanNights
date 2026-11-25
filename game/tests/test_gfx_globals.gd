extends TestCase
## The gfx_level global shader parameter is declared in project.godot and follows set_level (clamped to 0..3).


func test_the_global_is_registered_and_follows_the_level() -> void:
	GfxGlobals.ensure()
	GfxGlobals.ensure()   # twice is fine
	assert_true(ProjectSettings.has_setting("shader_globals/" + GfxGlobals.NAME), "gfx_level declared in project.godot")
	GfxGlobals.set_level(0)
	assert_eq(GfxGlobals.level, 0)
	GfxGlobals.set_level(7)
	assert_eq(GfxGlobals.level, 3, "clamped to Ultra")
	GfxGlobals.set_level(-2)
	assert_eq(GfxGlobals.level, 0, "clamped to Smooth")
	GfxGlobals.set_level(2)
	assert_eq(GfxGlobals.level, 2)
