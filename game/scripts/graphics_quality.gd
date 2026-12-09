class_name GraphicsQuality
extends RefCounted
## Four graphics levels so the game runs on low-end PCs too. Smooth keeps 60 fps on integrated graphics:
## a lower render scale (FSR upscaled back to the window), no screen-space effects, short cheap shadows
## and lighter grass. Medium adds glow, edge smoothing and longer shadows. High adds soft contact shadows
## (SSAO), the warm haze (volumetric fog), lamp shadows and depth of field. Ultra adds bounce light (SSIL),
## four shadow splits and the longest shadow reach. The level lives in Game.quality (settings.cfg) and
## every 3D scene applies it: GraphicsQuality.apply_env / apply_viewport / apply_sun.

enum { SMOOTH, MEDIUM, HIGH, ULTRA }
const NAMES := ["Smooth", "Medium", "High", "Ultra"]
const HINTS := ["For older or low-end PCs: steady frame rate first", "Balanced: glow and smooth edges",
	"Soft shadows, warm haze, lamp shadows", "Everything on: bounce light and long shadows"]

## Per level: render scale (FSR upscales below 1.0), FXAA, SSAO, SSIL, volumetric fog, glow, depth of
## field, sun shadow atlas size, how far sun shadows reach, shadow splits, lamp (omni/spot) shadow atlas
## (0 = no lamp shadows), soft shadow filter quality, grass density share, streaming radius and fade
## distance, how far the outskirts are drawn (0 = all), mesh LOD threshold (pixels; higher = simpler sooner).
const LEVELS := [
	{"scale": 0.67, "fxaa": false, "ssao": false, "ssil": false, "fog": false, "glow": false, "dof": false,
		"shadow_size": 1024, "shadow_dist": 28.0, "splits": 1, "omni_atlas": 0, "soft": 0,
		"grass": 0.45, "grass_radius": 26.0, "grass_fade": 32.0, "far": 60.0, "lod": 4.0},
	{"scale": 0.85, "fxaa": true, "ssao": false, "ssil": false, "fog": false, "glow": true, "dof": false,
		"shadow_size": 2048, "shadow_dist": 45.0, "splits": 2, "omni_atlas": 0, "soft": 1,
		"grass": 0.7, "grass_radius": 36.0, "grass_fade": 50.0, "far": 80.0, "lod": 2.0},
	{"scale": 1.0, "fxaa": true, "ssao": true, "ssil": false, "fog": true, "glow": true, "dof": true,
		"shadow_size": 4096, "shadow_dist": 60.0, "splits": 2, "omni_atlas": 2048, "soft": 2,
		"grass": 1.0, "grass_radius": 46.0, "grass_fade": 70.0, "far": 0.0, "lod": 1.0},
	{"scale": 1.0, "fxaa": true, "ssao": true, "ssil": true, "fog": true, "glow": true, "dof": true,
		"shadow_size": 4096, "shadow_dist": 80.0, "splits": 4, "omni_atlas": 4096, "soft": 3,
		"grass": 1.0, "grass_radius": 46.0, "grass_fade": 70.0, "far": 0.0, "lod": 1.0},
]


## A PC's frame cap: the screen's refresh rate, or an even share of it near 60 on a fast screen (a 144 Hz laptop
## draws 72, not 144: half the heat, and every frame still lands on a refresh). 60 when the rate is unknown.
static func pc_fps(refresh: float) -> int:
	if refresh < 30.0:
		return 60
	return roundi(refresh / float(maxi(1, floori(refresh / 60.0))))


## A preview's own view (a 3D panel, the claw machine) asks for MSAA: none on a phone, where an MSAA sub-view
## came out as garbage on the Sungkit Machine (user 2026-12-09) and the phone's main view has none either.
static func preview_msaa(want: Viewport.MSAA) -> Viewport.MSAA:
	return Viewport.MSAA_DISABLED if OS.has_feature("mobile") else want


static func clamp_level(level: int) -> int:
	return clampi(level, SMOOTH, ULTRA)


static func info(level: int) -> Dictionary:
	return LEVELS[clamp_level(level)]


## The current level (Game.quality), or High when the Game autoload is not there (tests, tools).
static func current() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var game := tree.root.get_node_or_null("Game") if tree else null
	return clamp_level(int(game.quality)) if game else HIGH


## First run: pick a level from the graphics card. Integrated or software GPUs start on Smooth, others
## on High (Ultra is opt-in: SSIL is the costliest effect).
static func default_level() -> int:
	var kind := RenderingServer.get_video_adapter_type()
	if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or kind == RenderingDevice.DEVICE_TYPE_CPU:
		return SMOOTH
	if kind == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
		return HIGH
	return MEDIUM


## Settings saved before the four levels had one switch: on meant everything (now Ultra), off was the
## old low mode (now Smooth).
static func from_legacy(high_quality: bool) -> int:
	return ULTRA if high_quality else SMOOTH


## Screen-space effects, haze and glow on a scene's Environment. A `cinematic` scene (title, memories,
## capsule: no gameplay, glow is half its look) keeps its glow at every level; only the costly effects
## (SSAO, SSIL, volumetric fog) follow the level there.
static func apply_env(env: Environment, level: int, cinematic := false) -> void:
	if env == null:
		return
	var q := info(level)
	env.ssao_enabled = q.ssao and env.ssao_enabled if cinematic else q.ssao
	env.ssil_enabled = q.ssil and env.ssil_enabled if cinematic else q.ssil
	env.volumetric_fog_enabled = q.fog and env.volumetric_fog_enabled if cinematic else q.fog
	if not cinematic:
		env.glow_enabled = q.glow
	env.sdfgi_enabled = false


## Render scale (FSR below 1.0), edge smoothing, lamp shadows and mesh detail for one viewport (the
## window's, or a SubViewport that renders its own world).
static func apply_viewport(vp: Viewport, level: int) -> void:
	if vp == null:
		return
	var q := info(level)
	vp.msaa_3d = Viewport.MSAA_DISABLED   # MSAA with SSAO/SSIL streaks silhouettes; FXAA instead
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q.fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(q.scale) < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = float(q.scale)
	vp.fsr_sharpness = 0.4
	vp.positional_shadow_atlas_size = int(q.omni_atlas)
	vp.mesh_lod_threshold = float(q.lod)


## The sun: how far its shadows reach, in how many splits, how soft.
static func apply_sun(sun: DirectionalLight3D, level: int) -> void:
	if sun == null:
		return
	var q := info(level)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = float(q.shadow_dist)
	match int(q.splits):
		1:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		4:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		_:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.4 if int(q.soft) >= 2 else 0.6


## Engine-wide: the sun shadow atlas and the soft shadow filters (shared by every scene).
static func apply_global(level: int) -> void:
	var q := info(level)
	RenderingServer.directional_shadow_atlas_set_size(int(q.shadow_size), true)
	var soft: int = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][int(q.soft)]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)


## Everything for the window's own scene in one call.
static func apply_all(env: Environment, vp: Viewport, sun: DirectionalLight3D, level: int) -> void:
	apply_global(level)
	apply_env(env, level)
	apply_viewport(vp, level)
	apply_sun(sun, level)
