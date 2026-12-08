class_name ExpeditionWorld
extends Node3D
## The endless forest beyond the portal. Chunks (16 m) stream in around the local player and out again;
## every peer builds identical chunks from the expedition seed. Chests open once (host-authoritative).

const RADIUS := 3      # chunks kept around the player
const V := 0.5         # voxel size here (lighter than town)

var seed_value := 0
## One shared voxel material for every forest chunk so the see-through hole (trees between the camera and
## a player fade away) can be driven with a single shader parameter.
var mat: ShaderMaterial = VoxelMesher.material()
var home_portal: Portal
var _chunks := {}      # Vector2i -> Node3D
var _chests := {}      # "cx_cz" -> Node3D (lid)
var _queue: Array[Vector2i] = []
var _branches := {}    # id -> Node3D (built from GameState.s.branches, survives chunk streaming)
var _branch_levels := {}
var _owned_chunks := {}
var _branch_pos := {}   # id -> Vector2 (local meters)  # Vector2i -> true: chunks taken by a branch (their lot/chest is hidden)


func _ready() -> void:
	name = "Expedition"
	position = ExpeditionRules.ORIGIN
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4000, 1, 4000)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	ground.add_child(cs)
	add_child(ground)
	home_portal = Portal.new()
	home_portal.label = "HOME"
	home_portal.position = Vector3(0, 0, 4)
	add_child(home_portal)
	visible = false


func begin(seed_in: int) -> void:
	seed_value = seed_in
	for c in _chunks.values():
		c.queue_free()
	_chunks.clear()
	_chests.clear()
	visible = true


func end() -> void:
	visible = false
	for w in _warps.values():
		(w as Node3D).queue_free()
	_warps.clear()
	for n in _strays.values():
		(n as Node3D).queue_free()
	_strays.clear()
	for b in _branches.values():
		b.queue_free()
	_branches.clear()
	_branch_levels.clear()
	_owned_chunks.clear()
	_branch_pos.clear()
	for c in _chunks.values():
		c.queue_free()
	_chunks.clear()
	_chests.clear()


## Called every frame with the local player's world position.
func stream(player_pos: Vector3) -> void:
	if not visible:
		return
	var local := player_pos - position
	var cc := Vector2i(floori(local.x / ExpeditionRules.CHUNK), floori(local.z / ExpeditionRules.CHUNK))
	for dx in range(-RADIUS, RADIUS + 1):
		for dz in range(-RADIUS, RADIUS + 1):
			var k := cc + Vector2i(dx, dz)
			if not _chunks.has(k) and not _queue.has(k):
				_queue.append(k)
	if not _queue.is_empty():
		_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(cc) < b.distance_squared_to(cc))
		var k: Vector2i = _queue.pop_front()
		if not _chunks.has(k):
			var t0 := Time.get_ticks_usec()
			_chunks[k] = _build_chunk(k)
			if OS.get_cmdline_user_args().has("--log"):
				print("CHUNK %s %s %.1f ms" % [k, ExpeditionRules.biome(seed_value, k.x, k.y), (Time.get_ticks_usec() - t0) / 1000.0])
	for k in _chunks.keys():
		if (k - cc).length() > RADIUS + 1.5:
			_chunks[k].queue_free()
			_chunks.erase(k)
			_chests.erase("%d_%d" % [k.x, k.y])  # its chest went with it (a stale entry crashed the game)
	_queue = _queue.filter(func(k: Vector2i) -> bool: return (k - cc).length() <= RADIUS + 1.0)


var _strays := {}   # pid -> Node3D
var _warps := {}    # branch id -> its warp stone


## A warp stone: a ring of purple runes on the ground around a glowing standing stone, WARP above it.
func _warp_stone() -> Node3D:
	var root := Node3D.new()
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.55
	tm.outer_radius = 0.75
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color("c37bff")
	rm.emission_enabled = true
	rm.emission = Color("c37bff")
	rm.emission_energy_multiplier = 2.5
	tm.material = rm
	ring.mesh = tm
	ring.scale = Vector3(1, 0.15, 1)
	ring.position.y = 0.03
	root.add_child(ring)
	var stone := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.9, 0.22)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("5a5468")
	sm.emission_enabled = true
	sm.emission = Color("8a5aff")
	sm.emission_energy_multiplier = 0.6
	bm.material = sm
	stone.mesh = bm
	stone.position = Vector3(0, 0.45, -0.9)
	root.add_child(stone)
	var l := Label3D.new()
	l.text = "WARP"
	l.font_size = 48
	l.outline_size = 10
	l.pixel_size = 0.008
	l.modulate = Color("e3c8ff")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 1.3, -0.9)
	root.add_child(l)
	var light := OmniLight3D.new()
	light.light_color = Color("c37bff")
	light.light_energy = 1.2
	light.omni_range = 3.0
	light.position = Vector3(0, 0.6, 0)
	root.add_child(light)
	return root


## The branch whose warp stone is under `pos` ("" if none).
func warp_near(pos: Vector3, range_m := 1.0) -> String:
	for id in _warps:
		var p: Vector3 = (_warps[id] as Node3D).global_position
		if Vector2(p.x - pos.x, p.z - pos.z).length() < range_m:
			return id
	return ""


## Lost pets waiting in their clearings (every peer): a shivering little pet on a mat of leaves with a
## "HELP!" sign above and a soft light; gone once rescued.
func sync_strays(lost: Array) -> void:
	for pid in _strays.keys():
		if not lost.has(pid):
			(_strays[pid] as Node3D).queue_free()
			_strays.erase(pid)
	for pid in lost:
		if _strays.has(pid):
			var n: Node3D = _strays[pid]
			(n.get_child(0) as Node3D).rotation.z = sin(Time.get_ticks_msec() * 0.03) * 0.04   # shivering
			continue
		var root := Node3D.new()
		var r := PetActor._build(pid)
		root.add_child(r[0])
		var mat := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.7
		cm.bottom_radius = 0.75
		cm.height = 0.04
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("8a6a3e")
		cm.material = lm
		mat.mesh = cm
		root.add_child(mat)
		var l := Label3D.new()
		l.text = "HELP!"
		l.font_size = 64
		l.outline_size = 12
		l.pixel_size = 0.008
		l.modulate = Color("ffd166")
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, 1.9, 0)
		root.add_child(l)
		var light := OmniLight3D.new()
		light.light_color = Color("ffe2a8")
		light.light_energy = 1.4
		light.omni_range = 4.0
		light.position = Vector3(0, 1.2, 0)
		root.add_child(light)
		add_child(root)
		root.position = ExpeditionRules.stray_pos(pid)
		_strays[pid] = root


## The lost pet within reach of `pos` ("" if none).
func stray_near(pos: Vector3, range_m := 2.2) -> String:
	for pid in _strays:
		if (_strays[pid] as Node3D).global_position.distance_to(pos) < range_m:
			return pid
	return ""


## Build or refresh branch stores from the shared state (every peer, every frame; cheap when unchanged).
func sync_branches(list: Array) -> void:
	if not visible:
		return
	for b in list:
		var id: String = b.id
		var lv := int(b.level)
		if _branch_levels.get(id, 0) == lv:
			continue
		var fresh := not _branches.has(id)
		if not fresh:
			_branches[id].queue_free()
		var node := _branch_model(b)
		add_child(node)
		_branches[id] = node
		if not _warps.has(id):
			var w := _warp_stone()
			add_child(w)
			w.position = BranchRules.warp_spot(b)
			_warps[id] = w
		_branch_levels[id] = lv
		_branch_pos[id] = Vector2(float(b.x), float(b.z))
		var k := BranchRules.chunk_of(b)
		if not _owned_chunks.has(k):
			_owned_chunks[k] = true
			if _chunks.has(k):  # rebuild the chunk without its lot marker
				_chunks[k].queue_free()
				_chunks.erase(k)
				_chests.erase("%d_%d" % [k.x, k.y])
		if not fresh:
			node.scale = Vector3.ONE * 0.6
			node.create_tween().tween_property(node, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK)


func _near_branch(p: Vector2, r: float) -> bool:
	for bp in _branch_pos.values():
		if p.distance_to(bp) < r:
			return true
	return false


## Lot for sale within range of `pos`: {"cx", "cz", "id"} or {}.
func lot_near(pos: Vector3, range_m := 3.2) -> Dictionary:
	var local := pos - position
	var cc := Vector2i(floori(local.x / ExpeditionRules.CHUNK), floori(local.z / ExpeditionRules.CHUNK))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := cc + Vector2i(dx, dz)
			if _owned_chunks.has(k):
				continue
			var f := ExpeditionRules.feature(seed_value, k.x, k.y)
			if f.kind == "lot" and Vector2(f.pos.x - local.x, f.pos.z - local.z).length() < range_m:
				return {"cx": k.x, "cz": k.y, "id": f.id}
	return {}


## A picnic blanket, carved tree or shrine within range of `pos`: {"kind", "cx", "cz", "id"} or {}.
func moment_near(pos: Vector3, range_m := 2.4) -> Dictionary:
	var local := pos - position
	var cc := Vector2i(floori(local.x / ExpeditionRules.CHUNK), floori(local.z / ExpeditionRules.CHUNK))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := cc + Vector2i(dx, dz)
			if _owned_chunks.has(k):
				continue
			var f := ExpeditionRules.feature(seed_value, k.x, k.y)
			if f.kind in ["picnic", "carving", "shrine"] and Vector2(f.pos.x - local.x, f.pos.z - local.z).length() < range_m:
				return {"kind": f.kind, "cx": k.x, "cz": k.y, "id": f.id}
	return {}


## Id of an owned branch within range of `pos`, or "".
func branch_near(pos: Vector3, list: Array, range_m := 3.8) -> String:
	var local := pos - position
	for b in list:
		if Vector2(float(b.x) - local.x, float(b.z) - local.z).length() < range_m:
			return b.id
	return ""


## Opened chests show their lid flipped open.
func sync_opened(opened: Array) -> void:
	for id in opened:
		if _chests.has(id):
			if not is_instance_valid(_chests[id]):
				_chests.erase(id)
				continue
			var lid: Node3D = _chests[id]
			# Open once. Stay under 90 degrees: past that the euler angles read back flipped and
			# re-checking the angle every frame made the lid spin.
			if not lid.get_meta("open", false):
				lid.set_meta("open", true)
				lid.create_tween().tween_property(lid, "rotation:x", -1.3, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Nearest unopened chest within range of `pos`: Vector2i chunk, or (9999, 9999).
func chest_near(pos: Vector3, opened: Array, range_m := 1.8) -> Vector2i:
	var local := pos - position
	var cc := Vector2i(floori(local.x / ExpeditionRules.CHUNK), floori(local.z / ExpeditionRules.CHUNK))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := cc + Vector2i(dx, dz)
			var f := ExpeditionRules.feature(seed_value, k.x, k.y)
			if f.kind == "chest" and not opened.has(f.id) and Vector2(f.pos.x - local.x, f.pos.z - local.z).length() < range_m:
				return k
	return Vector2i(9999, 9999)


func _build_chunk(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	var m := VoxelMesher.new()
	var small := VoxelMesher.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(k.x, k.y, seed_value))
	var n := int(ExpeditionRules.CHUNK / V)
	var bx := k.x * n
	var bz := k.y * n
	var bio := ExpeditionRules.biome(seed_value, k.x, k.y)
	var grass := [Color("4f7d34"), Color("5b8a3a"), Color("679644"), Color("3f6e2c")]
	match bio:
		"deep":
			grass = [Color("2f5a26"), Color("365f2a"), Color("2a5022"), Color("3a6630")]
		"paddy":
			grass = [Color("5f8f6a"), Color("6a9a74"), Color("4f8060"), Color("709f78")]
		"kogon":
			grass = [Color("8a9a4a"), Color("9aa854"), Color("7f8f42"), Color("a3b05e")]
		"bamboo":
			grass = [Color("5a8a3c"), Color("648f40"), Color("527f36"), Color("6b9846")]
	# The ground is one flat plane per chunk with a pixel per voxel (meshing 1024 flat voxels cost most of
	# a chunk's 15-35 ms build; the plane is the same look for almost nothing).
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for x in n:
		for z in n:
			var wx := bx + x
			var wz := bz + z
			var g: Color = grass[absi(hash(Vector2i(wx / 3, wz / 3))) % grass.size()]
			if bio == "paddy" and (wx % 6 == 0 or wz % 6 == 0):
				g = Color("8a6a3e")   # the dikes between the flooded plots
			img.set_pixel(x, z, g)
			if bio == "paddy" and wx % 6 != 0 and wz % 6 != 0 and (wx + wz) % 2 == 0:
				small.add(Vector3i(wx * 4 + 1, 0, wz * 4 + 1), Color("7fbf4a"))   # rice seedlings in rows
				small.add(Vector3i(wx * 4 + 1, 1, wz * 4 + 1), Color("a8d860"))
			elif bio == "kogon" and rng.randf() < 0.35:   # tall pale cogon grass tufts
				var gx := wx * 4 + rng.randi_range(0, 3)
				var gz := wz * 4 + rng.randi_range(0, 3)
				for y in rng.randi_range(2, 4):
					small.add(Vector3i(gx, y, gz), Color("c9c27a").darkened(0.08 * y))
			elif bio == "deep" and rng.randf() < 0.015:   # mushrooms in the gloom
				var mx := wx * 4 + 2
				var mz := wz * 4 + 2
				small.add(Vector3i(mx, 0, mz), Color("e8e0d0"))
				for o in [Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(-1, 1, 0), Vector3i(0, 1, 1), Vector3i(0, 1, -1)]:
					small.add(Vector3i(mx, 0, mz) + o, Color("d8352f") if o != Vector3i(0, 1, 0) else Color("f4efe6"))
			if bio in ["paddy", "kogon"]:
				continue
			if rng.randf() < 0.05:
				# Tiny flower (1/8 m voxels): green stem + colored head.
				var fx := wx * 4 + rng.randi_range(0, 3)
				var fz := wz * 4 + rng.randi_range(0, 3)
				small.add(Vector3i(fx, 0, fz), Color("3f7a2c"))
				small.add(Vector3i(fx, 1, fz), [Color("ff8fb1"), Color("ffd166"), Color("c9a4f5"), Color("f4efe6")][rng.randi() % 4])
	# A clearing around the chunk's chest, shrine, picnic or carved tree, so groves and trees do not hide it.
	var fe := ExpeditionRules.feature(seed_value, k.x, k.y)
	var clearing := Vector2(fe.pos.x, fe.pos.z) if fe.kind != "" else Vector2(INF, INF)
	# Bamboo groves: clumps of tall jointed stalks with leaf tufts.
	if bio == "bamboo":
		for c in rng.randi_range(4, 7):
			var cx0 := bx + rng.randi_range(2, n - 3)
			var cz0 := bz + rng.randi_range(2, n - 3)
			if Vector2(cx0, cz0).length() < 10 or _near_branch(Vector2(cx0, cz0) * V, 4.5) or (Vector2(cx0, cz0) * V).distance_to(clearing) < 3.5:
				continue
			for s in rng.randi_range(4, 7):
				var sx := cx0 + rng.randi_range(-1, 1)
				var sz := cz0 + rng.randi_range(-1, 1)
				var h2 := rng.randi_range(9, 15)
				for y in h2:
					m.add(Vector3i(sx, y, sz), Color("8fb04a") if y % 3 != 2 else Color("6f8a36"))
				m.add(Vector3i(sx + 1, h2 - 1, sz), Color("5f9a3a"))
				m.add(Vector3i(sx - 1, h2, sz), Color("5f9a3a"))
				m.add(Vector3i(sx, h2, sz + 1), Color("6aa842"))
	# trees (not near the portal); the deep forest has more and taller ones, the open fields none
	var tree_n := 0 if bio in ["paddy", "kogon"] else (rng.randi_range(1, 2) if bio == "bamboo" else (rng.randi_range(6, 9) if bio == "deep" else rng.randi_range(3, 6)))
	for i in tree_n:
		var tx := bx + rng.randi_range(2, n - 3)
		var tz := bz + rng.randi_range(2, n - 3)
		if Vector2(tx, tz).length() < 10 or _near_branch(Vector2(tx, tz) * V, 4.5) or (Vector2(tx, tz) * V).distance_to(clearing) < 3.5:
			continue
		var h := rng.randi_range(5, 9) + (4 if bio == "deep" else 0)
		for y in h:
			m.add(Vector3i(tx, y, tz), Color("6b4a2f"))
		var rad := rng.randf_range(2.2, 3.4)
		for x in range(-4, 5):
			for y in range(-3, 4):
				for z in range(-4, 5):
					if Vector3(x, y * 1.2, z).length() < rad + rng.randf_range(-0.4, 0.3):
						m.add(Vector3i(tx + x, h + y, tz + z), grass[rng.randi() % 3].darkened(0.05))
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(ExpeditionRules.CHUNK, ExpeditionRules.CHUNK)
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = ImageTexture.create_from_image(img)
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gm.roughness = 1.0
	pm.material = gm
	ground.mesh = pm
	ground.position = Vector3((bx + n * 0.5) * V, 0.0, (bz + n * 0.5) * V)
	root.add_child(ground)
	for mesh in m.build_chunks(V, 1000):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		root.add_child(mi)
	# Flowers, seedlings, grass tufts and mushrooms: thousands of tiny cubes, drawn as one MultiMesh (meshing
	# them face by face cost paddy and kogon chunks 10+ ms).
	var vox := small.voxels()
	if not vox.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE * 0.125
		var cm := StandardMaterial3D.new()
		cm.vertex_color_use_as_albedo = true
		cm.roughness = 0.9
		cube.material = cm
		mm.mesh = cube
		mm.instance_count = vox.size()
		var i := 0
		for c: Vector3i in vox:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, (Vector3(c) + Vector3.ONE * 0.5) * 0.125))
			mm.set_instance_color(i, vox[c])
			i += 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	var f := ExpeditionRules.feature(seed_value, k.x, k.y)
	if _owned_chunks.has(k):
		f = {"kind": ""}
	match f.kind:
		"chest":
			var chest := _chest_model()
			chest.position = f.pos
			root.add_child(chest)
			_chests[f.id] = chest.get_node("Lid")
		"lot":
			root.add_child(_lot_marker(f.pos))
		"shrine":
			root.add_child(_shrine(f.pos))
		"picnic":
			root.add_child(_picnic(f.pos))
		"carving":
			root.add_child(_carved_tree(f.pos))
	add_child(root)
	return root


func _chest_model() -> Node3D:
	var root := Node3D.new()
	var m := VoxelMesher.new()
	for x in range(-4, 4):
		for y in range(0, 4):
			for z in range(-3, 3):
				var edge := absi(x * 2 + 1) >= 7 or absi(z * 2 + 1) >= 5
				m.add(Vector3i(x, y, z), Color("ffd166") if edge else Color("8a5a32"))
	for mesh in m.build_chunks(0.0625, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.25, -0.19)
	var lm := VoxelMesher.new()
	for x in range(-4, 4):
		for y in range(0, 2):
			for z in range(0, 6):
				lm.add(Vector3i(x, y, z), Color("ffd166") if y == 1 else Color("a06a3a"))
	for mesh in lm.build_chunks(0.0625, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		lid.add_child(mi)
	root.add_child(lid)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffd166")
	glow.omni_range = 2.5
	glow.light_energy = 1.2
	glow.position = Vector3(0, 0.6, 0)
	root.add_child(glow)
	return root


func _lot_marker(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	for c in [Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(-2, 0, 2), Vector3(2, 0, 2)]:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.15, 0.8, 0.15)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("9a6a43")
		bm.material = mat
		post.mesh = bm
		post.position = c + Vector3(0, 0.4, 0)
		root.add_child(post)
	var l := Label3D.new()
	var touch := get_node_or_null("/root/Touch")   # a 3D sign: the phone's relabel pass misses it
	l.text = "LOT FOR SALE\n[%s] open a branch" % ("USE" if touch != null and touch.active else "F")
	l.font_size = 40
	l.outline_size = 8
	l.pixel_size = 0.006
	l.modulate = Color("fff4d6")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 1.6, 0)
	root.add_child(l)
	return root


func _shrine(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var m := VoxelMesher.new()
	for x in range(-3, 3):
		for z in range(-3, 3):
			for y in range(0, 3):
				m.add(Vector3i(x, y, z), Color("8d8a83"))
	for y in range(3, 8):
		m.add(Vector3i(0, y, 0), Color("b5562f"))
	for mesh in m.build_chunks(0.25, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	var flame := OmniLight3D.new()
	flame.light_color = Color("ffb347")
	flame.omni_range = 4.0
	flame.light_energy = 1.8
	flame.position = Vector3(0, 2.2, 0)
	root.add_child(flame)
	return root


## A checkered picnic blanket with a basket, two cushions and a thermos.
func _picnic(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var m := VoxelMesher.new()
	for x in range(-10, 10):
		for z in range(-8, 8):
			var red := (floori(x / 2.0) + floori(z / 2.0)) % 2 == 0
			m.add(Vector3i(x, 0, z), Color("d94a4a") if red else Color("f6efe2"))
	for c in [Vector3i(-7, 1, -5), Vector3i(4, 1, -5)]:   # two cushions
		for x in 4:
			for z in 4:
				m.add(c + Vector3i(x, 0, z), Color("f4a6c0"))
				m.add(c + Vector3i(x, 1, z), Color("f4a6c0") if x in [0, 3] or z in [0, 3] else Color("ffc4d6"))
	for x in range(-2, 3):   # the basket, with a handle
		for z in range(1, 5):
			for y in range(1, 4):
				m.add(Vector3i(x, y, z), Color("b07a3c") if (x + y) % 2 == 0 else Color("8f5f2c"))
	for x in range(-2, 3):
		m.add(Vector3i(x, 6 if absi(x) < 2 else 5, 3), Color("8f5f2c"))
	m.add(Vector3i(-2, 4, 3), Color("8f5f2c"))
	m.add(Vector3i(2, 4, 3), Color("8f5f2c"))
	m.add(Vector3i(-1, 4, 2), Color("e8c37a"))   # pandesal peeking out
	m.add(Vector3i(1, 4, 2), Color("e8c37a"))
	for y in range(1, 6):   # a thermos
		m.add(Vector3i(6, y, 3), Color("3a7bd5") if y < 5 else Color("dddddd"))
	for mesh in m.build_chunks(0.0625, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root


## An old tree with a heart carved in its trunk. Its mesh uses the forest's shared material so it fades like
## the other trees when it stands between the camera and a player (it hid the player whole).
func _carved_tree(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = at
	var m := VoxelMesher.new()
	var bark := Color("6b4a2e")
	for y in range(0, 22):
		for x in range(-4, 4):
			for z in range(-4, 4):
				if (x in [-4, 3] and z in [-4, 3]) and y > 2:
					continue
				m.add(Vector3i(x, y, z), bark if (x + y * 3 + z) % 5 != 0 else bark.darkened(0.15))
	for r in [Vector3i(-5, 0, 0), Vector3i(4, 0, -1), Vector3i(-1, 0, -5), Vector3i(1, 0, 4)]:   # roots
		m.add(r, bark.darkened(0.1))
		m.add(r + Vector3i(signi(r.x), 0, signi(r.z)), bark.darkened(0.1))
	var heart := ["01100110", "11111111", "11111111", "01111110", "00111100", "00011000"]
	for row in heart.size():   # the carved heart on the street side (+z), cut lighter into the bark
		for col in 8:
			if heart[row][col] == "1":
				m.add(Vector3i(col - 4, 10 - row, 4), Color("c98a5a") if row < 4 else Color("b67848"))
	for x in range(-8, 8):   # the crown
		for z in range(-8, 8):
			for y in range(20, 27):
				var d := Vector3(x + 0.5, (y - 23) * 1.4, z + 0.5).length()
				if d < 7.2 and (x * 7 + y * 3 + z * 5) % 11 != 0:
					m.add(Vector3i(x, y, z), Color("2f7a3a") if (x + z + y) % 3 != 0 else Color("3f9448"))
	for mesh in m.build_chunks(0.25, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		root.add_child(mi)
	return root


## A branch store: a small voxel sari-sari with a sign. Level 2 adds an awning and lights,
## level 3 a second floor and a glowing sign.
const BRANCH_BACK := 2.6


func _branch_model(b: Dictionary) -> Node3D:
	var root := Node3D.new()
	# Built just behind the lot spot so the buyer stands at its front door, not inside its walls.
	root.position = Vector3(float(b.x), 0, float(b.z) - BRANCH_BACK)
	var lv := int(b.level)
	var m := VoxelMesher.new()
	var wall: Color = [Color("6fb7a8"), Color("f2c14e"), Color("ff9ad5")][(hash(b.id) % 3 + 3) % 3]
	var floors := 1 if lv < 3 else 2
	var top := 10 * floors
	for x in range(-8, 8):
		for z in range(-6, 6):
			m.add(Vector3i(x, 0, z), Color("b9a58a"))
			var edge := x == -8 or x == 7 or z == -6 or z == 5
			if not edge:
				continue
			for y in range(1, top):
				var window := z == 5 and y >= 3 and y <= 6 and absi(x) <= 4
				if window:
					continue
				m.add(Vector3i(x, y, z), wall.darkened(0.08 if (x + y) % 5 == 0 else 0.0))
	for y in range(top, top + 4):
		var inset := y - top
		for x in range(-9 + inset, 9 - inset):
			for z in range(-7 + inset, 7 - inset):
				m.add(Vector3i(x, y, z), Color("c7362f").darkened(0.06 * (inset % 2)))
	if lv >= 2:
		for x in range(-8, 8):
			m.add(Vector3i(x, 7, 6), Color("fff4d6") if x % 2 == 0 else Color("d8352f"))  # awning
			m.add(Vector3i(x, 7, 7), Color("fff4d6") if x % 2 == 0 else Color("d8352f"))
	m.add(Vector3i(-3, 3, 4), Color("ffd166"))
	m.add(Vector3i(2, 3, 4), Color("7ee081"))
	# Storefront signboard in the main store's brand colors (branches follow the store tier).
	var brand := StoreTiers.tier(GameState.s)
	for x in range(-7, 7):
		m.add(Vector3i(x, 8, 6), brand.board)
		m.add(Vector3i(x, 9, 6), brand.board)
		m.add(Vector3i(x, 10, 6), brand.band)
	for mesh in m.build_chunks(0.25, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat   # fades like the trees when it hides a player (a level 3 branch is two floors)
		root.add_child(mi)
	var board := Label3D.new()
	board.text = str(b.name).to_upper()
	board.font_size = 72
	board.outline_size = 0
	board.pixel_size = 0.0034
	board.modulate = brand.text
	board.position = Vector3(-0.125, 2.25, 1.78)
	root.add_child(board)
	var sign := Label3D.new()
	sign.text = "Lv %d   +₱%d/day" % [lv, BranchRules.income(lv)]
	sign.font_size = 40
	sign.outline_size = 10
	sign.pixel_size = 0.006
	sign.modulate = Color("ffd166") if lv == 3 else Color("fff4d6")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, (top + 4) * 0.25 + 0.7, 0)
	root.add_child(sign)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd8a0")
	lamp.light_energy = 1.0 + 0.6 * lv
	lamp.omni_range = 5.0
	lamp.position = Vector3(0, 2.2, 2.4)
	root.add_child(lamp)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(4, top * 0.25, 3)
	cs.shape = bs
	cs.position = Vector3(-0.125, top * 0.125, -0.125)
	body.add_child(cs)
	root.add_child(body)
	return root
