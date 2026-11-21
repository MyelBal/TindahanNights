class_name CharacterBuilder
extends RefCounted
## Chibi voxel characters (1/16 m voxels, baked AO) built from jointed parts so they can animate.
## Model faces +Z. Pivots: LegL/LegR at the hips, Torso at the waist, ArmL/ArmR at the shoulders,
## Head at the neck, Gun parented to ArmR. Arms hang along -Y; rotation.x = -PI/2 points one forward.

const V := 0.0625

const LOOKS := {
	"him": {
		"skin": Color("e2a982"), "shirt": Color("2f7fb8"), "trim": Color("e9eef2"), "pants": Color("2d3a55"),
		"shoes": Color("2b2b30"), "sole": Color("e8e2d6"), "hair": Color("1d1712"), "eyes": Color("2a1d17"),
		"blush": Color("e89a86"), "gun": Color("3a3f4b"), "accent": Color("59c3ff"),
		"long_hair": false, "bow": false, "skirt": false,
	},
	"her": {
		"skin": Color("f0c4a4"), "shirt": Color("ff86b0"), "trim": Color("fff4f8"), "pants": Color("f4ead9"),
		"shoes": Color("8c3b56"), "sole": Color("fff4f8"), "hair": Color("2c1b14"), "eyes": Color("2a1d17"),
		"blush": Color("ff8fa3"), "gun": Color("f3e9f0"), "accent": Color("ff5c93"),
		"long_hair": true, "bow": true, "skirt": true,
	},
}


static func build(look_id: String) -> Node3D:
	var look: Dictionary = LOOKS.get(look_id, LOOKS["him"])
	var root := Node3D.new()
	root.name = "Model"
	var leg_l := _pivot(root, "LegL", Vector3(-2.5, 7, 0) * V)
	_mesh(leg_l, _leg(look))
	var leg_r := _pivot(root, "LegR", Vector3(2.5, 7, 0) * V)
	_mesh(leg_r, _leg(look))
	var torso := _pivot(root, "Torso", Vector3(0, 7, 0) * V)
	_mesh(torso, _torso(look))
	var arm_l := _pivot(torso, "ArmL", Vector3(-6.5, 8, 0) * V)
	_mesh(arm_l, _arm(look))
	var arm_r := _pivot(torso, "ArmR", Vector3(6.5, 8, 0) * V)
	_mesh(arm_r, _arm(look))
	var gun := _pivot(arm_r, "Gun", Vector3(0, -8, 0) * V)
	_mesh(gun, _gun(look))
	var head := _pivot(torso, "Head", Vector3(0, 9, 0) * V)
	_mesh(head, _head(look))
	return root


static func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	return p


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	# Parts straddle the origin, so the mesher returns up to 4 chunks; attach them all.
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)


static func _fill(m: VoxelMesher, from: Vector3i, to: Vector3i, c: Color) -> void:
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				m.add(Vector3i(x, y, z), c)


static func _leg(l: Dictionary) -> VoxelMesher:
	var m := VoxelMesher.new()
	_fill(m, Vector3i(-2, -5, -2), Vector3i(1, -1, 1), l.pants if not l.skirt else l.skin)
	_fill(m, Vector3i(-2, -7, -2), Vector3i(1, -6, 2), l.shoes)
	_fill(m, Vector3i(-2, -7, -2), Vector3i(1, -7, 2), l.sole)
	if l.skirt:
		_fill(m, Vector3i(-2, -5, -2), Vector3i(1, -5, 1), l.trim)  # socks
	return m


static func _torso(l: Dictionary) -> VoxelMesher:
	var m := VoxelMesher.new()
	_fill(m, Vector3i(-5, 0, -3), Vector3i(4, 8, 2), l.shirt)
	if l.skirt:
		_fill(m, Vector3i(-6, -1, -4), Vector3i(5, 2, 3), l.pants)  # pleated skirt
		for x in range(-6, 6, 2):
			m.add(Vector3i(x, -1, 3), Color(l.pants).darkened(0.12))
			m.add(Vector3i(x, -1, -4), Color(l.pants).darkened(0.12))
		_fill(m, Vector3i(-2, 7, 3), Vector3i(1, 8, 3), l.trim)  # collar
		m.add(Vector3i(0, 5, 3), l.accent)  # heart button
		m.add(Vector3i(-1, 5, 3), l.accent)
	else:
		_fill(m, Vector3i(-5, 0, -3), Vector3i(4, 1, 2), l.pants)  # belt line
		m.add(Vector3i(0, 1, 3), Color("c9a24a"))  # buckle
		_fill(m, Vector3i(-5, 5, 2), Vector3i(4, 5, 2), l.trim)  # chest stripe
	return m


static func _arm(l: Dictionary) -> VoxelMesher:
	var m := VoxelMesher.new()
	_fill(m, Vector3i(-1, -3, -1), Vector3i(1, 0, 1), l.shirt)
	_fill(m, Vector3i(-1, -7, -1), Vector3i(1, -4, 1), l.skin)
	return m


static func _gun(l: Dictionary) -> VoxelMesher:
	var m := VoxelMesher.new()
	_fill(m, Vector3i(-1, -6, -1), Vector3i(1, 0, 1), l.gun)  # barrel along -Y (forward when aiming)
	_fill(m, Vector3i(-1, -1, 2), Vector3i(1, 0, 3), Color(l.gun).darkened(0.25))  # grip
	_fill(m, Vector3i(-1, -7, -1), Vector3i(1, -7, 1), l.accent)  # glowing muzzle ring
	m.add(Vector3i(0, -3, -2), l.accent)  # sight
	if l.bow:
		m.add(Vector3i(2, -3, 0), l.accent)  # little heart decal
		m.add(Vector3i(2, -4, 0), l.accent)
	return m


static func _head(l: Dictionary) -> VoxelMesher:
	var m := VoxelMesher.new()
	var skin: Color = l.skin
	_fill(m, Vector3i(-6, 0, -5), Vector3i(5, 10, 5), skin)
	# Face on +Z (z = 5): big eyes with a sparkle, blush, small smile.
	for ex in [-4, 2]:
		_fill(m, Vector3i(ex, 3, 5), Vector3i(ex + 1, 5, 5), l.eyes)
		m.add(Vector3i(ex, 5, 5), Color("ffffff"))
	m.add(Vector3i(-5, 2, 5), l.blush)
	m.add(Vector3i(4, 2, 5), l.blush)
	var lip := Color("b5534f")
	for c in [Vector3i(-2, 2, 5), Vector3i(-1, 1, 5), Vector3i(0, 1, 5), Vector3i(1, 2, 5)]:
		m.add(c, lip)  # smile
	if l.bow:
		m.add(Vector3i(-5, 6, 5), l.eyes)  # lashes
		m.add(Vector3i(4, 6, 5), l.eyes)
	# Hair shell: top, back, sides, bangs.
	var hair: Color = l.hair
	var hl := Color(hair).lightened(0.18)
	_fill(m, Vector3i(-7, 9, -6), Vector3i(6, 11, 6), hair)
	_fill(m, Vector3i(-7, 2 if not l.long_hair else -6, -6), Vector3i(6, 11, -6), hair)
	_fill(m, Vector3i(-7, 4, -6), Vector3i(-7, 11, 5), hair)
	_fill(m, Vector3i(6, 4, -6), Vector3i(6, 11, 5), hair)
	for x in range(-7, 7):
		var drop := 1 + int(abs(sin(x * 1.7)) * 2.0)
		for y in range(9 - drop, 9):
			m.add(Vector3i(x, y, 6), hair)
	if l.long_hair:
		_fill(m, Vector3i(-7, -6, -5), Vector3i(-7, 3, -2), hair)
		_fill(m, Vector3i(6, -6, -5), Vector3i(6, 3, -2), hair)
		for x in range(-7, 7):
			for y in range(-8 - int(abs(sin(x * 2.1)) * 2.0), -6):
				m.add(Vector3i(x, y, -6), hair)  # uneven strand tips
			if posmod(x, 3) == 0:
				for y in range(-6, 10):
					m.add(Vector3i(x, y, -6), hl)  # strand highlights
	else:
		for x in range(-6, 6, 3):
			m.add(Vector3i(x, 12, 0), hair)  # spikes
			m.add(Vector3i(x + 1, 12, -2), hair)
			m.add(Vector3i(x, 12, -4), hair)
	if l.bow:
		var bow := Color("ff3d7f")
		_fill(m, Vector3i(2, 11, -1), Vector3i(3, 13, -1), bow)
		_fill(m, Vector3i(6, 11, -1), Vector3i(7, 13, -1), bow)
		_fill(m, Vector3i(4, 12, -1), Vector3i(5, 12, -1), Color(bow).darkened(0.2))
	return m


## Practice scarecrow: post, straw body, burlap head with a stitched smile, target on the chest.
static func scarecrow() -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var m := VoxelMesher.new()
	var wood := Color("6b4a2f")
	var straw := [Color("d9b45a"), Color("e6c66e"), Color("c9a24a")]
	var burlap := Color("cfb48a")
	_fill(m, Vector3i(-1, 0, -1), Vector3i(0, 30, 0), wood)
	_fill(m, Vector3i(-12, 22, -1), Vector3i(11, 23, 0), wood)
	for x in range(-7, 7):
		for y in range(10, 25):
			for z in range(-3, 3):
				if Vector2(x + 0.5, (z + 0.5) * 1.4).length() < 6.5 - absf(y - 17) * 0.15:
					m.add(Vector3i(x, y, z), straw[(x * 7 + y * 3 + z) % 3])
	for x in range(-12, 12):
		if x < -6 or x > 5:
			for k in 2:
				m.add(Vector3i(x, 21 - k, -1 + k), straw[(x + k) % 3])
	_fill(m, Vector3i(-5, 25, -4), Vector3i(4, 33, 3), burlap)
	_fill(m, Vector3i(-6, 33, -5), Vector3i(5, 34, 4), Color("8a5a3a"))
	_fill(m, Vector3i(-3, 35, -3), Vector3i(2, 37, 2), Color("8a5a3a"))
	for e in [-3, 1]:
		_fill(m, Vector3i(e, 29, 4), Vector3i(e + 1, 30, 4), Color("2b2016"))
	for x in range(-3, 3):
		m.add(Vector3i(x, 27 if absi(x) < 2 else 28, 4), Color("5a3b26"))
	for r in range(0, 5):
		for a in range(0, 360, 6):
			var v := Vector2(cos(deg_to_rad(a)), sin(deg_to_rad(a))) * r
			var ring := Color("f4efe4") if r % 2 == 1 else Color("d43f3f")
			m.add(Vector3i(roundi(v.x), 17 + roundi(v.y), 3), ring)
	_mesh(root, m)
	return root
