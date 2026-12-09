extends LiveCase
## Only models that flash when hit carry the voxel shader with the `flash` instance uniform. On OpenGL (old
## laptops, phones without Vulkan) every mesh drawn with an instance uniform takes 16 of 4096 slots: 256 such
## meshes in all, and the town alone is over 1300 meshes. Past that, effects stop animating and hits stop
## flashing. (Live: creatures, the couple and the town need the autoloads.)


static func _flashes(mi: MeshInstance3D) -> bool:
	var mat := mi.material_override if mi.material_override else (mi.mesh.surface_get_material(0) if mi.mesh else null)
	var sh: Shader = (mat as ShaderMaterial).shader if mat is ShaderMaterial else null
	return sh == VoxelMesher.SHADER_FULL_FLASH or sh == VoxelMesher.SHADER_LITE_FLASH


static func _meshes(n: Node) -> Array[Node]:
	return n.find_children("*", "MeshInstance3D", true, false)


func test_creatures_and_the_couple_flash_and_customers_do_not() -> void:
	var walker := FolkloreModels.build("walker")
	assert_true((walker.meshes as Array).size() > 3, "a creature has parts")
	for mi in walker.meshes:
		assert_true(_flashes(mi), "creature part flashes")
	var him := CharacterBuilder.build("him")
	assert_true(_meshes(him).size() >= 6, "him has parts")
	for mi in _meshes(him):
		assert_true(_flashes(mi), "his part flashes")
	var suki := CharacterBuilder.build_look(CharacterBuilder.random_look(7))
	for mi in _meshes(suki):
		assert_true(not _flashes(mi), "a customer's part does not")
	for n in [walker.model, him, suki]:
		(n as Node).free()


## A level change swaps each material's shader for its own kind: flash stays flash, plain stays plain.
func test_a_level_change_keeps_flash_materials_flash() -> void:
	var plain := VoxelMesher.material()
	var lit := VoxelMesher.material(true)
	GfxGlobals.set_level(0)
	assert_eq(plain.shader, VoxelMesher.SHADER_LITE, "Smooth: plain lite")
	assert_eq(lit.shader, VoxelMesher.SHADER_LITE_FLASH, "Smooth: flash lite")
	GfxGlobals.set_level(2)
	assert_eq(plain.shader, VoxelMesher.SHADER_FULL, "High: plain full")
	assert_eq(lit.shader, VoxelMesher.SHADER_FULL_FLASH, "High: flash full")


func test_the_town_flashes_only_its_houses_and_the_player() -> void:
	await open_world(false)
	var houses := world.find_children("House_*", "Node3D", true, false)
	assert_true(houses.size() > 3, "the town has houses")
	for h in houses:
		for mi in _meshes(h):
			assert_true(_flashes(mi), "a house chunk flashes (HouseHurt)")
	var chunks := world.find_children("TownChunk_*", "MeshInstance3D", true, false)
	assert_true(chunks.size() > 10, "the town has chunks")
	for mi in chunks:
		assert_true(not _flashes(mi), "a town chunk does not")
	var me := world.find_children("*", "CharacterBody3D", true, false).filter(func(p: Node) -> bool: return p.get("_model") != null)
	assert_true(me.size() > 0, "the player stands in the world")
	for mi in _meshes(me[0]._model):
		assert_true(_flashes(mi), "a part of the player (and the gun) flashes")
	var flash := 0
	var all := _meshes(world)
	for mi in all:
		if _flashes(mi):
			flash += 1
	print("  flash meshes %d of %d" % [flash, all.size()])
	assert_true(flash < 128, "half of OpenGL's 256 at most by day, the rest for effects and creatures: %d" % flash)
	await close_world()
