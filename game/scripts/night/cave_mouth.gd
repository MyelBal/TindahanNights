class_name CaveMouth
extends RefCounted
## Where the creatures come from, at the start of every lane's trail out in the hills (LaneReveal.ORIGIN): a
## rocky cave mouth with an old mine frame, a dense thicket of dark forest with a tunnel through it, or a giant
## balete tree with a hollow between its roots. Creatures spawn just inside it (LaneMap.approach_point) and
## walk out; the garage's vehicles drive all the way to it. Each is built under a "Body" node that LanePaths
## raises out of the ground the night its lane opens. Visual only (no collision): creatures walk straight
## out of the dark.

const VOX := 0.25   # coarse voxels: the mound is about 5 m wide and 4 m tall
## The cave's face sits this far toward town from the spawn point, so creatures appear inside the tunnel.
const FACE_IN := 1.2


static func spawn_point(lane: String) -> Vector3:
	return LaneMap.approach_point(lane)


## Unit vector from town out into the cave (local +Z of the cave node).
static func out_dir(lane: String) -> Vector3:
	var p := LaneMap.path(lane)
	var d := p[0] - p[1]
	d.y = 0.0
	return d.normalized()


## Is the opening carved here (local voxel coords: x across, y up, z into the hill)?
static func is_opening(x: int, y: int, z: int) -> bool:
	if z > 15:
		return false
	var half := 4.5
	if absf(x + 0.5) > half:
		return false
	var top := 8.0 + sqrt(maxf(0.0, half * half - (x + 0.5) * (x + 0.5))) * 0.7
	return y < top


## Build the origin of `lane` (a Node3D at the face, local +Z into the hill): its "Body" (what rises) and a
## red "Glow" light inside. Its voxels are kept in the "voxels" meta (FinalScene breaks it into them).
static func build(lane: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Cave_" + lane
	var out := out_dir(lane)
	root.position = spawn_point(lane) - out * FACE_IN
	root.rotation.y = atan2(out.x, out.z)
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(lane)
	var m := VoxelMesher.new()
	var kind := LaneReveal.origin(lane)
	var back_z := 3.6
	match kind:
		"thicket":
			_thicket(m, rng)
		"balete":
			_balete(m, rng)
			back_z = 2.6
		_:
			_cave(m, rng)
	_mesh(body, m)
	root.set_meta("voxels", m.voxels())
	root.set_meta("kind", kind)
	root.set_meta("height", _top(m) * VOX)
	# The dark at the back of the way in.
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 3.2, 0.1)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("040305")
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = dark
	back.mesh = bm
	back.position = Vector3(0, 1.4, back_z)
	body.add_child(back)
	# A red glow deep inside while the lane is open at night.
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color("ff3b3b")
	glow.light_energy = 0.0
	glow.omni_range = 5.0
	glow.position = Vector3(0, 1.2, back_z - 1.4)
	body.add_child(glow)
	return root


static func _top(m: VoxelMesher) -> int:
	var top := 0
	for c in m.voxels():
		top = maxi(top, (c as Vector3i).y)
	return top + 1


## A mound of rock with a tunnel and an old mine frame (posts and a lintel).
static func _cave(m: VoxelMesher, rng: RandomNumberGenerator) -> void:
	var rock := Color("6b6259")
	for x in range(-11, 11):
		for z in range(-3, 22):
			for y in range(0, 17):
				var e := Vector3((x + 0.5) / 11.0, y / 16.0, (z - 6.0) / 15.0)
				if e.length() > 1.0 + rng.randf_range(-0.06, 0.06):
					continue
				if is_opening(x, y, z):
					continue
				var depth := clampf(z / 16.0, 0.0, 1.0)
				var c := rock.darkened(0.12 * float((x * 7 + y * 3 + z * 5) % 3)).lerp(Color("6f7a4a"), 0.35 if y >= 14 else 0.0)
				if absf(x + 0.5) <= 5.5 and z >= 0:
					c = c.darkened(0.3 + depth * 0.5)   # the tunnel walls fall into shadow
				m.add(Vector3i(x, y, z), c)
	var wood := Color("6b4a2f")
	for x in [-5, 4]:
		for y in range(0, 11):
			m.add(Vector3i(x, y, -1), wood)
	for x in range(-6, 6):
		m.add(Vector3i(x, 11, -1), wood.lightened(0.08))


const LEAVES := [Color("24402a"), Color("2c4a2a"), Color("355a30"), Color("1f3624")]


## A dense thicket of dark forest: trunks on both sides and behind, their crowns closing over a tunnel of
## leaves, ferns at its mouth and a few bamboo stalks above it all.
static func _thicket(m: VoxelMesher, rng: RandomNumberGenerator) -> void:
	var bark := Color("4a3a2c")
	var trees := []
	for side in [-1, 1]:
		for k in 4:
			trees.append(Vector2i(side * rng.randi_range(7, 10), k * 5 - 1 + rng.randi_range(0, 2)))
	for x in range(-8, 9, 4):
		trees.append(Vector2i(x + rng.randi_range(-1, 1), rng.randi_range(17, 20)))
	for tr in trees:
		var h := rng.randi_range(9, 13)
		for y in h:
			for dx in [0, 1]:
				for dz in [0, 1]:
					m.add(Vector3i(tr.x + dx, y, tr.y + dz), bark.darkened(0.1 * float((y + dx) % 2)))
		_blob(m, Vector3(tr.x + 0.5, h, tr.y + 0.5), Vector3(4.5, 3.2, 4.5), rng, 0.0)
	# The roof of leaves over the way in, and a wall of them at the back.
	for x in range(-7, 7):
		for z in range(-1, 18):
			for y in range(9, 12 + rng.randi_range(0, 2)):
				if rng.randf() < 0.92:
					m.add(Vector3i(x, y, z), _leaf(rng).darkened(0.25 + clampf(z / 18.0, 0.0, 1.0) * 0.4))
	for x in range(-7, 7):
		for y in range(0, 10):
			for z in range(15, 18):
				m.add(Vector3i(x, y, z), _leaf(rng).darkened(0.6))
	for side in [-1, 1]:   # the tunnel's walls: undergrowth thick enough to see nothing through
		for z in range(-1, 16):
			for y in range(0, 9):
				for w in 2:
					if rng.randf() < 0.85:
						m.add(Vector3i(side * (5 + w) - (1 if side < 0 else 0), y, z), _leaf(rng).darkened(0.2 + clampf(z / 16.0, 0.0, 1.0) * 0.4))
	for i in 10:   # ferns at the mouth
		var fx := rng.randi_range(5, 9) * (1 if i % 2 == 0 else -1)
		_blob(m, Vector3(fx, 0.5, rng.randi_range(-3, 1)), Vector3(1.8, 1.4, 1.8), rng, 0.15)
	for i in 5:   # bamboo over it all
		var bx := rng.randi_range(-10, 10)
		var bz := rng.randi_range(8, 16)
		for y in rng.randi_range(13, 19):
			m.add(Vector3i(bx, y, bz), Color("6f8f42").darkened(0.25 if y % 4 == 0 else 0.0))
	for x in range(-5, 5):   # the way in stays open (a low crown must not hang into it)
		for y in range(0, 9):
			for z in range(-4, 15):
				m.remove(Vector3i(x, y, z))


## The balete: a giant strangler fig, its trunk a cage of twisted roots with a hollow at the bottom (the way
## in), a wide dark crown, aerial roots hanging from it, and a red cloth tied round it (the spirits' tree).
static func _balete(m: VoxelMesher, rng: RandomNumberGenerator) -> void:
	var root_c := Color("7a6a58")
	var cz := 8.0
	var cols := 16
	for i in cols:
		var a := TAU * i / cols
		var front := cos(a - PI * 1.5)   # 1 facing the town (-Z)
		for y in range(0, 24):
			if front > 0.6 and y < 11:
				continue   # the hollow's mouth
			var r := 5.0 + (2.5 if y < 3 else 0.0) * (3.0 - y) / 3.0 + sin(y * 0.5 + i) * 0.5
			var p := Vector2(cos(a + y * 0.04), sin(a + y * 0.04)) * r
			m.add(Vector3i(roundi(p.x), y, roundi(p.y + cz)), root_c.darkened(0.08 * float((i + y) % 3)))
			m.add(Vector3i(roundi(p.x * 0.9), y, roundi(p.y * 0.9 + cz)), root_c.darkened(0.25))
	for y in range(11, 26):   # the roots grow together into one trunk
		var r := 5.5 - (y - 11) * 0.06
		for x in range(-6, 7):
			for z in range(-6, 7):
				var d := Vector2(x, z).length()
				if d <= r and (d >= r - 1.5 or y >= 14):
					m.add(Vector3i(x, y, int(cz) + z), root_c.darkened(0.06 * float((x + y + z) % 3)))
	for y in range(0, 11):   # the dark inside the hollow
		for x in range(-3, 4):
			m.add(Vector3i(x, y, int(cz) + 4), Color("140f0c"))
	for x in range(-6, 7):   # the red cloth round the trunk
		for z in range(-6, 7):
			var d := Vector2(x, z).length()
			if d >= 5.0 and d <= 6.2:
				m.add(Vector3i(x, 15, int(cz) + z), Color("b3261e"))
	_blob(m, Vector3(0, 30, cz), Vector3(16.0, 5.5, 14.0), rng, 0.0)
	for i in 26:   # aerial roots hanging from the crown
		var a := rng.randf() * TAU
		var rr := rng.randf_range(7.0, 14.0)
		var x := roundi(cos(a) * rr)
		var z := roundi(sin(a) * rr + cz)
		if z < 1 and absi(x) < 6:
			continue   # never across the way in
		for y in range(rng.randi_range(6, 16), 27):
			m.add(Vector3i(x, y, z), Color("8a7a66").darkened(0.1 * float(y % 2)))


static func _leaf(rng: RandomNumberGenerator) -> Color:
	return LEAVES[rng.randi() % LEAVES.size()]


## A rough ellipsoid of leaves (`lift` lightens it a little: ferns).
static func _blob(m: VoxelMesher, c: Vector3, r: Vector3, rng: RandomNumberGenerator, lift: float) -> void:
	for x in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
		for y in range(maxi(0, floori(c.y - r.y)), ceili(c.y + r.y) + 1):
			for z in range(floori(c.z - r.z), ceili(c.z + r.z) + 1):
				var e := Vector3((x + 0.5 - c.x) / r.x, (y + 0.5 - c.y) / r.y, (z + 0.5 - c.z) / r.z)
				if e.length() <= 1.0 + rng.randf_range(-0.12, 0.05):
					m.add(Vector3i(x, y, z), _leaf(rng).lightened(lift))


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(VOX, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)
