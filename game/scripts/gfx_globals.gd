class_name GfxGlobals
extends RefCounted
## The graphics level (0 Smooth .. 3 Ultra) as a global shader parameter, `gfx_level`, so shaders can pick a
## cheaper path on low-end PCs (grass drops its wind and bend past 15 m, no backlight or AO tricks). A global
## shader parameter must exist before any shader that declares it compiles: it is declared in project.godot
## ([shader_globals]), and ensure() adds it only where that declaration is missing. The graphics settings call
## set_level().

const NAME := &"gfx_level"
## The level every shader sees until set_level is called (High: the full look).
static var level := 2
static var _ensured := false


## Makes sure the global exists (safe to call any number of times). Never asks the RenderingServer for its
## list of globals: that call is editor-only and stalls the renderer in a game.
static func ensure() -> void:
	if _ensured:
		return
	_ensured = true
	if not ProjectSettings.has_setting("shader_globals/" + NAME):
		RenderingServer.global_shader_parameter_add(NAME, RenderingServer.GLOBAL_VAR_TYPE_INT, level)


## Call with GraphicsQuality level (0..3) whenever the quality changes; shaders switch at once.
static func set_level(l: int) -> void:
	level = clampi(l, 0, 3)
	ensure()
	RenderingServer.global_shader_parameter_set(NAME, level)
	VoxelMesher.set_lite(level == 0)   # the lite voxel shader (no specular, Lambert) on Smooth
