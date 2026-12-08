class_name NewCreatureModels
extends RefCounted
## The Action update's creatures as voxel rigs (FolkloreModels' helpers, same 1/16 m voxels, faces +Z):
## the one-eyed laughing giant, the mound with an old man's face, and the serpent's head.


## Bungisngis: a clay-skinned giant in leaf-green shorts with one big eye and a wide grin. His rock is not
## part of the model: BungisngisBrain makes it, since it only shows while he laughs.
static func bungisngis() -> Dictionary:
	var skin := Color("b5754f")
	var belly := Color("d49a72")
	var leaf := Color("4f7a3a")
	var r := FolkloreModels._rig(9, 3.5, 12, 8.0)
	FolkloreModels._attach(r, r.leg_l, FolkloreModels._limb(r, r.leg_l, 5, 9, 5, leaf, skin, 3, 0.2))
	FolkloreModels._attach(r, r.leg_r, FolkloreModels._limb(r, r.leg_r, 5, 9, 5, leaf, skin, 3, 0.2))
	var t := VoxelMesher.new()
	FolkloreModels._fill(t, Vector3i(-7, 0, -4), Vector3i(6, 12, 4), skin, 0.25, 21)
	FolkloreModels._fill(t, Vector3i(-7, 0, -4), Vector3i(6, 2, 4), leaf, 0.2, 22)
	FolkloreModels._fill(t, Vector3i(-4, 3, 5), Vector3i(3, 8, 5), belly, 0.1, 23)
	FolkloreModels._attach(r, r.body, t)
	FolkloreModels._attach(r, r.arm_l, FolkloreModels._limb(r, r.arm_l, 5, 13, 5, skin, skin.darkened(0.15), 6, 0.25))
	FolkloreModels._attach(r, r.arm_r, FolkloreModels._limb(r, r.arm_r, 5, 13, 5, skin, skin.darkened(0.15), 6, 0.25))
	var h := VoxelMesher.new()
	FolkloreModels._fill(h, Vector3i(-5, 0, -5), Vector3i(4, 9, 4), skin, 0.15, 24)
	FolkloreModels._fill(h, Vector3i(-1, 9, -1), Vector3i(1, 12, 1), Color("2a1c14"))   # one tuft of hair
	FolkloreModels._fill(h, Vector3i(-2, 4, 5), Vector3i(1, 7, 5), Color("f2efe6"))     # the eye
	FolkloreModels._fill(h, Vector3i(-4, 1, 5), Vector3i(3, 1, 5), Color("7a1a1a"))     # the grin
	FolkloreModels._fill(h, Vector3i(-4, 2, 5), Vector3i(3, 2, 5), Color("7a1a1a"))
	for x in [-3, -1, 1, 3]:
		h.add(Vector3i(x, 2, 5), Color("f2efe6"))   # four teeth
	FolkloreModels._attach(r, r.head, h)
	FolkloreModels._glow(r.head, Vector3(0, 5.5, 6.2), Vector3(2, 2, 0.6), Color("ffd166"), 3.0)   # the eye's gold middle
	return r


## Nuno sa Punso: a stepped mound of earth with an old man's face under a straw hat, white beard, green eyes.
static func nuno() -> Dictionary:
	var earth := Color("7a5134")
	var skin := Color("a9805a")
	var r := FolkloreModels._rig(2, 1.5, 6, 3.5)
	for leg in [r.leg_l, r.leg_r]:
		FolkloreModels._attach(r, leg, FolkloreModels._limb(r, leg, 3, 2, 3, earth, earth.darkened(0.2), 1, 0.2))
	var t := VoxelMesher.new()
	FolkloreModels._fill(t, Vector3i(-7, 0, -7), Vector3i(6, 2, 6), earth, 0.25, 31)
	FolkloreModels._fill(t, Vector3i(-5, 3, -5), Vector3i(4, 4, 4), earth, 0.25, 32)
	FolkloreModels._fill(t, Vector3i(-3, 5, -3), Vector3i(2, 6, 2), earth, 0.25, 33)
	FolkloreModels._attach(r, r.body, t)
	FolkloreModels._attach(r, r.arm_l, FolkloreModels._limb(r, r.arm_l, 2, 5, 2, skin, skin.darkened(0.2), 2, 0.15))
	FolkloreModels._attach(r, r.arm_r, FolkloreModels._limb(r, r.arm_r, 2, 5, 2, skin, skin.darkened(0.2), 2, 0.15))
	var h := VoxelMesher.new()
	FolkloreModels._fill(h, Vector3i(-3, 0, -3), Vector3i(2, 5, 2), skin, 0.1, 34)
	FolkloreModels._fill(h, Vector3i(-3, -4, 1), Vector3i(2, -1, 3), Color("eeeae0"), 0.1, 35)   # beard
	FolkloreModels._fill(h, Vector3i(-5, 6, -5), Vector3i(4, 6, 4), Color("e6c66e"), 0.1, 36)    # salakot brim
	FolkloreModels._fill(h, Vector3i(-2, 7, -2), Vector3i(1, 8, 1), Color("e6c66e"), 0.1, 37)    # and its cap
	FolkloreModels._attach(r, r.head, h)
	FolkloreModels._glow(r.head, Vector3(-1.5, 3.0, 3.2), Vector3(1.2, 1.0, 0.4), Color("7dff8a"), 4.0)
	FolkloreModels._glow(r.head, Vector3(0.5, 3.0, 3.2), Vector3(1.2, 1.0, 0.4), Color("7dff8a"), 4.0)
	return r


## Batibat: a huge, broad woman grown out of a tree: bark skin, a wide crown of leaves for hair that carries the
## shape from the night camera, heavy lids over amber eyes, root feet.
static func batibat() -> Dictionary:
	var bark := Color("6b4a34")
	var face := Color("b98a62")
	var leaf := Color("3f6b2f")
	var moss := Color("6f9a3d")
	var r := FolkloreModels._rig(7, 4.0, 13, 9.0)
	for leg in [r.leg_l, r.leg_r]:
		FolkloreModels._attach(r, leg, FolkloreModels._limb(r, leg, 6, 7, 6, bark, bark.darkened(0.25), 3, 0.3))
	var t := VoxelMesher.new()
	FolkloreModels._fill(t, Vector3i(-9, 0, -6), Vector3i(8, 6, 6), bark, 0.3, 51)    # a wide trunk of hips
	FolkloreModels._fill(t, Vector3i(-7, 7, -4), Vector3i(6, 13, 4), bark, 0.3, 52)
	FolkloreModels._fill(t, Vector3i(-6, 8, 5), Vector3i(-2, 11, 5), moss, 0.2, 53)   # a mossy wrap
	FolkloreModels._fill(t, Vector3i(1, 8, 5), Vector3i(5, 11, 5), moss, 0.2, 54)
	FolkloreModels._fill(t, Vector3i(-9, 3, 7), Vector3i(8, 4, 7), moss, 0.25, 55)
	FolkloreModels._attach(r, r.body, t)
	for arm in [r.arm_l, r.arm_r]:
		FolkloreModels._attach(r, arm, FolkloreModels._limb(r, arm, 5, 14, 5, bark, face, 4, 0.3))
	var h := VoxelMesher.new()
	FolkloreModels._fill(h, Vector3i(-4, 0, -4), Vector3i(3, 8, 4), face, 0.15, 56)
	FolkloreModels._fill(h, Vector3i(-9, 8, -8), Vector3i(8, 12, 5), leaf, 0.35, 57)   # the crown, wide from above
	FolkloreModels._fill(h, Vector3i(-6, 13, -5), Vector3i(5, 15, 2), moss, 0.3, 58)
	FolkloreModels._fill(h, Vector3i(-8, 0, -6), Vector3i(-5, 8, -1), leaf, 0.35, 59)  # and falling down the sides
	FolkloreModels._fill(h, Vector3i(4, 0, -6), Vector3i(7, 8, -1), leaf, 0.35, 60)
	for x in [-3, 1]:
		FolkloreModels._fill(h, Vector3i(x, 5, 5), Vector3i(x + 1, 5, 5), bark.darkened(0.4))   # heavy lids
	FolkloreModels._fill(h, Vector3i(-2, 1, 5), Vector3i(1, 2, 5), Color("4a1c18"))             # a long mouth
	for p in [Vector3i(-9, 12, 3), Vector3i(7, 11, -2), Vector3i(1, 15, -3)]:
		h.add(p, Color("e8dcc0"))   # blossoms
	FolkloreModels._attach(r, r.head, h)
	for x in [-2.0, 2.0]:
		FolkloreModels._glow(r.head, Vector3(x, 4.0, 5.3), Vector3(2, 1, 0.4), Color("ffb23c"), 4.0)
	return r


## Bal-bal: a starved, ashen corpse-eater gliding on wide skin wings, ribs showing, a bald head with sunken
## yellow-green eyes and a tongue that hangs past its chest. Pale and ochre, so it never reads as the dark
## Manananggal.
static func balbal() -> Dictionary:
	var skin := Color("a8b49a")
	var bone := Color("e8e4d4")
	var wing := Color("8a6a3c")
	var tongue := Color("d8455f")
	var r := FolkloreModels._rig(7, 2.0, 10, 3.0)
	for leg in [r.leg_l, r.leg_r]:
		FolkloreModels._attach(r, leg, FolkloreModels._limb(r, leg, 2, 8, 2, skin, skin.darkened(0.25), 2, 0.15))
	var t := VoxelMesher.new()
	FolkloreModels._fill(t, Vector3i(-3, 0, -2), Vector3i(2, 10, 1), skin, 0.2, 61)
	for y in [4, 6, 8]:
		FolkloreModels._fill(t, Vector3i(-3, y, 2), Vector3i(2, y, 2), bone)   # ribs
	FolkloreModels._attach(r, r.body, t)
	for side in [-1, 1]:   # the wings ride the arm pivots: Zombie's flyer animation beats them
		var w := VoxelMesher.new()
		for i in 18:
			var back := -8 + absi(i % 6 - 3)   # a scalloped trailing edge
			_mirror(w, side, Vector3i(i, 0, back), Vector3i(i, 0, 1 - i / 6), wing.darkened(0.12 * (i % 2)))
			_mirror(w, side, Vector3i(i, 0, 2 - i / 6), Vector3i(i, 1, 3 - i / 6), skin)   # the arm bone along the front
		FolkloreModels._attach(r, r.arm_r if side > 0 else r.arm_l, w)
	var h := VoxelMesher.new()
	FolkloreModels._fill(h, Vector3i(-5, 0, -4), Vector3i(4, 8, 4), skin, 0.12, 62)
	FolkloreModels._fill(h, Vector3i(-4, 4, 5), Vector3i(-1, 6, 5), Color("1c1a14"))   # sunken sockets
	FolkloreModels._fill(h, Vector3i(0, 4, 5), Vector3i(3, 6, 5), Color("1c1a14"))
	FolkloreModels._fill(h, Vector3i(-3, 1, 5), Vector3i(2, 2, 5), Color("3a0d12"))    # mouth
	for x in [-3, 2]:
		h.add(Vector3i(x, 2, 6), bone)   # fangs
	FolkloreModels._fill(h, Vector3i(-1, -7, 6), Vector3i(0, 1, 6), tongue)           # the long tongue
	FolkloreModels._fill(h, Vector3i(-1, -9, 7), Vector3i(0, -8, 8), tongue)
	FolkloreModels._attach(r, r.head, h)
	for x in [-2.5, 1.5]:
		FolkloreModels._glow(r.head, Vector3(x, 5.5, 6.2), Vector3(1.6, 1.4, 0.4), Color("c6ff4a"), 4.0)
	return r


## The Bakunawa's head only (BakunawaShow draws the body). Built at twice the voxel count of the walkers so a 1.6
## scale head still reads from the night camera, which looks down: the tapering snout, the eyes on the brow, the
## horns and the whiskers carry the shape from above; the open mouth carries it from the front and sides.
const SERPENT := Color("1f6f86")
const SERPENT_DARK := Color("154a63")
const SERPENT_BELLY := Color("e9d9a0")
const SERPENT_GOLD := Color("ffd166")
const SERPENT_RED := Color("c43c4c")
const TOOTH := Color("f6f3e8")


static func bakunawa() -> Dictionary:
	var r := FolkloreModels._rig(0, 2.0, 6, 5.0)
	var h := VoxelMesher.new()
	_slab(h, 7, -3, 6, -13, -9, SERPENT)         # the neck end
	_slab(h, 9, -3, 7, -8, 1, SERPENT)           # the wide skull
	_slab(h, 7, -2, 5, 2, 7, SERPENT)            # the snout narrows in steps
	_slab(h, 5, -2, 3, 8, 15, SERPENT)
	_slab(h, 4, -2, 4, 16, 19, SERPENT)          # the nose bump
	for z in range(-12, 15, 4):                  # scale bands and a gold crest down the middle
		for x in range(-9, 9):
			for y in range(7, 2, -1):
				if h.has(Vector3i(x, y, z)):
					h.add(Vector3i(x, y, z), SERPENT_DARK)
					break
	for z in [-11, -7, -3]:
		FolkloreModels._fill(h, Vector3i(-1, 8, z), Vector3i(0, 10, z + 1), SERPENT_GOLD)
	for side in [-1, 1]:
		_mirror(h, side, Vector3i(3, 6, -3), Vector3i(8, 9, 3), SERPENT_DARK)      # brow ridges
		_mirror(h, side, Vector3i(2, 5, 18), Vector3i(3, 5, 19), SERPENT_RED)      # nostrils
		for i in 7:                                                                # whiskers flick out from the nose
			_mirror(h, side, Vector3i(5 + i, 1 + i / 3, 17 - i), Vector3i(5 + i, 1 + i / 3, 18 - i), SERPENT_GOLD)
	# The open mouth: a red palate, a dropped lower jaw with a tongue, and teeth top and bottom.
	_slab(h, 6, -3, -3, -3, 6, SERPENT_RED)
	_slab(h, 4, -3, -3, 7, 17, SERPENT_RED)
	_slab(h, 6, -10, -3, -8, -4, SERPENT_RED)    # the throat
	_slab(h, 6, -12, -10, -8, 4, SERPENT_BELLY)
	_slab(h, 4, -12, -10, 5, 23, SERPENT_BELLY)  # it juts past the nose, so the lower teeth show from above
	_slab(h, 2, -9, -9, -3, 20, SERPENT_RED)     # tongue
	for side in [-1, 1]:
		for z in range(-1, 16, 3):
			var top := 5 if z <= 6 else 3
			_mirror(h, side, Vector3i(top, -5, z), Vector3i(top, -4, z), TOOTH)
			var low := 5 if z <= 4 else 3
			_mirror(h, side, Vector3i(low, -9, z + 1), Vector3i(low, -7, z + 1), TOOTH)
		_mirror(h, side, Vector3i(2, -7, 17), Vector3i(3, -3, 19), TOOTH)          # the long fangs, upper
		_mirror(h, side, Vector3i(2, -9, 21), Vector3i(3, -5, 22), TOOTH)          # and lower
	FolkloreModels._attach(r, r.head, h)
	for side in [-1, 1]:   # fan fins on the arm pivots: Zombie's flyer animation beats them
		var fin := VoxelMesher.new()
		for i in 12:
			_mirror(fin, side, Vector3i(i, 0, -4 - i), Vector3i(i, 1, 4 - i / 2), SERPENT_GOLD if i % 4 == 0 else SERPENT_RED)
			_mirror(fin, side, Vector3i(i, 0, 5 - i / 2), Vector3i(i, 1, 6 - i / 2), SERPENT_GOLD)
		FolkloreModels._attach(r, r.arm_r if side > 0 else r.arm_l, fin)
	for x in [-6.0, 6.0]:
		FolkloreModels._glow(r.head, Vector3(x, 10.4, 1.0), Vector3(4, 1.2, 5), Color("7df9ff"), 3.0)   # eyes, seen from above
		FolkloreModels._glow(r.head, Vector3(x, 8.0, 4.2), Vector3(4, 3, 0.8), Color("7df9ff"), 3.0)    # and from the front
		FolkloreModels._glow(r.head, Vector3(x, 11.2, 1.0), Vector3(1.2, 0.6, 3), Color("1a0b10"), 0.0)  # slit pupils
		FolkloreModels._glow(r.head, Vector3(x, 8.0, 4.8), Vector3(1.2, 3, 0.6), Color("1a0b10"), 0.0)
		for i in 6:   # thin horns sweep out, up and back; unshaded, because lit gold turns brown under the eclipse
			FolkloreModels._glow(r.head, Vector3(x * (1.1 + 0.14 * i), 9.0 + i * 1.4, -6.0 - i * 1.3),
					Vector3.ONE * (2.4 - 0.25 * i), Color("c98a3c"), 0.0)
	return r


## One body segment, 1 m wide at scale 1 and facing +Z: round back, cream belly, a gold fin on top. BakunawaShow
## instances it along the head's path.
static func bakunawa_segment() -> ArrayMesh:
	var m := VoxelMesher.new()
	for y in range(-7, 7):
		var half := int(round(sqrt(maxf(0.0, 49.0 - pow(y + 0.5, 2.0))))) + 1
		for x in range(-half, half):
			for z in range(-10, 10):
				var col := SERPENT_BELLY if y < -3 else SERPENT
				if y >= -3 and (z + absi(x) / 2 + 20) % 7 == 0:
					col = SERPENT_DARK                       # scale rows
				m.add(Vector3i(x, y, z), col)
	for z in range(-6, 6):
		FolkloreModels._fill(m, Vector3i(-1, 7, z), Vector3i(0, 7 + (z + 6) / 2, z), SERPENT_GOLD)   # swept dorsal fin
	return m.build_chunks(1.0 / 16.0, VoxelMesher.ONE_MESH)[0]


## The tail fluke, same scale as a segment: it widens away from the body (-Z).
static func bakunawa_tail() -> ArrayMesh:
	var m := VoxelMesher.new()
	for i in 14:
		var half := 3 + i
		var notch := maxi(0, i - 8) * 2
		for side in [-1, 1]:
			_mirror(m, side, Vector3i(notch, -1, -i), Vector3i(half, 1, -i), SERPENT_GOLD if i > 10 else SERPENT_RED)
	return m.build_chunks(1.0 / 16.0, VoxelMesher.ONE_MESH)[0]


## A kaldero on its stump, feet at y 0: a round aluminium belly, a wide rim around the dark inside, a handle each
## side and a wooden ladle sticking out, so it reads as a cooking pot from the night camera above it.
static func bakunawa_pot() -> ArrayMesh:
	var m := VoxelMesher.new()
	for y in 5:
		_disc(m, y, 4.6, 0.0, Color("6b4a2f").darkened(0.12 * (y % 2)))
	var belly := [4.6, 6.0, 6.6, 6.8, 6.6, 6.0, 5.4]
	for i in belly.size():
		_disc(m, 5 + i, belly[i], 0.0, Color("5c6573") if i < 2 else Color("aeb8c6"))   # sooty bottom
	_disc(m, 12, 6.6, 4.8, Color("e4ebf3"))      # the rim
	_disc(m, 11, 4.8, 0.0, Color("2a2430"))      # inside
	for side in [-1, 1]:
		_mirror(m, side, Vector3i(6, 9, -3), Vector3i(9, 10, -2), Color("e4ebf3"))
		_mirror(m, side, Vector3i(6, 9, 1), Vector3i(9, 10, 2), Color("e4ebf3"))
		_mirror(m, side, Vector3i(8, 9, -1), Vector3i(9, 10, 0), Color("e4ebf3"))
	for i in 9:                                  # the ladle leans out over the rim
		FolkloreModels._fill(m, Vector3i(i - 1, 11 + i, i / 2), Vector3i(i, 12 + i, i / 2 + 1), Color("c8873f"))
	return m.build_chunks(0.07, VoxelMesher.ONE_MESH)[0]


## One layer of voxels between two radii, centred on the corner shared by the four middle voxels.
static func _disc(m: VoxelMesher, y: int, outer: float, inner: float, c: Color) -> void:
	for x in range(-8, 8):
		for z in range(-8, 8):
			var d := Vector2(x + 0.5, z + 0.5).length()
			if d <= outer and d >= inner:
				m.add(Vector3i(x, y, z), c)


## A box `half` voxels to each side of the middle with its four long edges cut, so the head reads round.
static func _slab(m: VoxelMesher, half: int, y0: int, y1: int, z0: int, z1: int, c: Color) -> void:
	for x in range(-half, half):
		for y in range(y0, y1 + 1):
			if (x == -half or x == half - 1) and (y == y0 or y == y1) and y1 > y0:
				continue
			for z in range(z0, z1 + 1):
				m.add(Vector3i(x, y, z), c)


## A box given for the right side, mirrored to the left for side -1 (x 0 mirrors to -1: the middle is between them).
static func _mirror(m: VoxelMesher, side: int, a: Vector3i, b: Vector3i, c: Color) -> void:
	if side < 0:
		FolkloreModels._fill(m, Vector3i(-b.x - 1, a.y, a.z), Vector3i(-a.x - 1, b.y, b.z), c)
	else:
		FolkloreModels._fill(m, a, b, c)
