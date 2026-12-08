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


## The Bakunawa's head only (BakunawaShow draws the body as a ribbon of boxes). Built at twice the voxel count of
## the walkers so a 1.6 scale head still reads from the night camera.
static func bakunawa() -> Dictionary:
	var sea := Color("1f5f7a")
	var jaw := Color("2f86a8")
	var gold := Color("ffd166")
	var r := FolkloreModels._rig(0, 2.0, 6, 5.0)
	var h := VoxelMesher.new()
	FolkloreModels._fill(h, Vector3i(-10, -6, -16), Vector3i(9, 8, 12), sea, 0.2, 51)        # skull and snout
	FolkloreModels._fill(h, Vector3i(-8, -12, -2), Vector3i(7, -7, 14), jaw, 0.15, 52)       # the lighter jaw
	for x in range(-7, 8, 3):
		h.add(Vector3i(x, -6, 13), Color("f2efe6"))   # fangs along the jaw's front
		h.add(Vector3i(x, -7, 13), Color("f2efe6"))
	for side in [-1, 1]:
		var x0 := -12 if side < 0 else 10
		FolkloreModels._fill(h, Vector3i(x0, -3, -6), Vector3i(x0 + 1, 5, 1), Color("c43c4c"), 0.2, 53)   # red gill frills
		var hx := -8 if side < 0 else 6
		FolkloreModels._fill(h, Vector3i(hx, 9, -10), Vector3i(hx + 2, 18, -8), gold)                    # horns sweep up
		FolkloreModels._fill(h, Vector3i(hx, 15, -14), Vector3i(hx + 2, 20, -11), gold)                  # and back
	FolkloreModels._attach(r, r.head, h)
	for side in [-1, 1]:   # fins on the arm pivots: Zombie's flyer animation beats them
		var fin := VoxelMesher.new()
		var x0 := 0 if side > 0 else -10
		FolkloreModels._fill(fin, Vector3i(x0, -2, -8), Vector3i(x0 + 10, 2, 6), gold, 0.1, 54)
		FolkloreModels._attach(r, r.arm_r if side > 0 else r.arm_l, fin)
	FolkloreModels._glow(r.head, Vector3(-6.0, 3.0, 12.4), Vector3(3, 3, 0.8), Color("7df9ff"), 5.0)
	FolkloreModels._glow(r.head, Vector3(5.0, 3.0, 12.4), Vector3(3, 3, 0.8), Color("7df9ff"), 5.0)
	return r
