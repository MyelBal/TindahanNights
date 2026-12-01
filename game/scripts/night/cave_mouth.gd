class_name CaveMouth
extends RefCounted
## Where the creatures come from: a rocky cave mouth with an old mine frame at the start of every lane's
## trail out in the hills. Creatures spawn just inside it (LaneMap.approach_point) and walk out; the garage's
## vehicles drive all the way to it. A lane not yet open is sealed by a boulder, which rumbles aside on the
## night the lane opens. Visual only (no collision): creatures walk straight out of the dark.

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


## Build one cave mouth (a Node3D at the face, local +Z into the hill) with a "Plug" boulder and a "Glow" light.
static func build(lane: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Cave_" + lane
	var out := out_dir(lane)
	root.position = spawn_point(lane) - out * FACE_IN
	root.rotation.y = atan2(out.x, out.z)
	var body := Node3D.new()
	root.add_child(body)
	var m := VoxelMesher.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(lane)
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
	# An old mine frame (posts and a lintel) at the mouth.
	var wood := Color("6b4a2f")
	for x in [-5, 4]:
		for y in range(0, 11):
			m.add(Vector3i(x, y, -1), wood)
	for x in range(-6, 6):
		m.add(Vector3i(x, 11, -1), wood.lightened(0.08))
	_mesh(body, m)
	root.set_meta("voxels", m.voxels())   # what it breaks into (FinalScene)
	# The dark at the back of the tunnel.
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 3.2, 0.1)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("040305")
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = dark
	back.mesh = bm
	back.position = Vector3(0, 1.4, 3.6)
	root.add_child(back)
	# A red glow deep inside while the lane is open at night.
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color("ff3b3b")
	glow.light_energy = 0.0
	glow.omni_range = 5.0
	glow.position = Vector3(0, 1.2, 2.2)
	root.add_child(glow)
	# The boulder that seals a lane not yet open.
	var plug := Node3D.new()
	plug.name = "Plug"
	var pb := Node3D.new()
	plug.add_child(pb)
	var pm := VoxelMesher.new()
	for x in range(-6, 6):
		for y in range(0, 13):
			for z in range(-2, 3):
				if Vector3((x + 0.5) / 6.0, (y - 5.0) / 8.0, z / 3.0).length() <= 1.05 + rng.randf_range(-0.08, 0.08):
					pm.add(Vector3i(x, y, z), Color("7a7067").darkened(0.1 * float((x + y + z) % 3)))
	_mesh(pb, pm)
	root.add_child(plug)
	return root


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(VOX, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)
