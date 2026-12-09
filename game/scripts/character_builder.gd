class_name CharacterBuilder
extends RefCounted
## Chibi voxel characters (1/16 m voxels, baked AO) built from jointed parts so they can animate.
## Model faces +Z. Pivots: LegL/LegR at the hips, Torso at the waist, ArmL/ArmR at the shoulders,
## Head at the neck, Gun parented to ArmR. Arms hang along -Y; rotation.x = -PI/2 points one forward.

const V := 0.0625

const LOOKS := {
	# Him: short black hair with a fringe and faded sides, warm morena skin, a mole by the lip,
	# navy button-up shirt, dark pants.
	"him": {
		"skin": Color("c98d64"), "shirt": Color("1f2a4a"), "trim": Color("e9eef2"), "pants": Color("26272e"),
		"shoes": Color("2b2b30"), "sole": Color("e8e2d6"), "hair": Color("120e0d"), "eyes": Color("1d1410"),
		"blush": Color("c27a5c"), "gun": Color("3a3f4b"), "accent": Color("59c3ff"),
		"long_hair": false, "bow": false, "skirt": false, "buttons": true, "fade": true, "mole": true,
	},
	# Her: long straight black hair with soft bangs and a small pearl clip, morena skin, a white polo with
	# red, green and blue stripes and an orange collar.
	"her": {
		"skin": Color("d49d74"), "shirt": Color("f4f1ea"), "trim": Color("f26a1b"), "pants": Color("2f3442"),
		"shoes": Color("8c3b56"), "sole": Color("fff4f8"), "hair": Color("16100e"), "eyes": Color("1d1410"),
		"blush": Color("e08a78"), "gun": Color("f3e9f0"), "accent": Color("ff5c93"),
		"long_hair": true, "bow": false, "clip": true, "skirt": false,
		"stripes": [Color("d8352f"), Color("2f9a52"), Color("4f7fd0")],
	},
}


## Him or her (any other id is him). Only the couple flash when hit (the player's hurt flash), so only their
## bodies carry the flash shader (see VoxelMesher.SHADER_FULL_FLASH).
static func build(look_id: String) -> Node3D:
	var id := look_id if LOOKS.has(look_id) else "him"
	return build_kept(id, LOOKS[id])


## A person whose look never changes, named `key` (him, her, the loading screen's suki): a copy of one template
## kept for the session. Building a person costs 15-25 ms on a PC and several times that on a phone, which froze
## the menu for a moment after Play or Continue while the loading screen put four of them on its hill. One-off
## looks (each customer, each tanod) use build_look. A key always names the same look; the couple's keys (him,
## her) get the flash shader (see build).
static func build_kept(key: String, look: Dictionary) -> Node3D:
	return ModelTemplates.copy_of("character:" + key, _template.bind(look, LOOKS.has(key)), "model").model


## Lines `key`'s template up for the background worker (ShaderWarmup, at boot).
static func prebuild(key: String, look: Dictionary) -> void:
	ModelTemplates.queue("character:" + key, _template.bind(look, LOOKS.has(key)))


static func _template(look: Dictionary, with_flash: bool) -> Dictionary:
	return {"model": build_look(look, with_flash)}


## Her in a memory chapter, where the camera mostly sees her from the front.
static func her_memory_look() -> Dictionary:
	var look: Dictionary = LOOKS["her"].duplicate()
	look["front_locks"] = true
	return look


## Random townsfolk look for customers, deterministic per seed.
static func random_look(seed_value: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var skins := [Color("f0c4a4"), Color("e2a982"), Color("c98e66"), Color("a8714d"), Color("8a5a3c")]
	var hairs := [Color("1d1712"), Color("2c1b14"), Color("4a3326"), Color("8c8c8c"), Color("d9d4cc")]
	var shirts := [Color("e85d75"), Color("4a90d9"), Color("f5d76e"), Color("6cbf84"), Color("f29b5b"), Color("9b7fd4"), Color("f4f4f4"), Color("c7362f")]
	var pants := [Color("2d3a55"), Color("4b3b2f"), Color("6b6f78"), Color("1f1f24"), Color("8b6f4e")]
	var female := r.randf() < 0.5
	var shirt: Color = shirts[r.randi() % shirts.size()]
	return {
		"skin": skins[r.randi() % skins.size()], "shirt": shirt, "trim": shirt.lightened(0.35),
		"pants": pants[r.randi() % pants.size()], "shoes": Color("2b2b30"), "sole": Color("d8d2c6"),
		"hair": hairs[r.randi() % hairs.size()], "eyes": Color("2a1d17"), "blush": Color("e89a86"),
		"gun": Color("3a3f4b"), "accent": shirt, "long_hair": female and r.randf() < 0.7, "bow": false,
		"skirt": female and r.randf() < 0.5, "no_gun": true,
	}


## `with_flash`: the body can flash when hit (see build).
static func build_look(look: Dictionary, with_flash := false) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var leg_l := _pivot(root, "LegL", Vector3(-2.5, 7, 0) * V)
	_mesh(leg_l, _leg(look), Vector3.ZERO, with_flash)
	var leg_r := _pivot(root, "LegR", Vector3(2.5, 7, 0) * V)
	_mesh(leg_r, _leg(look), Vector3.ZERO, with_flash)
	var torso := _pivot(root, "Torso", Vector3(0, 7, 0) * V)
	_mesh(torso, _torso(look), Vector3.ZERO, with_flash)
	var arm_l := _pivot(torso, "ArmL", Vector3(-6.5, 8, 0) * V)
	_mesh(arm_l, _arm(look), ARM_CENTER, with_flash)
	var arm_r := _pivot(torso, "ArmR", Vector3(6.5, 8, 0) * V)
	_mesh(arm_r, _arm(look), ARM_CENTER, with_flash)
	# Half a voxel over in x and z: the gun's voxels are off-centre the same way the arm's were, and it is
	# turned half round, so this puts it back under the middle of the hand.
	var gun := _pivot(arm_r, "Gun", Vector3(0.5, -8, 0.5) * V)
	# Turned half round the barrel: the voxel guns have their grip toward +Z, and with the arm raised to aim
	# (-90 deg about X) +Z points up, so every third-person gun was held upside down (user: "the weapons are
	# upsidedown"). First person turns its own copy the other way (+90 deg) and was right already.
	gun.rotation.y = PI
	if not look.get("no_gun", false):
		_mesh(gun, _gun(look), Vector3.ZERO, with_flash)
	var head := _pivot(torso, "Head", Vector3(0, 9, 0) * V)
	_mesh(head, _head(look), Vector3.ZERO, with_flash)
	return root


static func _pivot(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position = pos
	parent.add_child(p)
	return p


## An arm's voxels run -1..1, which is x and z from -1 to 2: centred half a voxel off its shoulder pivot. Shifted
## back, both arms sit flush against the torso (x -5..5) and swing about their own middle; before, the right
## arm stood half a voxel off the body and the left sank half a voxel into it.
const ARM_CENTER := Vector3(-0.5, 0, -0.5) * V


static func _mesh(parent: Node3D, m: VoxelMesher, offset := Vector3.ZERO, with_flash := false) -> void:
	# ONE mesh and ONE MeshInstance3D per part: a person is a handful of draw calls instead of dozens (many
	# people in a store day were choking integrated graphics).
	var mi := MeshInstance3D.new()
	m.flashes = with_flash
	mi.mesh = m.build_mesh(V)
	mi.position = offset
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
	elif l.get("uniform", false):
		# Store uniform: a polo in the brand color, collar and placket in the trim, a white name badge
		# (position, with a brand-color stripe) on the left chest, and a belt.
		_fill(m, Vector3i(-5, 0, -3), Vector3i(4, 0, 2), l.pants)
		m.add(Vector3i(0, 0, 3), Color("c9a24a"))
		_fill(m, Vector3i(-3, 8, 3), Vector3i(2, 8, 3), l.trim)       # collar
		m.add(Vector3i(-3, 7, 3), l.trim)
		m.add(Vector3i(2, 7, 3), l.trim)
		_fill(m, Vector3i(0, 4, 3), Vector3i(0, 7, 3), Color(l.shirt).darkened(0.18))   # placket
		_fill(m, Vector3i(-4, 5, 3), Vector3i(-2, 6, 3), Color("f4f4f4"))   # name badge
		_fill(m, Vector3i(-4, 6, 3), Vector3i(-2, 6, 3), l.accent)
		_fill(m, Vector3i(-5, 7, -3), Vector3i(-5, 8, 2), l.trim)       # sleeve seams
		_fill(m, Vector3i(4, 7, -3), Vector3i(4, 8, 2), l.trim)
	elif l.has("stripes"):
		# Striped polo: thin colored stripes every other row, orange collar and button placket.
		var st: Array = l.stripes
		for y in range(1, 8):
			if y % 2 == 0:
				var c: Color = st[(y / 2) % st.size()]
				_fill(m, Vector3i(-5, y, -3), Vector3i(4, y, 2), c)
		_fill(m, Vector3i(-5, 0, -3), Vector3i(4, 0, 2), l.pants)
		_fill(m, Vector3i(-3, 8, 3), Vector3i(2, 8, 3), l.trim)       # collar
		_fill(m, Vector3i(-3, 7, 3), Vector3i(-2, 7, 3), l.trim)
		_fill(m, Vector3i(1, 7, 3), Vector3i(2, 7, 3), l.trim)
		m.add(Vector3i(0, 5, 3), Color("f4f4f4"))
		m.add(Vector3i(0, 3, 3), Color("f4f4f4"))
	else:
		_fill(m, Vector3i(-5, 0, -3), Vector3i(4, 1, 2), l.pants)  # belt line
		m.add(Vector3i(0, 1, 3), Color("c9a24a"))  # buckle
		if l.get("buttons", false):
			_fill(m, Vector3i(-2, 8, 3), Vector3i(1, 8, 3), Color(l.shirt).lightened(0.15))  # collar
			for y in [6, 4, 2]:
				m.add(Vector3i(0, y, 3), l.trim)  # buttons
		else:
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
	if l.get("mole", false):
		m.add(Vector3i(-2, 3, 5), Color("3a2418"))  # the little mole above his lip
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
		if l.get("front_locks", false):
			# Down past the shoulders in front, so the length shows face on. Outside the face (x -6..5), widening
			# only below the chin.
			for x in [-7, 6]:
				_fill(m, Vector3i(x, -7, 3), Vector3i(x, 3, 5), hair)
			for x in [-6, 5]:
				_fill(m, Vector3i(x, -6, 4), Vector3i(x, -1, 5), hair)
	elif l.get("fade", false):
		# Faded sides: the lower side hair turns to a short dark fade, a soft fringe on top.
		for z in range(-5, 6):
			for y in range(4, 7):
				m.add(Vector3i(-7, y, z), Color(hair).lerp(l.skin, 0.45))
				m.add(Vector3i(6, y, z), Color(hair).lerp(l.skin, 0.45))
		for x in range(-6, 6):
			m.add(Vector3i(x, 12, -1 + (x % 2)), hair)  # volume on top
	else:
		for x in range(-6, 6, 3):
			m.add(Vector3i(x, 12, 0), hair)  # spikes
			m.add(Vector3i(x + 1, 12, -2), hair)
			m.add(Vector3i(x, 12, -4), hair)
	if l.get("cap", null) is Color:
		# A cap (the tanods'): crown over the hair, brim out over the eyes, a small gold badge.
		var cap: Color = l.cap
		_fill(m, Vector3i(-7, 10, -6), Vector3i(6, 13, 6), cap)
		_fill(m, Vector3i(-6, 10, 7), Vector3i(5, 10, 9), Color(cap).darkened(0.25))
		_fill(m, Vector3i(-1, 11, 7), Vector3i(0, 12, 7), Color("e8c45a"))
	if l.get("mustache", false):
		_fill(m, Vector3i(-3, 3, 6), Vector3i(2, 3, 6), l.hair)
	if l.get("clip", false):
		m.add(Vector3i(4, 9, 6), Color("fbf6ec"))  # little pearl hair clip
		m.add(Vector3i(5, 9, 6), Color("fbf6ec"))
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


## Wholesale box (0.45 m) with a colored label band.
static func crate_model(label: Color) -> Node3D:
	var root := Node3D.new()
	var m := VoxelMesher.new()
	var w := Color("b07a46")
	for x in range(-3, 4):
		for y in range(0, 6):
			for z in range(-3, 4):
				var edge := int(absi(x) == 3) + int(y == 0 or y == 5) + int(absi(z) == 3) >= 2
				m.add(Vector3i(x, y, z), Color("7a5134") if edge else w)
	for x in range(-2, 3):
		for y in range(2, 4):
			m.add(Vector3i(x, y, 3), label)
			m.add(Vector3i(x, y, -3), label)
	_mesh(root, m)
	return root


## Cash register on the counter, front toward +Z.
static func register_model() -> Node3D:
	var root := Node3D.new()
	var m := VoxelMesher.new()
	_fill(m, Vector3i(-3, 0, -3), Vector3i(2, 1, 2), Color("3a3f4b"))       # cash drawer
	_fill(m, Vector3i(-3, 2, -3), Vector3i(2, 3, 0), Color("4a505e"))       # body
	_fill(m, Vector3i(-2, 4, -3), Vector3i(1, 5, -2), Color("4a505e"))      # display post
	_fill(m, Vector3i(-2, 6, -3), Vector3i(1, 6, -3), Color("7ee081"))      # green display
	for x in range(-2, 2):
		for z in range(1, 3):
			m.add(Vector3i(x, 2, z), Color("d8d2c6") if (x + z) % 2 == 0 else Color("b9b2a5"))  # keys
	_mesh(root, m)
	root.scale = Vector3.ONE * 0.6
	return root


## A distinct voxel gun per type, built along -Y like the arm (barrel tip at the lowest y).
## Returns [mesher, muzzle_y] (muzzle_y in voxels).
static func gun_mesh(gun: String, l: Dictionary) -> Array:
	var m := VoxelMesher.new()
	var body: Color = l.gun
	var dark := Color(body).darkened(0.35)
	var acc: Color = l.accent
	var tip := -7
	match gun:
		"smg":
			_fill(m, Vector3i(-1, -8, -1), Vector3i(1, 0, 1), body)          # body
			_fill(m, Vector3i(0, -11, 0), Vector3i(0, -9, 0), dark)          # short barrel
			_fill(m, Vector3i(-1, -4, 2), Vector3i(0, -2, 5), dark)          # long magazine
			_fill(m, Vector3i(-1, 0, 2), Vector3i(1, 1, 3), dark)            # grip
			_fill(m, Vector3i(-1, -8, -2), Vector3i(1, -8, -2), acc)          # stripe
			tip = -12
		"shotgun":
			_fill(m, Vector3i(-1, -14, -1), Vector3i(1, 0, 0), Color("6b4a2f"))  # wooden body
			_fill(m, Vector3i(-1, -15, -1), Vector3i(1, -2, -1), dark)         # twin barrels
			_fill(m, Vector3i(-1, -8, 1), Vector3i(1, -5, 1), Color("8a5a32"))  # pump
			_fill(m, Vector3i(-1, 0, 1), Vector3i(1, 3, 2), Color("6b4a2f"))    # stock
			tip = -16
		"rifle":
			_fill(m, Vector3i(-1, -10, -1), Vector3i(1, 0, 1), body)
			_fill(m, Vector3i(0, -18, 0), Vector3i(0, -11, 0), dark)          # long barrel
			_fill(m, Vector3i(-1, -7, -3), Vector3i(1, -3, -2), Color("20242c")) # scope
			m.add(Vector3i(0, -7, -3), acc)
			_fill(m, Vector3i(-1, 0, 1), Vector3i(1, 4, 2), dark)             # stock
			tip = -19
		"autorifle":
			_fill(m, Vector3i(-1, -9, -1), Vector3i(1, 0, 1), body)            # receiver
			_fill(m, Vector3i(-1, -14, -1), Vector3i(1, -10, 0), dark)         # handguard
			_fill(m, Vector3i(0, -17, 0), Vector3i(0, -15, 0), dark)           # barrel
			_fill(m, Vector3i(0, -9, -2), Vector3i(0, -2, -2), Color("20242c"))  # carry rail
			_fill(m, Vector3i(-1, -6, 2), Vector3i(0, -4, 3), dark)            # magazine,
			_fill(m, Vector3i(-1, -5, 4), Vector3i(0, -3, 5), dark)            # curved forward
			_fill(m, Vector3i(-1, 0, 2), Vector3i(1, 1, 3), dark)              # grip
			_fill(m, Vector3i(-1, 1, 0), Vector3i(1, 4, 1), body.darkened(0.2))  # stock
			_fill(m, Vector3i(-1, -9, -2), Vector3i(1, -9, -2), acc)            # stripe
			tip = -18
		_:
			_fill(m, Vector3i(-1, -6, -1), Vector3i(1, 0, 1), body)
			_fill(m, Vector3i(-1, -1, 2), Vector3i(1, 0, 3), dark)
			m.add(Vector3i(0, -3, -2), acc)
	_fill(m, Vector3i(-1, tip, -1), Vector3i(1, tip, 1), acc)   # glowing muzzle ring
	if l.bow:
		m.add(Vector3i(2, -3, 0), acc)
	return [m, tip]
