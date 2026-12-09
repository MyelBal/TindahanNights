extends TestCase
## voxel.gdshader keeps its Smooth path (gfx_level branch) and still loads as a shader.


func test_the_shader_loads_and_the_body_has_a_smooth_branch() -> void:
	var sh := load("res://shaders/voxel.gdshader") as Shader
	assert_true(sh != null, "voxel shader loads")
	var body := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshaderinc")
	assert_true(body.contains("global uniform int gfx_level"), "declares the gfx_level global")
	assert_true(body.contains("gfx_level == 0"), "has a Smooth branch")
	assert_true(body.contains("pow(COLOR.rgb"), "High and up keep the exact pow")


func test_the_material_factory_makes_a_working_material() -> void:
	var mat := VoxelMesher.material()
	assert_true(mat.shader != null, "material has the voxel shader")


func test_full_and_lite_share_one_body_and_differ_in_render_mode() -> void:
	var full := load("res://shaders/voxel.gdshader") as Shader
	var lite := load("res://shaders/voxel_lite.gdshader") as Shader
	var inc := '#include "res://shaders/voxel_body.gdshaderinc"'
	assert_true(full.code.contains(inc) and lite.code.contains(inc), "both include the same body")
	assert_true(full.code.contains("diffuse_burley") and full.code.contains("specular_schlick_ggx"))
	assert_true(lite.code.contains("diffuse_lambert") and lite.code.contains("specular_disabled"))
	assert_true((load("res://shaders/voxel_body.gdshaderinc") as Resource) != null, "the body file loads")


func test_a_level_change_swaps_existing_voxel_materials() -> void:
	var mat := VoxelMesher.material()
	var full: Shader = mat.shader
	GfxGlobals.set_level(0)
	assert_true(mat.shader != full, "Smooth: lite shader")
	assert_true((mat.shader as Shader).code.contains("diffuse_lambert"))
	assert_true((VoxelMesher.material().shader as Shader).code.contains("diffuse_lambert"), "new materials are lite too")
	GfxGlobals.set_level(2)
	assert_true(mat.shader == full, "High: the full shader back")


## The list never grows beyond twice what is alive (at least 256). Models other tests keep (cached templates)
## keep their materials alive, so the bound is measured against what is alive, after enough freed materials to
## force a prune whatever the threshold is now.
func test_the_material_registry_stays_bounded() -> void:
	for i in VoxelMesher._prune_at + 600:
		VoxelMesher.material()   # nothing keeps it: it is freed at once
	var alive := VoxelMesher._made.filter(func(w: WeakRef) -> bool: return w.get_ref() != null).size()
	assert_true(VoxelMesher._made.size() <= maxi(256, 2 * (alive + 1)), "freed materials are pruned, %d kept, %d alive" % [VoxelMesher._made.size(), alive])


## Only the flash shaders declare the `flash` instance uniform (see VoxelMesher.SHADER_FULL_FLASH); each has the
## render_mode of its plain twin.
func test_only_the_flash_shaders_declare_the_instance_uniform() -> void:
	var body := FileAccess.get_file_as_string("res://shaders/voxel_body.gdshaderinc")
	var at := body.find("instance uniform")
	assert_eq(body.count("instance uniform"), 1, "one instance uniform")
	assert_true(body.find("#ifdef FLASH") >= 0 and body.find("#ifdef FLASH") < at and at < body.find("#endif"), "declared under FLASH only")
	var pairs := [[VoxelMesher.SHADER_FULL, VoxelMesher.SHADER_FULL_FLASH], [VoxelMesher.SHADER_LITE, VoxelMesher.SHADER_LITE_FLASH]]
	for p in pairs:
		var plain := (p[0] as Shader).code
		var lit := (p[1] as Shader).code
		assert_true(not plain.contains("FLASH"), "the plain shader has no flash")
		assert_true(lit.find("#define FLASH") >= 0 and lit.find("#define FLASH") < lit.find("#include"), "FLASH defined before the body")
		var at_mode := plain.find("\nrender_mode ")
		var mode := plain.substr(at_mode, plain.find(";", at_mode) - at_mode)
		assert_true(lit.contains(mode), "same render_mode: " + mode)
	assert_eq(VoxelMesher.material(true).shader, VoxelMesher._shader(VoxelMesher._lite, true), "material(true) is a flash one")
