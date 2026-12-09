class_name ShaderWarmup
extends Node
## Draws one of everything the night is about to show, tiny and right in front of the camera, for two frames,
## so the GPU compiles every pipeline during the build phase instead of as a hitch in the middle of a fight
## (a creature type, a gun's round, a tower or a material drawn for the first time). The items are 1 cm
## big at half a meter: inside the view (so they really are drawn) but invisible to the player. They are
## spread over several frames so the warm-up itself does not stall.

const ZombieScript := preload("res://scripts/zombie.gd")   # no class_name; its STATS keys are the creature roster
const PER_FRAME := 6
const KEEP_FRAMES := 2
const SIZE := 0.01
const DISTANCE := 0.5

var _camera: Node3D
var _materials: Array = []
var _todo: Array = []
var _live: Array = []   # [node, frame it was added]
var _frame := 0
var _total := 0


## Every item to warm: each gun's round (normal and max-level look), each creature type, each tower line
## at levels 1 and 3 (both evolutions), the muzzle flash and hit debris, and the shared materials.
## Pure data, so a test can check it covers everything.
static func plan() -> Array:
	var items: Array = []
	for gun in GunRules.LOOKS:
		items.append({"kind": "bullet", "key": gun, "max": false})
		items.append({"kind": "bullet", "key": gun, "max": true})
	for type in ZombieScript.STATS:
		items.append({"kind": "creature", "key": type})
	for type in TowerRules.ALL:
		items.append({"kind": "tower", "key": type, "level": 1, "branch": "a"})
		items.append({"kind": "tower", "key": type, "level": 3, "branch": "a"})
		items.append({"kind": "tower", "key": type, "level": 3, "branch": "b"})
	items.append({"kind": "flash", "key": "flash"})
	items.append({"kind": "flash", "key": "debris"})
	for sh in FxKit.SHADERS:
		items.append({"kind": "fx", "key": sh})
	items.append({"kind": "material", "key": "voxel"})
	items.append({"kind": "material", "key": "grass"})
	return items


## Custom shaders first used in the middle of play: a night's effects, the lane reveal, the skill icons, the boss
## flight's blur, the finale. Godot compiles a shader the first time a material uses it, 12-20 ms each on a PC
## and several times that on a phone (the first night's effects stalled for 40-80 ms on a fast PC), so
## compile_shaders() does it at startup instead. Listing them here also keeps them loaded, so they stay compiled.
const LATE_SHADERS := [
	preload("res://shaders/lane_rise.gdshader"),
	preload("res://shaders/lane_ghost.gdshader"),
	preload("res://shaders/skill_icon.gdshader"),
	preload("res://shaders/search_beam.gdshader"),
	preload("res://shaders/decay_wave.gdshader"),
	preload("res://shaders/voxel_lite.gdshader"),   # the Smooth level swaps every voxel material to it
	preload("res://shaders/voxel_flash.gdshader"),   # creatures, the couple, houses (VoxelMesher.SHADER_FULL_FLASH)
	preload("res://shaders/voxel_lite_flash.gdshader"),
	preload("res://shaders/mist_bank.gdshader"),
	preload("res://shaders/portal.gdshader"),
]


static func late_shaders() -> Array[Shader]:
	var out: Array[Shader] = []
	for sh in FxKit.SHADERS.values():
		out.append(sh)
	for sh in LATE_SHADERS:
		out.append(sh)
	out.append(BossEntranceCam.blur_shader())
	return out


## Compiles every late shader now (startup, before the first frame). A throwaway material is enough: the
## compiled shader belongs to the shader, not to the material.
static func compile_shaders() -> void:
	var mat := RenderingServer.material_create()
	for sh in late_shaders():
		RenderingServer.material_set_shader(mat, sh.get_rid())
	RenderingServer.free_rid(mat)


## Lines up every product's, creature's and tower form's template for ModelTemplates' background worker, so
## neither the warm-up nor the first spawn, build or upgrade of a session meshes a model on the main thread.
## Products first (the day comes first), then creatures (they spawn in the middle of a fight), then tower forms
## in the order they are reached.
static func prebuild_models() -> void:
	LoadingScene.prebuild()   # first: the loading screen comes right after the title's Play or Continue
	Catalog.prebuild()   # the first day's shelves and trays
	for type in ZombieScript.STATS:
		FolkloreModels.prebuild(type)
	for level in [1, 2]:
		for type in TowerRules.ALL:
			TowerModels.prebuild(type, level)
	for type in TowerRules.ALL:
		TowerModels.prebuild(type, 3, "a")
		TowerModels.prebuild(type, 3, "b")


## Start warming. `camera` is the view the items are placed in front of; `materials` are the live shared
## materials (the voxel one) that cannot be rebuilt from a name.
func start(camera: Node3D, materials: Array) -> void:
	_camera = camera
	_materials = materials
	_todo = plan()
	_total = _todo.size()


func _process(_delta: float) -> void:
	_frame += 1
	for entry in _live.duplicate():
		if _frame - int(entry[1]) >= KEEP_FRAMES:
			if is_instance_valid(entry[0]):
				(entry[0] as Node).queue_free()
			_live.erase(entry)
	if not is_instance_valid(_camera):
		queue_free()
		return
	if ModelTemplates.pending() > 0:
		return   # the models are still being built in the background: copying them then is free
	for i in mini(PER_FRAME, _todo.size()):
		var item: Dictionary = _todo.pop_front()
		var node := _make(item)
		if node:
			_camera.add_child(node)
			node.position = Vector3(0, 0, -DISTANCE)
			node.scale = Vector3.ONE * SIZE
			_live.append([node, _frame])
	if _todo.is_empty() and _live.is_empty():
		if OS.get_cmdline_user_args().has("--warmup-log"):
			print("WARMUP %d items in %d frames" % [_total, _frame])
		queue_free()


func _make(item: Dictionary) -> Node3D:
	var holder := Node3D.new()
	match item.kind:
		"bullet":
			var b := Bullet.create(Vector3.ZERO, Vector3.FORWARD, 0, 1, 0, str(item.key), GunRules.MAX_LEVEL if item.max else 1)
			for c in b.get_children():
				b.remove_child(c)
				holder.add_child(c)
			b.free()
		"creature":
			var r := FolkloreModels.build(str(item.key))
			holder.add_child(r.model)
		"tower":
			var r := TowerModels.build(str(item.key), int(item.level), str(item.branch))
			holder.add_child(r.root)
		"flash":
			var mi := MeshInstance3D.new()
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.emission_enabled = true
			mat.emission = Color("ffb347")
			if item.key == "flash":
				var sm := SphereMesh.new()
				sm.material = mat
				mi.mesh = sm
			else:   # hit debris: little lit cubes
				var bm := BoxMesh.new()
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				bm.material = mat
				mi.mesh = bm
			holder.add_child(mi)
		"fx":
			holder.add_child(FxKit.sample(str(item.key)))
		"material":
			var mat: Material = _materials[0] if item.key == "voxel" and not _materials.is_empty() else (GrassField.shared_material() if item.key == "grass" else null)
			if mat == null:
				holder.free()
				return null
			var mi := MeshInstance3D.new()
			mi.mesh = BoxMesh.new()
			mi.material_override = mat
			holder.add_child(mi)
	return holder
