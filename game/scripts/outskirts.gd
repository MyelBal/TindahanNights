class_name Outskirts
extends Node3D
## The mainland around the town (TerrainRules): hills, lake, river, rice paddies, bamboo and palms.
## Built progressively, a few 16 m chunks per frame, so loading stays smooth. Each chunk is one voxel mesh
## with its own collision, a water mesh (river and paddies) and a visibility range (only nearby terrain is
## drawn). A wide flat meadow beyond the ring and the evening haze hide the edge.

const V := 0.5
const CHUNK := 16.0
const PER_FRAME := 3
const DRAW_DIST := 70.0

## Graphics level: how far (m) the terrain is drawn, 0 = the full design range (DRAW_DIST). Set with set_view.
static var far_m := 0.0
## Off on phones (set before this is built): the hills' grass tufts are 143 MB of meshes, most of the mainland's
## memory, seen only from the town's edge. The grass blades (GrassStreamer) stay.
static var tufts := true
## With a view limit on, terrain and bushes farther than this from the town center cast no sun shadow: the sun's
## shadows only reach 28 to 80 m, so shadow passes over far hills are wasted work.
const SHADOW_CUT := 40.0
static var _live: Array[Outskirts] = []

var material: Material
const WATER_SHADER := preload("res://shaders/water.gdshader")
var _water_mat: ShaderMaterial
var _paddy_mat: ShaderMaterial
var _todo: Array[Vector2i] = []
var done := false


## Trim the cost of the outskirts for a graphics level: terrain, bushes, tufts, rice and water are hidden past
## `far` meters (with a soft fade; never farther than their own design range) and, while a limit is on, far
## chunks stop casting shadows. 0 = no limit. Also applies to chunks already built.
static func set_view(far: float) -> void:
	far_m = maxf(far, 0.0)
	for o in _live:
		o._restyle()


func _restyle() -> void:
	for h in get_children():
		if h is Node3D and str(h.name).begins_with("Chunk_"):
			_apply_view(h)


## Visibility range, fade and shadow of one chunk's meshes, by node name (the cache keeps names, not settings):
## G ground (and its trees, palms, bamboo), S bushes, T tufts, R rice, W river water, P paddy water.
func _apply_view(holder: Node3D) -> void:
	var parts := str(holder.name).split("_")
	var center := Vector2((parts[1].to_int() + 0.5) * CHUNK, (parts[2].to_int() + 0.5) * CHUNK)
	var near := far_m <= 0.0 or center.length() < SHADOW_CUT
	for n in holder.get_children():
		if not n is MeshInstance3D:
			continue
		var mi := n as MeshInstance3D
		var tag := str(mi.name).left(1)
		var base_end := DRAW_DIST
		var margin := 12.0
		match tag:
			"S":
				base_end = DRAW_DIST * 0.8
				margin = 10.0
			"T":
				base_end = DRAW_DIST * 0.55
				margin = 8.0
			"R":
				base_end = DRAW_DIST * 0.6
				margin = 8.0
			"W", "P":
				margin = 8.0
		mi.visibility_range_end = base_end if far_m <= 0.0 else minf(base_end, far_m)
		mi.visibility_range_end_margin = margin
		var fade := tag in ["G", "S", "T", "R"] or far_m > 0.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if fade else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if tag == "G" or tag == "S":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _exit_tree() -> void:
	_live.erase(self)


func _ready() -> void:
	name = "Outskirts"
	_live.append(self)
	var n := int(ceil(TerrainRules.OUTER / CHUNK))
	for cx in range(-n, n):
		for cz in range(-n, n):
			var r := Rect2(cx * CHUNK, cz * CHUNK, CHUNK, CHUNK)
			var fully_inside := r.position.x >= -TerrainRules.TOWN_HALF and r.end.x <= TerrainRules.TOWN_HALF \
				and r.position.y >= -TerrainRules.TOWN_HALF and r.end.y <= TerrainRules.TOWN_HALF
			if not fully_inside:
				_todo.append(Vector2i(cx, cz))
	_total = _todo.size()
	_todo.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	_water_mat = water_material(Color(0.25, 0.55, 0.72, 0.7), Color("1c4c6b"), 1.0)
	_paddy_mat = water_material(Color(0.42, 0.58, 0.5, 0.62), Color("2a4a3a"), 0.35)  # shallow, muddy, nearly still
	_build_meadow()
	_build_lake()


var _total := 1


## Share of the terrain chunks built so far (0..1).
func progress() -> float:
	return 1.0 - float(_todo.size() + _pending.size()) / float(maxi(1, _total))


## Cached chunks load on background threads (decompressing them took ~55 ms a frame on the main thread,
## a stutter at startup); the main thread only places the finished ones, within a small time budget.
const IN_FLIGHT := 8
const PLACE_BUDGET_USEC := 5000
## Headless runs load on the main thread: the dummy renderer's mesh list is not thread-safe, and a chunk loading
## while the game built its own meshes corrupted the heap (a two-player test crashed five minutes later). The
## real renderer's list is thread-safe.
var _threads := DisplayServer.get_name() != "headless"
var _pending := {}   # chunk -> resource path being loaded in the background


func _process(_d: float) -> void:
	if _todo.is_empty() and _pending.is_empty():
		if not done:
			done = true
			set_process(false)
		return
	while _pending.size() < IN_FLIGHT and not _todo.is_empty():
		var c: Vector2i = _todo.pop_front()
		var src := _source(c)
		if src == "":   # not cached yet: build it here (one per frame, then saved for next time)
			_build_chunk(c)
			break
		if not _threads:
			var ready := ResourceLoader.load(src) as PackedScene
			if ready == null:
				_build_chunk(c)
			else:
				_place(ready.instantiate() as Node3D)
			break
		if ResourceLoader.load_threaded_request(src) != OK:
			_build_chunk(c)
			break
		_pending[c] = src
	var t0 := Time.get_ticks_usec()
	for c in _pending.keys():
		var src: String = _pending[c]
		var st := ResourceLoader.load_threaded_get_status(src)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.erase(c)
		var ps := ResourceLoader.load_threaded_get(src) as PackedScene if st == ResourceLoader.THREAD_LOAD_LOADED else null
		if ps == null:
			_build_chunk(c)
		else:
			_place(ps.instantiate() as Node3D)
		if Time.get_ticks_usec() - t0 > PLACE_BUDGET_USEC:
			break


## Where a chunk's ready-made scene is: the copy baked into the export, else this machine's cache, else "".
func _source(c: Vector2i) -> String:
	var path := _cache_path(c)
	var baked := "res://terrain_bake/%s/%d_%d.scn" % [_cache_dir.get_file(), c.x, c.y]
	if ResourceLoader.exists(baked):
		if not _said_baked:
			_said_baked = true
			print("BOOT terrain from the baked copy in the export")
		return baked
	return path if FileAccess.file_exists(path) else ""


func _place(holder: Node3D) -> void:
	_dress(holder)
	add_child(holder)


## Top color of the ground for a biome.
static func ground_color(b: String, vx: int, vz: int, x: float, z: float) -> Color:
	var pick := absi(hash(Vector2i(vx / 3, vz / 3)))
	match b:
		"river":
			return Color("6b7a62") if pick % 3 else Color("8a8f86")   # mud and pebbles
		"bank":
			return Color("d8c38f") if pick % 4 else Color("c9b27c")
		"rice":
			return Color("6f8f3a") if TerrainRules.is_dike(x, z) else Color("5d4a35")
		"palms":
			if pick % 7 == 0:
				return Color("d9c79a")   # sandy specks
	return TerrainRules.grass_color(x, z)   # hills, bamboo, palms: the town's grass, tinted by biome


## Terrain chunks are cached on disk (user://terrain_cache/<key>/x_z.scn): built once, loaded on every
## later launch, so startup no longer spends seconds of CPU rebuilding the same hills. The key changes
## whenever the terrain rules change, so an old cache is never used by mistake.
const CACHE_VERSION := 6  # 2: compressed files; 3: grass tufts and bushes on the hills; 4: one grass palette, fades; 5: no dirt on trails; 6: ragged rice field edge
var _cache_dir := ""
var _said_baked := false


func _cache_path(c: Vector2i) -> String:
	if _cache_dir == "":
		var key := hash([CACHE_VERSION, TerrainRules.OUTER, TerrainRules.TOWN_HALF, TerrainRules.RIVER_X,
			TerrainRules.RIVER_HALF, TerrainRules.RICE, TerrainRules.BAMBOO, TerrainRules.PALMS, TerrainRules.MAX_HILL,
			LaneMap.LANES, V, CHUNK])
		_cache_dir = "user://terrain_cache/%x" % key
		DirAccess.make_dir_recursive_absolute(_cache_dir)
		_prune_old_caches(_cache_dir.get_file())
	return "%s/%d_%d.scn" % [_cache_dir, c.x, c.y]


## Old cache folders (terrain or format changed) are deleted so they never pile up on disk.
static func _prune_old_caches(keep: String) -> void:
	var root := DirAccess.open("user://terrain_cache")
	if root == null:
		return
	for sub in root.get_directories():
		if sub == keep:
			continue
		var d := DirAccess.open("user://terrain_cache/" + sub)
		if d:
			for f in d.get_files():
				d.remove(f)
		root.remove(sub)


## Load a cached chunk if there is one; otherwise build it, save it, and use it.
func _build_chunk(c: Vector2i) -> void:
	var path := _cache_path(c)
	var holder: Node3D
	# A copy baked into the export (tools/export_windows.ps1) makes even the very first launch fast.
	var baked := "res://terrain_bake/%s/%d_%d.scn" % [_cache_dir.get_file(), c.x, c.y]
	if ResourceLoader.exists(baked):
		var pb := load(baked) as PackedScene
		if pb:
			holder = pb.instantiate() as Node3D
			if not _said_baked:
				_said_baked = true
				print("BOOT terrain from the baked copy in the export")
	if holder == null and FileAccess.file_exists(path):
		var ps := load(path) as PackedScene
		if ps:
			holder = ps.instantiate() as Node3D
	if holder == null:
		holder = _make_chunk(c)
		_own(holder, holder)
		var ps2 := PackedScene.new()
		if ps2.pack(holder) == OK:
			ResourceSaver.save(ps2, path, ResourceSaver.FLAG_COMPRESS)
	_dress(holder)
	add_child(holder)


## Materials are shared and not saved with the cache; put them on by node name after loading.
func _dress(holder: Node3D) -> void:
	if not tufts:
		for n in holder.get_children():
			if str(n.name).begins_with("T"):
				n.free()
	_apply_view(holder)
	for n in holder.get_children():
		if n is MeshInstance3D:
			match str(n.name).left(1):
				"W": n.material_override = _water_mat
				"P": n.material_override = _paddy_mat
				_:
					if material:
						n.material_override = material


func _own(node: Node, owner_node: Node) -> void:
	for ch in node.get_children():
		ch.owner = owner_node
		_own(ch, owner_node)


func _make_chunk(c: Vector2i) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Chunk_%d_%d" % [c.x, c.y]
	var m := VoxelMesher.new()
	var river := VoxelMesher.new()
	var paddy := VoxelMesher.new()
	var rice := VoxelMesher.new()  # thin rice stalks on a 0.125 m grid, no collision
	var tufts := VoxelMesher.new()  # grass tufts and flowers on the hills (0.125 m grid, no collision)
	var bushes := VoxelMesher.new()  # leafy bushes on the hills and slopes (0.25 m grid, no collision)
	var n := int(CHUNK / V)
	var any := false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(c)
	for ix in n:
		for iz in n:
			var x := c.x * CHUNK + (ix + 0.5) * V
			var z := c.y * CHUNK + (iz + 0.5) * V
			if not TerrainRules.in_ring(x, z):
				continue
			any = true
			var h := TerrainRules.height(x, z)
			var lo := h
			for d in [Vector2(V, 0), Vector2(-V, 0), Vector2(0, V), Vector2(0, -V)]:
				lo = minf(lo, TerrainRules.height(x + d.x, z + d.y))
			var top := int(round(h / V))
			var bottom := mini(int(round(lo / V)), top) - 1
			var vx := int(floor(x / V))
			var vz := int(floor(z / V))
			var lake := TerrainRules.in_lake(x, z)
			var b := TerrainRules.biome(x, z)
			for y in range(bottom, top):
				var col: Color
				if y == top - 1:
					# A trail's dirt is LanePaths': it rises the night its lane opens (the ground under it is the hill's).
					col = Color("cdbb8c") if lake else ground_color(b, vx, vz, x, z)
				else:
					col = Color("7a5a3e").darkened(0.06 * ((y + vx) % 2))
				m.add(Vector3i(vx, y, vz), col)
			match b:
				"river":
					river.add(Vector3i(vx, -1, vz), Color.WHITE)
				"rice":
					if not TerrainRules.is_dike(x, z):
						paddy.add(Vector3i(vx, -1, vz), Color.WHITE)
						# One stalk per 0.5 m cell, rows offset; each paddy is young, green or ripe (golden).
						var stage := absi(hash(Vector2i(floori(x / TerrainRules.PADDY), floori(z / TerrainRules.PADDY)))) % 3
						var rx := vx * 4 + 1 + 2 * (vz % 2)
						var rz := vz * 4 + 1
						for y in range(-4, 0 if stage == 0 else 1):
							rice.add(Vector3i(rx, y, rz), Color("6fae3a") if y < -2 else Color("8cc44a"))
						if stage == 2:  # ripe: a golden head nodding to one side
							rice.add(Vector3i(rx, 1, rz), Color("e0c75a"))
							rice.add(Vector3i(rx + 1, 1, rz), Color("d4b84e"))
				"bamboo":
					if h >= 0.0 and rng.randf() < 0.022 and TerrainRules.outside(x, z) > 6.0:
						_bamboo(m, Vector3i(vx, top, vz), rng)
				"palms":
					if h >= 0.0 and rng.randf() < 0.005 and TerrainRules.outside(x, z) > 6.0:
						_palm(m, Vector3i(vx, top, vz), rng)
				"hills":
					# Trees on dry high ground, spaced out.
					if not lake and h >= 0.5 and rng.randf() < 0.004 and TerrainRules.outside(x, z) > 4.0:
						_tree(m, Vector3i(vx, top, vz), rng)
			# Grass tufts and bushes everywhere green, on flat ground and slopes alike (not on trails or water).
			if (b == "hills" or b == "bamboo" or b == "palms") and not lake and not TerrainRules.on_trail(x, z):
				var ty := top * 4   # in 0.125 m voxels
				var gc := TerrainRules.grass_color(x, z)
				if rng.randf() < 0.3:
					_tuft(tufts, Vector3i(vx * 4 + rng.randi_range(0, 3), ty, vz * 4 + rng.randi_range(0, 3)), rng, gc)
				if rng.randf() < 0.3:
					_tuft(tufts, Vector3i(vx * 4 + rng.randi_range(0, 3), ty, vz * 4 + rng.randi_range(0, 3)), rng, gc)
				if rng.randf() < 0.012 and TerrainRules.outside(x, z) > 1.5:
					_bush(bushes, Vector3i(vx * 2, top * 2, vz * 2), rng)
	if not any:
		return holder
	# Water surfaces: the river sits 0.3 m under its banks, paddies hold a thin layer over the mud.
	for pair in [[river, -0.3, "W"], [paddy, -0.15, "P"]]:
		for mesh in pair[0].build_chunks(V, 64):
			var wi := MeshInstance3D.new()
			wi.name = "%s%d" % [pair[2], holder.get_child_count()]
			wi.mesh = mesh
			wi.position.y = pair[1]
			wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wi.visibility_range_end = DRAW_DIST
			holder.add_child(wi)
	for mesh in tufts.build_chunks(V * 0.25, 256):
		var ti := MeshInstance3D.new()
		ti.name = "T%d" % holder.get_child_count()
		ti.mesh = mesh
		ti.visibility_range_end = DRAW_DIST * 0.55
		ti.visibility_range_end_margin = 8.0
		ti.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		ti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ti)
	for mesh in bushes.build_chunks(V * 0.5, 128):
		var bi := MeshInstance3D.new()
		bi.name = "S%d" % holder.get_child_count()
		bi.mesh = mesh
		bi.visibility_range_end = DRAW_DIST * 0.8
		bi.visibility_range_end_margin = 10.0
		bi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(bi)
	for mesh in rice.build_chunks(V * 0.25, 256):
		var ri := MeshInstance3D.new()
		ri.name = "R%d" % holder.get_child_count()
		ri.mesh = mesh
		ri.visibility_range_end = DRAW_DIST * 0.6
		ri.visibility_range_end_margin = 8.0
		ri.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(ri)
	for mesh in m.build_chunks(V, 64):
		var mi := MeshInstance3D.new()
		mi.name = "G%d" % holder.get_child_count()
		mi.mesh = mesh
		mi.visibility_range_end = DRAW_DIST
		mi.visibility_range_end_margin = 12.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		holder.add_child(mi)
		var body := StaticBody3D.new()
		body.name = "B%d" % holder.get_child_count()
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		holder.add_child(body)
	return holder


## A clump of bamboo: 3-5 tall green stalks with darker nodes and a few leaf tufts.
static func _bamboo(m: VoxelMesher, base: Vector3i, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(3, 5):
		var off := Vector3i(rng.randi_range(-1, 1), 0, rng.randi_range(-1, 1))
		var h := rng.randi_range(9, 15)
		for y in h:
			m.add(base + off + Vector3i(0, y, 0), Color("5f7f2a") if y % 4 == 3 else Color("8dbb45"))
		for t in 2:
			var dir := Vector3i([-1, 1][rng.randi() % 2], 0, [-1, 1][rng.randi() % 2])
			m.add(base + off + Vector3i(0, h - 1 - t * 3, 0) + dir, Color("6fae3a"))
			m.add(base + off + Vector3i(0, h - t * 3, 0) + dir * 2, Color("7cbc42"))


## A coconut palm: a leaning ringed trunk, a crown of drooping fronds and a few coconuts.
static func _palm(m: VoxelMesher, base: Vector3i, rng: RandomNumberGenerator) -> void:
	var h := rng.randi_range(9, 13)
	var lean := Vector3i([-1, 1][rng.randi() % 2], 0, 0)
	var top := base
	for y in h:
		top = base + Vector3i(0, y, 0) + lean * (y * y / 40)
		m.add(top, Color("8a6a45") if y % 2 else Color("7a5c3a"))
	for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1),
			Vector3i(1, 0, 1), Vector3i(-1, 0, -1), Vector3i(1, 0, -1), Vector3i(-1, 0, 1)]:
		for k in range(1, 5):
			var droop := 0 if k < 2 else -(k - 1)
			m.add(top + d * k + Vector3i(0, 1 + droop, 0), Color("3f8a2c") if k % 2 else Color("4f9a34"))
	for d in [Vector3i(1, -1, 0), Vector3i(-1, -1, 0), Vector3i(0, -1, 1)]:
		m.add(top + d, Color("5a3d22"))


## A grass tuft: two or three short blades in greens, now and then a little flower on top (0.125 m voxels).
static func _tuft(t: VoxelMesher, base: Vector3i, rng: RandomNumberGenerator, ground := Color("5f9a3e")) -> void:
	# Shades of the ground's own green (the same palette as the blades), a little lighter at the tips.
	var greens := [ground.lightened(0.08), ground, ground.lightened(0.16), ground.darkened(0.1)]
	for k in rng.randi_range(2, 3):
		var off := Vector3i(rng.randi_range(-1, 1), 0, rng.randi_range(-1, 1))
		var tall := rng.randi_range(1, 3)
		for y in tall:
			t.add(base + off + Vector3i(0, y, 0), greens[(k + y) % greens.size()])
		if rng.randf() < 0.05:
			t.add(base + off + Vector3i(0, tall, 0), [Color("ff8fb1"), Color("ffd166"), Color("f4efe6"), Color("c9a4f5")][rng.randi() % 4])


## A leafy bush: a rounded clump of dark and light leaves (0.25 m voxels), sometimes with red berries.
static func _bush(bm: VoxelMesher, base: Vector3i, rng: RandomNumberGenerator) -> void:
	var leaf := [Color("3f7a2c"), Color("4d8a33"), Color("35702a"), Color("5a9b3e")]
	var r := rng.randf_range(1.3, 2.1)
	var berries := rng.randf() < 0.3
	for x in range(-2, 3):
		for y in range(0, 4):
			for z in range(-2, 3):
				if Vector3(x, (y - 1.0) * 1.3, z).length() < r + rng.randf_range(-0.3, 0.3):
					var c: Color = leaf[rng.randi() % leaf.size()]
					if berries and rng.randf() < 0.08:
						c = Color("c8302a")
					bm.add(base + Vector3i(x, y, z), c)


static func _tree(m: VoxelMesher, base: Vector3i, rng: RandomNumberGenerator) -> void:
	var h := rng.randi_range(4, 7)
	for y in h:
		m.add(base + Vector3i(0, y, 0), Color("6b4a2f"))
	var r := rng.randf_range(1.8, 2.6)
	var leaf := [Color("3f7a2c"), Color("4d8a33"), Color("35702a")]
	for x in range(-3, 4):
		for y in range(-2, 4):
			for z in range(-3, 4):
				if Vector3(x, y * 1.2, z).length() < r + rng.randf_range(-0.3, 0.3):
					m.add(base + Vector3i(x, h + y, z), leaf[rng.randi() % leaf.size()])


## A wide flat meadow beyond the ring (no collision: the edge walls stop you first).
func _build_meadow() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("5b8a3a").darkened(0.05)   # the mainland palette, a touch darker far off
	mat.roughness = 1.0
	pm.material = mat
	mi.mesh = pm
	mi.position = Vector3(0, -1.6, 0)  # below the lake bed, so it never covers water
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## The rippling water (water.gdshader): its color and alpha, its own glow, and how strong the ripples are.
static func water_material(color: Color, glow: Color, ripple: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WATER_SHADER
	mat.set_shader_parameter("water", color)
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("ripple", ripple)
	return mat


func _build_lake() -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = TerrainRules.LAKE_R + 0.6
	cm.bottom_radius = TerrainRules.LAKE_R + 0.6
	cm.height = 0.05
	cm.radial_segments = 48
	cm.material = water_material(Color(0.22, 0.52, 0.7, 0.72), Color("1c4c6b"), 0.6)
	mi.mesh = cm
	mi.position = Vector3(TerrainRules.LAKE_C.x, TerrainRules.WATER_Y, TerrainRules.LAKE_C.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
