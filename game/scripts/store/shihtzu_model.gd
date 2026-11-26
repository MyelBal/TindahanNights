class_name ShihTzuModel
extends RefCounted
## Queenchie and Queenie, the couple's real shih tzus, as fine voxel models (3.125 cm voxels). Built from
## rounded volumes with fur-colored variation, so the coat reads fluffy rather than blocky.
## Queenchie: puffy golden-ginger fur ball, reddish top-knot with the red heart headband, hanging brown
## ears, cream muzzle with whiskers fanning out, black button nose, round shiny eyes, tongue out, red
## harness, plume tail over the back. Queenie: long black coat with brown-tinged tips, silver muzzle and
## chin, brown ear tips, small tongue. Faces +Z. Returns [body Node3D, tail Node3D].

const VS := 0.03125

const COATS := {
	"queenchie": {"fur": Color("d29a55"), "fur2": Color("e7b877"), "deep": Color("a8642e"), "ears": Color("9a5528"),
		"muzzle": Color("f6ead2"), "harness": Color("d8352f"), "headband": true},
	"queenie": {"fur": Color("1f1b1f"), "fur2": Color("2e2729"), "deep": Color("4a3a30"), "ears": Color("4a3628"),
		"muzzle": Color("a6a5ab"), "harness": Color("c8e04a"), "headband": false},
}


## The coat colors with a salon skin applied (PetRules.COAT_SKINS): only the fur, tips and ears change;
## eyes, nose, harness and headband stay.
static func skinned(which: String, skin: String) -> Dictionary:
	var c: Dictionary = (COATS.get(which, COATS.queenchie) as Dictionary).duplicate()
	var keys := ["fur", "fur2", "deep", "ears"]
	match skin:
		"sunkissed":
			for k in keys:
				c[k] = (c[k] as Color).lerp(Color("f2c27a"), 0.35).lightened(0.12)
		"cocoa":
			for k in keys:
				c[k] = (c[k] as Color).lerp(Color("6b4226"), 0.6)
		"snow":
			for k in keys:
				c[k] = (c[k] as Color).lerp(Color("f4f1ea"), 0.5 if k == "ears" else 0.78)
			c.muzzle = (c.muzzle as Color).lerp(Color.WHITE, 0.5)
		"berry":
			c.deep = (c.deep as Color).lerp(Color("ff5c8a"), 0.65)
			c.ears = (c.ears as Color).lerp(Color("ff5c8a"), 0.7)
			c.fur2 = (c.fur2 as Color).lerp(Color("ffb3c9"), 0.25)
	return c


## `headband`: false takes Queenchie's red heart headband off (the other shih tzu has none).
static func build(which: String, skin := "natural", headband := true) -> Array:
	var c: Dictionary = skinned(which, skin)
	var body := Node3D.new()
	var tail := Node3D.new()
	var m := VoxelMesher.new()
	var t := VoxelMesher.new()
	var dark := which == "queenie"
	# Body: a fluffy ellipsoid, the coat hanging lower at the sides (a skirt over short legs).
	_blob(m, Vector3(0, 9, -2), Vector3(7.0, 5.5, 8.5), c, 11, 0.5, 3.2)
	for side in [-1.0, 1.0]:
		_blob(m, Vector3(side * 5.0, 5.5, -2), Vector3(2.5, 4.5 if not dark else 5.5, 8.0), c, 23, 0.8)
	# Four stubby paws peeking out under the coat.
	for p in [Vector3(-4, 2, 4), Vector3(4, 2, 4), Vector3(-4, 2, -7), Vector3(4, 2, -7)]:
		_blob(m, p, Vector3(2.4, 2.6, 2.4), {"fur": c.fur2, "fur2": c.fur2, "deep": c.fur}, 31, 0.0, 3.5)  # stocky paws
	# Harness around the chest with a little ring on top.
	if true:  # both wear a harness
		for x in range(-7, 8):
			for y in range(5, 15):
				var d := Vector2(x / 7.0, (y - 9.0) / 6.0).length()
				if d > 0.92 and d < 1.08:
					m.add(Vector3i(x, y, 3), c.harness)
					m.add(Vector3i(x, y, 4), c.harness)
		m.add(Vector3i(0, 15, 3), Color("d9d6cf"))
	var h := VoxelMesher.new()   # the head: its own node, so it can turn and look up
	# Head: a big round fur ball in front, slightly raised.
	var hc := Vector3(0, 16, 8)
	_blob(h, hc, Vector3(8.0, 7.0, 6.5), c, 41, 0.8, 2.8)  # a squarish fluffy head
	# Top-knot (a darker tuft on the crown).
	_blob(h, hc + Vector3(0, 7.0, -1.0), Vector3(2.5, 2.5, 2.5), {"fur": c.deep, "fur2": c.ears, "deep": c.deep}, 43, 0.6)
	# Long hanging ears.
	for side in [-1.0, 1.0]:
		_blob(h, hc + Vector3(side * 7.5, -3.5, -1.0), Vector3(2.5, 6.0, 3.0), {"fur": c.ears, "fur2": c.deep, "deep": c.ears}, 47, 0.7)
	# Muzzle with a beard and whiskers fanning sideways.
	var mz := hc + Vector3(0, -2.5, 6.0)
	_blob(h, mz, Vector3(4.5, 3.2, 2.5), {"fur": c.muzzle, "fur2": c.muzzle.lightened(0.1), "deep": c.muzzle.darkened(0.12)}, 53, 0.5, 2.6)
	for side in [-1, 1]:
		for k in 4:
			h.add(Vector3i(side * (5 + k), int(mz.y) - (k % 2), int(mz.z) - 1), c.muzzle.lightened(0.15))
	# Button nose, eyes with a sparkle, tongue out.
	_fill(h, Vector3i(-1, int(mz.y) + 1, int(mz.z) + 2), Vector3i(0, int(mz.y) + 2, int(mz.z) + 2), Color("120d0c"))
	for side in [-1, 1]:
		var ex: int = side * 3 - (1 if side < 0 else 0)
		# Round dark eyes set into the face (2 wide, 3 tall, 2 deep) with the light reflection as one white
		# pixel inside the eye itself, top corner, like the characters' eyes (not a block sticking out).
		_fill(h, Vector3i(ex, int(hc.y), int(hc.z) + 6), Vector3i(ex + 1, int(hc.y) + 2, int(hc.z) + 7), Color("120d0c"))
		var glint_x: int = ex + (1 if side < 0 else 0)
		h.add(Vector3i(glint_x, int(hc.y) + 2, int(hc.z) + 7), Color.WHITE)
		h.add(Vector3i(glint_x, int(hc.y) + 2, int(hc.z) + 6), Color.WHITE)
	_fill(h, Vector3i(-1, int(mz.y) - 3, int(mz.z) + 1), Vector3i(0, int(mz.y) - 2, int(mz.z) + 1), Color("ff8fa8"))
	# Queenchie's red heart headband over the top-knot.
	if c.headband and headband:
		var hb := hc + Vector3(0, 8.5, -1.0)
		for x in range(-8, 9):
			var y := int(hb.y - 1.5 - absf(x) * 0.35)
			h.add(Vector3i(x, y, int(hb.z)), Color("d8352f"))
		for p in [Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0),
				Vector2i(2, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, -2), Vector2i(-2, 1), Vector2i(2, 1)]:
			h.add(Vector3i(p.x, int(hb.y) + 2 + p.y, int(hb.z)), Color("ff3d4f"))
			h.add(Vector3i(p.x, int(hb.y) + 2 + p.y, int(hb.z) + 1), Color("e8263d"))
	# Plume tail curling over the back (its own node so it can wag).
	for k in 7:
		var a := float(k) / 6.0
		var p := Vector3(0, a * 7.0, -sin(a * 2.4) * 3.0 + a * 4.0)
		_blob(t, p, Vector3(2.2, 2.2, 2.2), {"fur": c.fur2, "fur2": c.fur, "deep": c.deep}, 61 + k, 0.7)
	tail.position = Vector3(0, 12, -10) * VS
	_mesh(body, m)
	_mesh(tail, t)
	body.add_child(tail)
	var head := Node3D.new()
	head.name = "Head"
	head.position = NECK * VS
	var hm := Node3D.new()
	hm.position = -NECK * VS   # the head mesh keeps its place; the pivot sits at the neck
	_mesh(hm, h)
	head.add_child(hm)
	body.add_child(head)
	# Eyelids (hidden until a blink or sleep): fur over each eye, a dark lash line along the bottom.
	var lids: Array = []
	for side in [-1, 1]:
		var ex: int = side * 3 - (1 if side < 0 else 0)
		lids.append(PetEyes.lid(hm, Vector3(ex + 1.0, hc.y + 1.5, hc.z + 8.0), Vector3(2.3, 3.2, 0.5), VS, c.fur))
	return [body, tail, head, lids]


## Where the head turns (voxels): the top of the neck, under the back of the head.
const NECK := Vector3(0, 12, 5)


## A rounded volume of fur: an ellipsoid with a ragged edge (`fluff` voxels of jitter) and colors mixed from
## the coat (lighter on top, deeper underneath) so it reads soft.
static func _blob(m: VoxelMesher, center: Vector3, radii: Vector3, c: Dictionary, seed_value: int, fluff: float, boxy := 3.0) -> void:
	var r := Vector3i(int(ceil(radii.x + fluff)), int(ceil(radii.y + fluff)), int(ceil(radii.z + fluff)))
	for x in range(-r.x, r.x + 1):
		for y in range(-r.y, r.y + 1):
			for z in range(-r.z, r.z + 1):
				var h := absi(hash(Vector3i(x + seed_value * 7, y, z)))
				var jitter := (float(h % 100) / 100.0) * fluff
				# A rounded box (superellipsoid, exponent `boxy`): chunky, not a ball; 2 would be a sphere.
				var d := pow(pow(absf(x / (radii.x + jitter)), boxy) + pow(absf(y / (radii.y + jitter)), boxy) 					+ pow(absf(z / (radii.z + jitter)), boxy), 1.0 / boxy)
				if d > 1.0:
					continue
				var top := clampf((float(y) / maxf(1.0, radii.y)) * 0.5 + 0.5, 0.0, 1.0)
				var col: Color = c.deep.lerp(c.fur, clampf(top * 1.6, 0.0, 1.0))
				if h % 9 == 0:  # a few lighter strands, softly
					col = col.lerp(c.fur2, 0.35)
				elif h % 13 == 0:
					col = col.darkened(0.05)
				m.add(Vector3i(int(round(center.x)) + x, int(round(center.y)) + y, int(round(center.z)) + z), col)


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, col: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), col)


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(VS, 8192):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)
