class_name PlushModels
extends RefCounted
## The ten Merienda Friends as voxels. Every model sits on y = 0, faces +Z, is centred on x and z, and its mesh is
## exactly 1 m tall (PlushToy scales it), in one draw call.
##
## Plush rule: a big round head, a tiny body, low wide-set dot eyes with a shine, pink cheeks. The dessert is on top
## or on the back so each friend has its own outline. Colours come from PlushRules / the design table.

const EYE := Color("2b1d2e")
const WHITE := Color("fffdf8")
const CHEEK := Color("ff9cc2")
const NOSE := Color("4a2a38")

static var _meshes := {}
static var _size := {}   # id -> metres per voxel


## One mesh per friend, 1 m tall, feet on y = 0. An id nobody knows gives Keso.
static func mesh(id: String) -> ArrayMesh:
	var key := _key(id)
	if not _meshes.has(key):
		var m := voxels(key)
		var h := _height(m)
		_size[key] = 1.0 / h
		_meshes[key] = m.build_chunks(1.0 / h, VoxelMesher.ONE_MESH)[0]
	return _meshes[key]


## Where the mesh must sit so its middle is over the toy's origin (voxel faces start at their index, not their centre).
static func offset(id: String) -> Vector3:
	mesh(id)
	var s: float = _size[_key(id)]
	return Vector3(-0.5 * s, 0.0, -0.5 * s)


## The mesh's box in the toy's own space (offset included), 1 m tall: what a camera has to frame.
static func bounds(id: String) -> AABB:
	var box := mesh(id).get_aabb()
	box.position += offset(id)
	return box


## A fresh mesher, lowest y already 0 and the middle of x and z on 0.
static func voxels(id: String) -> VoxelMesher:
	var m := VoxelMesher.new()
	match _key(id):
		"panpan": _panpan(m)
		"pali": _pali(m)
		"bibi": _bibi(m)
		"ubi": _ubi(m)
		"sago": _sago(m)
		"ronron": _ronron(m)
		"halo": _halo(m)
		"kutsi": _kutsi(m)
		"flan": _flan(m)
		_: _keso(m)
	return _finish(m)


static func _key(id: String) -> String:
	return id if PlushRules.FRIENDS.has(id) else "keso"


static func _height(m: VoxelMesher) -> int:
	var top := 0
	for c: Vector3i in m.voxels():
		top = maxi(top, c.y)
	return top + 1


# ------------------------------------------------------------------ the ten

static func _keso(m: VoxelMesher) -> void:
	var wool := Color("fff0cf")                                                   # warm, so the cool preview light keeps it cream
	var cheese := Color("ffe07a")
	var ear := Color("e8b98a")
	_base(m, wool, wool, ear.lightened(0.12))
	for p: Vector3 in [Vector3(4.8, 18.4, 3.0), Vector3(6.8, 15.5, 0.0), Vector3(5.0, 16.5, -5.0)]:
		_blob(m, p, Vector3(2.8, 2.8, 2.7), wool.lightened(0.0), 2.2, true)
	_blob(m, Vector3(0, 18.5, -4.5), Vector3(2.8, 2.8, 2.7), wool, 2.2)
	_blob(m, Vector3(0, 15.0, -7.0), Vector3(2.8, 2.8, 2.7), wool, 2.2)
	_blob(m, Vector3(7.6, 14.0, 1.0), Vector3(1.5, 2.2, 2.0), ear, 2.4, true)   # droopy ears
	_blob(m, Vector3(8.7, 12.0, 1.0), Vector3(1.6, 1.9, 1.8), ear, 2.4, true)
	_box(m, Vector3i(-3, 20, -2), Vector3i(2, 20, 2), cheese)                    # the cheese slab, a little crooked
	_box(m, Vector3i(-2, 21, -1), Vector3i(0, 21, 1), cheese.lightened(0.2))
	for hole: Vector3i in [Vector3i(-1, 20, 2), Vector3i(1, 20, 2), Vector3i(2, 20, 0), Vector3i(-3, 20, 0)]:   # the holes
		m.add(hole, Color("e9b84c"))
	_mask(m, Vector2(0, 10.6), Vector2(5.8, 4.4), Color("fbe6d0"))
	_muzzle(m, 9.6, Color("fff0de"), 2.6, 1.8, 1.2)
	_face(m, 4, 11, 3, "u")


static func _panpan(m: VoxelMesher) -> void:
	var jelly := Color("8fd694")
	var deep := Color("5fb56b")
	var cream := Color("fffdf2")
	_base(m, deep, jelly, deep, 4.0)
	_blob(m, Vector3(0, 4.5, 2.0), Vector3(3.8, 3.4, 3.2), cream)                 # tummy
	_blob(m, Vector3(4.0, 19.5, 3.5), Vector3(2.7, 2.6, 2.6), jelly, 2.4, true)   # the eye bumps
	_dust(m, 16, 3, -5, 5, -5, 5, cream, 9, false)                                # buko flecks
	_face(m, 4, 18, 3, "wide")
	_cheeks(m, 6, 14)
	_blob(m, Vector3(5.8, 1.2, 6.0), Vector3(1.4, 1.0, 1.2), deep.lightened(0.15), 2.4, true)   # webbed toes


static func _pali(m: VoxelMesher) -> void:
	var rice := Color("fff0d6")
	var fin := Color("eac99a")                                                    # toasted flippers
	var sesame := Color("6b4423")
	_blob(m, Vector3(0, 7, 0), Vector3(8.5, 7, 8.5), rice)                        # one soft loaf
	_blob(m, Vector3(0, 13, -0.5), Vector3(5.6, 2.6, 5.4), WHITE)                 # coconut on top
	_blob(m, Vector3(8.6, 4.2, 2.0), Vector3(2.2, 1.8, 4.2), fin, 2.4, true)      # big flippers, flat on the floor
	_blob(m, Vector3(3.0, 11.5, -9.5), Vector3(1.8, 3.2, 1.2), fin, 2.4, true)    # tail fins, up
	_blob(m, Vector3(3.8, 14.0, -10.0), Vector3(1.4, 1.6, 1.0), fin.lightened(0.1), 2.4, true)
	_dust(m, 26, 7, -6, 6, -6, 6, sesame, 12, false)                              # sesame dots you can see
	_dust(m, 14, 8, -8, 8, -8, 4, sesame, 3, false)
	_muzzle(m, 5.6, WHITE, 3.8, 2.4, 1.8)                                         # a white seal muzzle
	_face(m, 4, 7, 3, "w")
	_paint(m, [Vector2i(-1, 6), Vector2i(0, 6), Vector2i(1, 6)], NOSE)             # a seal's nose
	_cheeks(m, 6, 5)
	_whiskers(m, 6)


static func _bibi(m: VoxelMesher) -> void:
	var shell := Color("f2c14e")
	var scorch := Color("a8652e")
	var leaf := Color("5c9e52")
	var skin := Color("7fc06f")
	_blob(m, Vector3(0, 4, 0), Vector3(7.5, 4, 8), skin)
	for p: Vector3 in [Vector3(6.2, 1.6, 4.8), Vector3(6.2, 1.6, -6.0)]:
		_blob(m, p, Vector3(2.5, 2.0, 2.5), skin.darkened(0.06), 2.4, true)
	_blob(m, Vector3(0, 3.5, -9.5), Vector3(1.4, 1.4, 1.6), skin)                 # a stub tail
	_blob(m, Vector3(0, 8.5, -2.0), Vector3(9.5, 7.5, 8.5), shell)                # the dome
	for c: Vector3i in m.voxels().keys():                                         # the banana-leaf rim
		if c.y >= 4 and c.y <= 5 and m.voxels()[c] == shell:
			m.add(c, leaf)
	_dust(m, 11, 21, -8, 8, -9, 5, scorch, 7, false, 2)                           # scorched spots
	_dust(m, 5, 22, -3, 3, -3, 2, Color("fffdf2"), 15, false, 2)                  # the cheese patch
	_blob(m, Vector3(0, 9.5, 8.0), Vector3(5.8, 5.2, 5.2), skin)                  # the head
	_muzzle(m, 8.0, skin.lightened(0.18), 2.6, 1.8, 1.0)
	_face(m, 3, 9, 2, "u")
	_cheeks(m, 5, 7)


static func _ubi(m: VoxelMesher) -> void:
	var ube := Color("8e5bd0")
	var head := Color("9764d8")
	var swirl := Color("b98cf0")
	var cream := Color("fff4d6")
	_base(m, ube, head, ube)
	_blob(m, Vector3(0, 4.5, 2.0), Vector3(3.6, 3.4, 3.0), cream)                 # tummy
	_blob(m, Vector3(3.5, 22.5, 0.0), Vector3(1.9, 5.0, 1.6), head)               # the left ear, tall...
	_blob(m, Vector3(-3.5, 21.0, 0.0), Vector3(1.9, 3.4, 1.6), head)              # ...and the other, folded over
	_blob(m, Vector3(-4.6, 24.5, 0.0), Vector3(1.8, 2.4, 1.5), head)
	_blob(m, Vector3(-6.4, 25.4, 0.0), Vector3(1.9, 1.7, 1.5), head)
	_mask(m, Vector2(3.5, 21.5), Vector2(0.9, 3.4), swirl.lerp(cream, 0.4))       # inner ear
	for i in 14:                                                                  # a swirl of halaya on top
		var a := float(i) * 0.55
		_blob(m, Vector3(cos(a) * (1.0 + a * 0.5), 19.4 + float(i) * 0.12, 1.0 + sin(a) * (1.0 + a * 0.5)), Vector3(1.3, 1.1, 1.3), swirl, 2.0)
	_muzzle(m, 9.6, cream, 3.0, 2.0, 1.5)
	_face(m, 4, 11, 3, "bunny")
	_cheeks(m, 6, 10)


static func _sago(m: VoxelMesher) -> void:
	var tofu := Color("f7d9ae")
	var cup := Color("fffdf8")
	var syrup := Color("b5651d")
	var pearl := Color("3b2416")
	for y in 10:                                                                  # the cup: wider at the rim
		var rad := lerpf(6.2, 7.8, float(y) / 9.0)
		for x in range(-8, 9):
			for z in range(-8, 9):
				if float(x * x + z * z) <= rad * rad:
					m.add(Vector3i(x, y, z), cup if y > 0 else cup.darkened(0.08))
	for c: Vector3i in m.voxels().keys():                                         # the syrup band, dripping at the front
		var low := 5 if (c.z > 3 and absi(c.x) % 3 == 0) else 7
		if c.y >= low and c.y <= 9:
			m.add(c, syrup)
	for p: Vector3 in [Vector3(-3.5, 10.5, -5.2), Vector3(0, 10.5, -6.2), Vector3(3.5, 10.5, -5.2), Vector3(6.2, 10.5, -2.0), Vector3(-6.2, 10.5, -2.0), Vector3(5.8, 10.5, 3.0), Vector3(-5.8, 10.5, 3.0)]:
		_blob(m, p, Vector3(1.4, 1.2, 1.4), pearl, 2.0)
	_blob(m, Vector3(0, 15.5, 0.5), Vector3(7.4, 6.2, 6.4), tofu)                 # the kitten
	_ear(m, 5.4, 20, 5, 5.6, 1.0, -1, 3, tofu, Color("ffb3c4"))
	_blob(m, Vector3(4.6, 11.0, 5.8), Vector3(2.0, 1.5, 1.7), tofu.lightened(0.05), 2.4, true)   # paws on the rim
	_muzzle(m, 11.3, Color("fffaf0"), 2.4, 1.6, 1.2)
	_face(m, 4, 13, 3, "w")
	_cheeks(m, 6, 12)
	_whiskers(m, 12)


static func _ronron(m: VoxelMesher) -> void:
	var fur := Color("e8973a")
	var stripe := Color("b35c1e")
	var cream := Color("fff0d0")
	_base(m, fur, fur, stripe.lightened(0.1))
	_blob(m, Vector3(0, 4.5, 2.2), Vector3(3.4, 3.4, 3.0), cream)                 # belly
	var tail := [Vector3(6.5, 2.5, -5.5), Vector3(9.0, 5.0, -7.5), Vector3(9.8, 9.0, -8.0), Vector3(8.6, 13.0, -7.5), Vector3(6.6, 16.0, -6.4)]
	for i in tail.size():
		var r := 3.0 + (0.3 if i in [2, 3] else 0.0)
		_blob(m, tail[i], Vector3(r, r, r), cream if i == tail.size() - 1 else fur, 2.2)
	_stripe(m, Vector3i(-8, 0, -10), Vector3i(14, 9, 8), fur, stripe, 4)
	_stripe(m, Vector3i(4, 1, -12), Vector3i(14, 18, -3), fur, stripe, 4)
	_ear(m, 5.2, 19, 7, 5.0, 1.0, -1, 3, fur, Color("ffd6a5"))
	_ear_tips(m, 5.2, 19, 7, 2, stripe)
	_blob(m, Vector3(7.0, 10.5, 3.0), Vector3(2.4, 2.2, 3.0), cream, 2.4, true)   # cheek fluff
	_muzzle(m, 9.8, cream, 2.8, 2.0, 2.2)
	_face(m, 4, 12, 3, "fox")
	_cheeks(m, 6, 10)


static func _halo(m: VoxelMesher) -> void:
	var blue := Color("7fb7e8")
	var wing := Color("6aa2d6")
	var purple := Color("8e5bd0")
	var cherry := Color("ff5a6e")
	var orange := Color("ffb347")
	_base(m, blue, blue, orange)
	_blob(m, Vector3(0, 4.5, 3.2), Vector3(3.8, 4.0, 2.8), WHITE)                 # belly
	_blob(m, Vector3(6.6, 5.6, 1.5), Vector3(1.6, 3.4, 2.2), wing, 2.4, true)     # flippers
	_blob(m, Vector3(0, 20.0, 0.5), Vector3(4.8, 2.4, 4.8), WHITE)                # the ice swirl
	_blob(m, Vector3(0, 22.4, 0.5), Vector3(3.8, 2.0, 3.8), purple)
	_blob(m, Vector3(0, 24.6, 0.5), Vector3(2.5, 1.8, 2.5), WHITE)
	_blob(m, Vector3(0, 26.6, 0.5), Vector3(1.4, 1.4, 1.4), cherry, 2.0)
	for p: Vector3i in [Vector3i(3, 20, 5), Vector3i(-2, 22, 4), Vector3i(1, 24, 3)]:
		m.add(p, Color("ffd166"))
	_mask(m, Vector2(2.6, 12.4), Vector2(3.4, 3.4), WHITE)                        # the white face mask, a heart
	_mask(m, Vector2(-2.6, 12.4), Vector2(3.4, 3.4), WHITE)
	_mask(m, Vector2(0, 10.0), Vector2(3.0, 2.6), WHITE)
	_beak(m, 10.0, orange)
	_face(m, 3, 12, 3, "none")
	_cheeks(m, 5, 10)


static func _kutsi(m: VoxelMesher) -> void:
	var brown := Color("cf8a45")                                                  # warm caramel
	var snout := Color("ecc08a")
	var ear := Color("8a4b22")
	_blob(m, Vector3(0, 5, -1), Vector3(6.4, 5, 6.2), brown)                      # a loaf of a body
	for p: Vector3 in [Vector3(4.4, 1.6, 3.6), Vector3(5.2, 5.5, 3.0)]:
		_blob(m, p, Vector3(2.2, 2.0, 2.4), brown.darkened(0.06), 2.4, true)
	_blob(m, Vector3(0, 12, 2), Vector3(7.6, 5.2, 7.8), brown, 3.6)               # the wide, low, blunt head
	_blob(m, Vector3(5.2, 17.4, -0.5), Vector3(2.2, 2.2, 1.7), ear, 2.2, true)    # round ears that stand up out of the fur
	_blob(m, Vector3(5.2, 17.2, 0.6), Vector3(1.2, 1.3, 0.9), Color("f2b4a0"), 2.2, true)   # the pink inside
	_dust(m, 6, 5, -4, 4, -4, 6, Color("fff0cf"), 0, true)                        # a little coconut snow
	_face(m, 4, 12, 2, "none")                                                    # sleepy eyes
	_muzzle(m, 9.4, snout, 4.2, 2.5, 2.4)                                         # the blunt, lighter snout
	_paint(m, [Vector2i(-2, 10), Vector2i(2, 10), Vector2i(-1, 8), Vector2i(0, 8), Vector2i(1, 8)], NOSE)   # nostrils and a mouth
	_cheeks(m, 6, 10)


static func _flan(m: VoxelMesher) -> void:
	var custard := Color("ffd98a")
	var caramel := Color("b5651d")
	var tip := Color("7a3d12")
	var silver := Color("c9ced6")
	_disc(m, 0, 9.0, silver)                                                      # the plate, with a rim
	for x in range(-10, 11):
		for z in range(-10, 11):
			var r := sqrt(float(x * x + z * z))
			if r > 8.0 and r <= 9.0:
				m.add(Vector3i(x, 1, z), silver.lightened(0.2))
	for y in range(1, 7):                                                         # the fluted flan, low: the head is the star
		for x in range(-9, 10):
			for z in range(-9, 10):
				var ang := atan2(float(z), float(x))
				var wave := cos(8.0 * ang)
				if sqrt(float(x * x + z * z)) <= 7.0 + 0.7 * wave:
					m.add(Vector3i(x, y, z), custard if wave > -0.2 else custard.darkened(0.07))
	_blob(m, Vector3(0, 12.5, 0.5), Vector3(8.2, 7.2, 7.4), custard)                # the head
	for c: Vector3i in m.voxels().keys():                                         # caramel glaze on the top of the head
		if c.y >= 17 and c.y <= 21:
			m.add(c, caramel.lerp(custard, 0.08 * float((c.x + c.z + 20) % 3)))
	var drips := {-6: 1, -3: 3, 0: 2, 3: 4, 6: 1}   # uneven, from y 16 down
	for x: int in drips:
		var cells: Array[Vector2i] = []
		for k in int(drips[x]):
			cells.append(Vector2i(x, 16 - k))
		_paint(m, cells, caramel)
	_ear(m, 5.4, 18, 7, 7.0, 2.0, -1, 3, custard, custard.lightened(0.12))        # upright triangles, not antlers
	_ear_tips(m, 5.4, 18, 7, 2, tip)
	_blob(m, Vector3(0, 5.0, -8.4), Vector3(1.6, 2.6, 1.6), custard)              # a wagging tail with a caramel tip
	_blob(m, Vector3(0, 8.4, -9.0), Vector3(1.5, 1.7, 1.4), caramel)
	_blob(m, Vector3(4.8, 3.2, 6.4), Vector3(2.2, 2.0, 1.9), custard.lightened(0.08), 2.4, true)   # paws on the plate
	_collar(m, 6, 7.4, Color("e0334c"))
	m.add(Vector3i(0, 4, 8), Color("ffd166"))                                     # the tag
	m.add(Vector3i(0, 5, 8), Color("ffd166"))
	_muzzle(m, 9.0, Color("ffe7aa"), 3.4, 2.3, 1.2)
	_face(m, 4, 10, 3, "none")
	_cheeks(m, 6, 9)
	var heart: Array[Vector2i] = [Vector2i(-2, 11), Vector2i(-1, 11), Vector2i(1, 11), Vector2i(2, 11)]   # two bumps...
	for x in range(-2, 3):
		heart.append(Vector2i(x, 10))                                              # ...a five-wide row...
	heart.append_array([Vector2i(-1, 9), Vector2i(0, 9), Vector2i(1, 9), Vector2i(0, 8)])   # ...and a point
	_paint(m, heart, Color("d8354f"))                                             # the heart nose


# ------------------------------------------------------------------ building blocks

## The plush body every friend starts from: a tiny seated body, feet forward, little arms, a big round head.
static func _base(m: VoxelMesher, body: Color, head: Color, limb: Color, head_e := 2.4) -> void:
	_blob(m, Vector3(0, 5, 0), Vector3(5, 5, 4.5), body)
	_blob(m, Vector3(0, 13, 1), Vector3(7.5, 6.5, 6.5), head, head_e)
	_blob(m, Vector3(3.5, 1.5, 4.5), Vector3(2, 2, 2), limb, 2.4, true)
	_blob(m, Vector3(5.5, 6, 2), Vector3(1.8, 2.6, 1.8), limb, 2.4, true)


## A rounded box (superellipsoid of exponent `e`; 2 is a ball) centred on `c`, `mirror`ed onto -x as well.
static func _blob(m: VoxelMesher, c: Vector3, r: Vector3, col: Color, e := 2.4, mirror := false) -> void:
	for ix in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
		for iy in range(floori(c.y - r.y), ceili(c.y + r.y) + 1):
			for iz in range(floori(c.z - r.z), ceili(c.z + r.z) + 1):
				var d := pow(absf((float(ix) - c.x) / r.x), e) + pow(absf((float(iy) - c.y) / r.y), e) + pow(absf((float(iz) - c.z) / r.z), e)
				if d <= 1.0:
					m.add(Vector3i(ix, iy, iz), col)
					if mirror:
						m.add(Vector3i(-ix, iy, iz), col)


static func _box(m: VoxelMesher, a: Vector3i, b: Vector3i, col: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), col)


static func _disc(m: VoxelMesher, y: int, rad: float, col: Color) -> void:
	for x in range(-ceili(rad), ceili(rad) + 1):
		for z in range(-ceili(rad), ceili(rad) + 1):
			if float(x * x + z * z) <= rad * rad:
				m.add(Vector3i(x, y, z), col)


## A ring of voxels (a collar) round the middle, `rad` out, one voxel thick, at heights y and y + 1.
static func _collar(m: VoxelMesher, y: int, rad: float, col: Color) -> void:
	for x in range(-ceili(rad) - 1, ceili(rad) + 2):
		for z in range(-ceili(rad) - 1, ceili(rad) + 2):
			var d := sqrt(float(x * x + z * z))
			if d <= rad and d > rad - 1.2:
				m.add(Vector3i(x, y, z), col)
				m.add(Vector3i(x, y + 1, z), col)


## An upright triangle: `h` slices from y0, `w0` wide at the foot to `w1` at the tip, `depth` thick from z0; both sides.
static func _ear(m: VoxelMesher, cx: float, y0: int, h: int, w0: float, w1: float, z0: int, depth: int, col: Color, inner: Color) -> void:
	for i in h:
		var w := lerpf(w0, w1, float(i) / maxf(1.0, float(h - 1)))
		var x0 := roundi(cx - w * 0.5)
		var x1 := x0 + maxi(1, roundi(w)) - 1
		for x in range(x0, x1 + 1):
			for z in range(z0, z0 + depth):
				var inside := z == z0 + depth - 1 and x > x0 and x < x1
				var c := inner if inside else col
				m.add(Vector3i(x, y0 + i, z), c)
				m.add(Vector3i(-x, y0 + i, z), c)


## Recolour the last `n` slices of an `_ear` (the tips).
static func _ear_tips(m: VoxelMesher, cx: float, y0: int, h: int, n: int, col: Color) -> void:
	for c: Vector3i in m.voxels().keys():
		if c.y >= y0 + h - n and c.y < y0 + h and absf(float(absi(c.x)) - cx) <= 3.0 and c.z <= 2:
			m.add(c, col)


## Recolour the voxel in front at each cell (x, y): the one with the largest z, so a face never floats.
static func _paint(m: VoxelMesher, cells: Array, col: Color) -> void:
	var front := _front_map(m)
	for cell: Vector2i in cells:
		if front.has(cell):
			m.add(Vector3i(cell.x, cell.y, front[cell]), col)


static func _front_map(m: VoxelMesher) -> Dictionary:
	var front := {}
	for c: Vector3i in m.voxels():
		var k := Vector2i(c.x, c.y)
		if not front.has(k) or int(front[k]) < c.z:
			front[k] = c.z
	return front


## The z of the frontmost voxel at (x, y); -64 when there is none.
static func _front(m: VoxelMesher, x: int, y: int) -> int:
	return int(_front_map(m).get(Vector2i(x, y), -64))


## Paint an ellipse of the front (a face patch, a mask) in `col`.
static func _mask(m: VoxelMesher, c: Vector2, r: Vector2, col: Color) -> void:
	var cells: Array[Vector2i] = []
	for x in range(floori(c.x - r.x), ceili(c.x + r.x) + 1):
		for y in range(floori(c.y - r.y), ceili(c.y + r.y) + 1):
			if pow((float(x) - c.x) / r.x, 2.0) + pow((float(y) - c.y) / r.y, 2.0) <= 1.0:
				cells.append(Vector2i(x, y))
	_paint(m, cells, col)


## A small snout in front of the face at height y, so the nose has something to sit on.
static func _muzzle(m: VoxelMesher, y: float, col: Color, rx: float, ry: float, rz: float) -> void:
	var z := _front(m, 0, roundi(y))
	if z > -64:
		_blob(m, Vector3(0, y, float(z) - rz + 1.2), Vector3(rx, ry, rz), col, 2.2)


## Eyes (2 wide, `h` tall, from inner column `dx` at height `y`, with a shine in the top inner corner), and the mouth.
static func _face(m: VoxelMesher, dx: int, y: int, h: int, style: String) -> void:
	var cells: Array[Vector2i] = []
	for side: int in [-1, 1]:
		for i in 2:
			for j in h:
				cells.append(Vector2i(side * (dx + i), y + j))
	_paint(m, cells, EYE)
	if h >= 2:
		_paint(m, [Vector2i(-dx, y + h - 1), Vector2i(dx, y + h - 1)], WHITE)
	match style:
		"u":      # a small smile under a dot nose
			_paint(m, [Vector2i(0, y - 2)], NOSE)
			_paint(m, [Vector2i(-1, y - 3), Vector2i(1, y - 3), Vector2i(0, y - 4)], NOSE)
		"w":      # a cat's mouth
			_paint(m, [Vector2i(0, y - 2)], NOSE)
			_paint(m, [Vector2i(-1, y - 3), Vector2i(1, y - 3)], NOSE)
		"wide":   # a wide frog grin
			var line: Array[Vector2i] = []
			for x in range(-4, 5):
				line.append(Vector2i(x, y - 8 if absi(x) < 3 else y - 7))
			_paint(m, line, NOSE)
		"bunny":
			_paint(m, [Vector2i(0, y - 2), Vector2i(-1, y - 3), Vector2i(1, y - 3)], Color("d8708e"))
			_paint(m, [Vector2i(0, y - 4)], WHITE)
		"fox":
			_paint(m, [Vector2i(0, y - 2)], NOSE)
			_paint(m, [Vector2i(-1, y - 3), Vector2i(1, y - 3)], NOSE)


static func _cheeks(m: VoxelMesher, dx: int, y: int) -> void:
	var cells: Array[Vector2i] = []
	for side: int in [-1, 1]:
		for i in 2:
			cells.append(Vector2i(side * (dx + i), y))
	_paint(m, cells, CHEEK)


static func _whiskers(m: VoxelMesher, y: int) -> void:
	var cells: Array[Vector2i] = []
	for side: int in [-1, 1]:
		for k in 2:
			cells.append(Vector2i(side * (8 + k), y - 1))
	_paint(m, cells, NOSE.lightened(0.15))


static func _beak(m: VoxelMesher, y: float, col: Color) -> void:
	var z := _front(m, 0, roundi(y))
	_blob(m, Vector3(0, y, float(z) - 0.2), Vector3(1.9, 1.2, 1.5), col, 2.0)


## Recolour `n` top voxels in an x/z box (the highest one at each place). With `above`, add a flake on top instead.
static func _dust(m: VoxelMesher, n: int, seed_value: int, x0: int, x1: int, z0: int, z1: int, col: Color, y_min: int, above: bool, size := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var top := {}
	for c: Vector3i in m.voxels():
		var k := Vector2i(c.x, c.z)
		if not top.has(k) or int(top[k]) < c.y:
			top[k] = c.y
	for i in n:
		var x := rng.randi_range(x0, x1)
		var z := rng.randi_range(z0, z1)
		for dx in size:
			for dz in size:
				var k := Vector2i(x + dx, z + dz)
				if top.has(k) and int(top[k]) >= y_min:
					m.add(Vector3i(k.x, int(top[k]) + (1 if above else 0), k.y), col)


## Diagonal bands: inside the box, every `period`th diagonal of voxels that still have colour `base` takes `col`.
static func _stripe(m: VoxelMesher, a: Vector3i, b: Vector3i, base: Color, col: Color, period: int) -> void:
	for c: Vector3i in m.voxels().keys():
		if c.x >= a.x and c.x <= b.x and c.y >= a.y and c.y <= b.y and c.z >= a.z and c.z <= b.z \
				and posmod(c.x + c.y, period) == 0 and m.voxels()[c] == base:
			m.add(c, col)


## Shade (8% lighter on top, 8% darker underneath), then stand on y = 0 and centre on x and z.
static func _finish(m: VoxelMesher) -> VoxelMesher:
	var lo := Vector3i(1000, 1000, 1000)
	var hi := Vector3i(-1000, -1000, -1000)
	for c: Vector3i in m.voxels():
		lo = Vector3i(mini(lo.x, c.x), mini(lo.y, c.y), mini(lo.z, c.z))
		hi = Vector3i(maxi(hi.x, c.x), maxi(hi.y, c.y), maxi(hi.z, c.z))
	var shift := Vector3i(-roundi(float(lo.x + hi.x) * 0.5), -lo.y, -roundi(float(lo.z + hi.z) * 0.5))
	var out := VoxelMesher.new()
	var span := float(maxi(1, hi.y - lo.y))
	for c: Vector3i in m.voxels():
		var col: Color = m.voxels()[c]
		var f := lerpf(0.92, 1.08, float(c.y - lo.y) / span)
		out.add(c + shift, Color(minf(col.r * f, 1.0), minf(col.g * f, 1.0), minf(col.b * f, 1.0), 1.0))
	return out
