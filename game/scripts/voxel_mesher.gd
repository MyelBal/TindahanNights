class_name VoxelMesher
extends RefCounted
## Turns a set of colored voxels into chunked ArrayMeshes:
## only faces next to empty space are emitted, and every vertex gets classic voxel
## ambient occlusion baked into its color (soft dark corners, the "diorama" look).

const AO_CURVE := [1.0, 0.8, 0.64, 0.5]

## For each face: normal, u axis, v axis with u x v = normal.
const FACES := [
	[Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)],
	[Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 1, 0)],
	[Vector3i(0, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 0)],
	[Vector3i(0, -1, 0), Vector3i(1, 0, 0), Vector3i(0, 0, 1)],
	[Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 1, 0)],
	[Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(1, 0, 0)],
]
## Corner signs in clockwise order as seen from outside the face.
const CORNERS := [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(1, -1)]

var _vox := {}
## Set before building: the model's meshes can flash white when hit (creatures, the couple, houses). See
## SHADER_FULL_FLASH for why everything else must not.
var flashes := false


func add(c: Vector3i, color: Color) -> void:
	_vox[c] = color


## The voxels as {Vector3i: Color} (read-only use: e.g. to draw them as instanced cubes instead).
func voxels() -> Dictionary:
	return _vox


func has(c: Vector3i) -> bool:
	return _vox.has(c)


func remove(c: Vector3i) -> void:
	_vox.erase(c)


func count() -> int:
	return _vox.size()


## 0 = open corner, 3 = fully occluded corner.
static func ao_level(side1: bool, side2: bool, corner: bool) -> int:
	if side1 and side2:
		return 3
	return int(side1) + int(side2) + int(corner)


const SHADER_FULL := preload("res://shaders/voxel.gdshader")
const SHADER_LITE := preload("res://shaders/voxel_lite.gdshader")
## The same two with the `flash` instance uniform. Every mesh drawn with a shader that has an instance uniform
## takes 16 slots of one buffer, and OpenGL (old laptops, phones without Vulkan) holds 4096: 256 such meshes in
## all, while the town alone is over 1300. Past that, effects stop animating and hits stop flashing, with an
## error per mesh. So only models that flash use these.
const SHADER_FULL_FLASH := preload("res://shaders/voxel_flash.gdshader")
const SHADER_LITE_FLASH := preload("res://shaders/voxel_lite_flash.gdshader")
## True on the Smooth graphics level: voxel materials use the lite shader (Lambert, no specular).
static var _lite := false
## Every material made by material(), weakly, so a level change swaps their shader in place without walking the scene.
static var _made: Array[WeakRef] = []
## material() drops the freed entries from _made once it holds this many; then it waits for twice the live count
## (at least 256) so the cleanup is amortized and the list never grows beyond twice what is alive.
static var _prune_at := 256
## ModelTemplates builds models on a worker thread while the main thread may build others (or change the level):
## _lite and _made are only read or changed under this lock.
static var _lock := Mutex.new()


## Shared world material: vertex colors + see-through hole around players (see voxel.gdshader). Each call makes a
## new material (they hold different parameters); it is remembered so set_lite can swap its shader later.
## `with_flash`: the flash shaders (see SHADER_FULL_FLASH).
static func material(with_flash := false) -> ShaderMaterial:
	GfxGlobals.ensure()   # voxel.gdshader reads the gfx_level global
	var mat := ShaderMaterial.new()
	_lock.lock()
	mat.shader = _shader(_lite, with_flash)
	_made.append(weakref(mat))
	if _made.size() >= _prune_at:
		_drop_freed()
		_prune_at = maxi(256, _made.size() * 2)
	_lock.unlock()
	return mat


## Smooth graphics: every voxel material (already made and future) uses the lite shader; false puts the full one back.
## Parameters (the see-through targets, flash) stay, because both shaders share one body; a flash material stays flash.
static func set_lite(lite: bool) -> void:
	_lock.lock()
	_lite = lite
	_drop_freed()
	for w in _made:
		var mat := w.get_ref() as ShaderMaterial
		mat.shader = _shader(lite, mat.shader == SHADER_FULL_FLASH or mat.shader == SHADER_LITE_FLASH)
	_lock.unlock()


static func _shader(lite: bool, with_flash: bool) -> Shader:
	if with_flash:
		return SHADER_LITE_FLASH if lite else SHADER_FULL_FLASH
	return SHADER_LITE if lite else SHADER_FULL


## Forgets the materials that have been freed (their WeakRef no longer points at anything).
static func _drop_freed() -> void:
	_made = _made.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)


## One ArrayMesh per (x, z) chunk of `chunk` voxels so off-screen chunks are culled. A chunk of ONE_MESH or more
## means "one mesh for the whole model".
const ONE_MESH := 1024


func build_chunks(voxel_size: float, chunk := 32) -> Array[ArrayMesh]:
	var buckets := {}
	var one := chunk >= ONE_MESH
	for c: Vector3i in _vox:
		# Models centred on their origin have voxels at -1 and 0: floor() put them in four quadrant buckets, so
		# every creature, tower and pet part was four meshes (a creature 26 draw calls; 200 of them lagged).
		var key := Vector2i.ZERO if one else Vector2i(floori(float(c.x) / chunk), floori(float(c.z) / chunk))
		if not buckets.has(key):
			buckets[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
		_emit_voxel(c, voxel_size, buckets[key])
	var out: Array[ArrayMesh] = []
	var mat := material(flashes)
	for key in buckets:
		var b: Dictionary = buckets[key]
		if b.v.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		arrays[Mesh.ARRAY_INDEX] = b.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, mat)
		out.append(m)
	return out


## The whole model as one mesh (an empty one when there are no voxels).
func build_mesh(voxel_size: float) -> ArrayMesh:
	var chunks := build_chunks(voxel_size, ONE_MESH)
	return chunks[0] if not chunks.is_empty() else ArrayMesh.new()


func _emit_voxel(c: Vector3i, s: float, b: Dictionary) -> void:
	var color: Color = _vox[c]
	var center := (Vector3(c) + Vector3(0.5, 0.5, 0.5)) * s
	for f in FACES:
		var n: Vector3i = f[0]
		if _vox.has(c + n):
			continue
		var u: Vector3i = f[1]
		var v: Vector3i = f[2]
		var front := c + n
		var base: int = b.v.size()
		var bright := [0.0, 0.0, 0.0, 0.0]
		for k in 4:
			var sg: Vector2i = CORNERS[k]
			var su := u * sg.x
			var sv := v * sg.y
			var lvl := ao_level(_vox.has(front + su), _vox.has(front + sv), _vox.has(front + su + sv))
			bright[k] = AO_CURVE[lvl]
			b.v.append(center + (Vector3(n) + Vector3(su) + Vector3(sv)) * (s * 0.5))
			b.n.append(Vector3(n))
			b.c.append(Color(color.r * bright[k], color.g * bright[k], color.b * bright[k]))
		# Split the quad along the brighter diagonal so AO gradients do not crease.
		if bright[0] + bright[2] >= bright[1] + bright[3]:
			b.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
		else:
			b.i.append_array([base + 1, base + 2, base + 3, base + 1, base + 3, base])
