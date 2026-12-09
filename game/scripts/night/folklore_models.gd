class_name FolkloreModels
extends RefCounted
## Voxel Filipino folklore creatures (1/16 m voxels, baked AO), jointed like the players so they animate.
## Types follow the enemy stats: walker = Aswang, runner = Tiyanak, brute = Kapre, boss = Tikbalang.
## Returns {model, body, head, arm_l, arm_r, leg_l, leg_r, meshes}. Model faces +Z.

const V := 0.0625
const NAMES := {"walker": "Aswang", "runner": "Tiyanak", "brute": "Kapre", "boss": "Tikbalang King", "boss_aswang": "Aswang Matriarch", "boss_kapre": "Kapre Lord", "boss_sitan": "Sitan", "flyer": "Manananggal",
	"duwende": "Duwende", "santelmo": "Santelmo", "sigbin": "Sigbin",
	"bungisngis": "Bungisngis", "nuno": "Nuno sa Punso", "bakunawa": "Bakunawa", "batibat": "Batibat", "balbal": "Bal-bal",
	# Harbor town (TownRules): the harbor's own folklore.
	"pontianak": "Pontianak", "toyol": "Toyol", "jiangshi": "Jiangshi", "penanggalan": "Penanggalan", "krasue": "Krasue",
	"boss_jiangshi": "Jiangshi Elder", "boss_penanggalan": "Penanggalan Mother", "boss_pontianak": "Pontianak Queen"}
## Creatures that fly straight over houses to the store (no lane, hovering).
const FLYING := ["flyer", "santelmo", "penanggalan", "krasue", "bakunawa", "balbal"]
## Creatures that hop with their feet together and arms held out (Zombie's walk).
const HOPPING := ["jiangshi", "boss_jiangshi"]


static func display_name(type: String) -> String:
	return NAMES.get(type, "Aswang")


## Built once per type, then copied: meshing a creature's voxels took ~10 ms, a hitch on every spawn (a wave of
## 30 cost a third of a second). The copy shares the meshes and materials; per-creature looks (hit flash, status
## tint) use instance shader parameters, so sharing is safe.
static var _templates := {}


static func build(type: String) -> Dictionary:
	if not _templates.has(type):
		_templates[type] = _make(type)
	return _copy(_templates[type])


## A fresh model from a template: every node the template's dictionary points at is found again in the copy, by
## its child indexes (the parts have no names, and a copy gets new generated ones).
static func _copy(t: Dictionary) -> Dictionary:
	var src: Node3D = t.model
	var model := src.duplicate() as Node3D
	var out := {"model": model}
	for k in t:
		if k == "model":
			continue
		var v = t[k]
		if v is Node:
			out[k] = _same(src, model, v)
		elif v is Array:
			out[k] = (v as Array).map(func(n): return _same(src, model, n) if n is Node else n)
		else:
			out[k] = v
	return out


## In `copy`, the node at the place `n` has under `src`.
static func _same(src: Node, copy: Node, n: Node) -> Node:
	var idx: Array[int] = []
	var at := n
	while at != src:
		idx.push_front(at.get_index())
		at = at.get_parent()
	var out := copy
	for i in idx:
		out = out.get_child(i)
	return out


static func _make(type: String) -> Dictionary:
	var r: Dictionary
	match type:
		"runner": r = _tiyanak()
		"brute", "boss_kapre": r = _kapre()
		"boss": r = _tikbalang()
		"boss_sitan": r = _sitan()
		"flyer": r = _manananggal()
		"duwende": r = _duwende()
		"santelmo": r = _santelmo()
		"sigbin": r = _sigbin()
		"bungisngis": r = NewCreatureModels.bungisngis()
		"nuno": r = NewCreatureModels.nuno()
		"batibat": r = NewCreatureModels.batibat()
		"balbal": r = NewCreatureModels.balbal()
		"bakunawa": r = NewCreatureModels.bakunawa()
		"pontianak", "boss_pontianak": r = _pontianak()
		"toyol": r = _toyol()
		"jiangshi", "boss_jiangshi": r = _jiangshi()
		"penanggalan", "boss_penanggalan": r = _penanggalan()
		"krasue": r = _krasue()
		_: r = _aswang()
	if type.begins_with("boss") and type != "boss_sitan":   # Sitan wears his own crown of thorns
		_crown(r.head, Color("ff3b6b") if type in ["boss_aswang", "boss_pontianak"] else Color("ffd166"))
	return r


## A glowing crown so bosses read at a glance.
static func _crown(head: Node3D, c: Color) -> void:
	for i in 5:
		var x := -4.0 + i * 2.0
		_glow(head, Vector3(x, 12.5 + (i % 2) * 1.0, 0), Vector3(1.2, 2.0 + (i % 2) * 1.5, 1.2), c, 3.0)
	_glow(head, Vector3(0, 11.5, 0), Vector3(10, 1, 10), c, 2.0)


# ------------------------------------------------------------------ skeleton helpers

static func _rig(leg_h: int, hip_w: float, torso_h: int, shoulder_w: float) -> Dictionary:
	var model := Node3D.new()
	model.name = "Model"
	var r := {"model": model, "meshes": []}
	r.leg_l = _pivot(model, Vector3(-hip_w, leg_h, 0))
	r.leg_r = _pivot(model, Vector3(hip_w, leg_h, 0))
	r.body = _pivot(model, Vector3(0, leg_h, 0))
	r.arm_l = _pivot(r.body, Vector3(-shoulder_w, torso_h - 1, 0))
	r.arm_r = _pivot(r.body, Vector3(shoulder_w, torso_h - 1, 0))
	r.head = _pivot(r.body, Vector3(0, torso_h, 0))
	return r


static func _pivot(parent: Node3D, voxel_pos: Vector3) -> Node3D:
	var p := Node3D.new()
	p.position = voxel_pos * V
	parent.add_child(p)
	return p


static func _attach(r: Dictionary, parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)
		r.meshes.append(mi)


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color, jitter := 0.0, seed_value := 0) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var col := c
				if jitter > 0.0:
					var h := float(hash(Vector3i(x, y, z) + Vector3i(seed_value, 0, 0)) % 1000) / 1000.0
					col = c.darkened(h * jitter)
				m.add(Vector3i(x, y, z), col)


## Glowing eyes / embers: unshaded emissive boxes so they pop in the dark.
static func _glow(parent: Node3D, voxel_pos: Vector3, voxel_size: Vector3, c: Color, energy := 3.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = voxel_size * V
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = energy
	bm.material = mat
	mi.mesh = bm
	mi.position = voxel_pos * V
	parent.add_child(mi)


static func _limb(r: Dictionary, pivot: Node3D, w: int, h: int, d: int, top: Color, bottom: Color, split: int, jitter := 0.0) -> VoxelMesher:
	var m := VoxelMesher.new()
	var hw := w / 2
	var hd := d / 2
	_fill(m, Vector3i(-hw, -split, -hd), Vector3i(w - hw - 1, -1, d - hd - 1), top, jitter, pivot.get_instance_id())
	_fill(m, Vector3i(-hw, -h, -hd), Vector3i(w - hw - 1, -split - 1, d - hd - 1), bottom, jitter, 7)
	return m


# ------------------------------------------------------------------ Aswang (walker)

static func _aswang() -> Dictionary:
	var skin := Color("8592a0")
	var cloth := Color("3b2f3a")
	var hair := Color("121014")
	var r := _rig(8, 2.5, 10, 6.5)
	_attach(r, r.leg_l, _limb(r, r.leg_l, 4, 8, 4, cloth, skin.darkened(0.1), 4, 0.15))
	_attach(r, r.leg_r, _limb(r, r.leg_r, 4, 8, 4, cloth, skin.darkened(0.1), 4, 0.15))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-5, 0, -3), Vector3i(4, 10, 2), cloth, 0.25, 3)
	for p in [Vector3i(-3, 2, 2), Vector3i(2, 5, 2), Vector3i(-1, 8, 2), Vector3i(-5, 3, 0)]:
		t.remove(p)  # tattered holes
		t.add(p + Vector3i(0, 0, -1), skin)
	_attach(r, r.body, t)
	for arm in [r.arm_l, r.arm_r]:
		var a := _limb(r, arm, 3, 11, 3, cloth, skin, 3, 0.1)
		for x in [-1, 0, 1]:
			a.add(Vector3i(x, -12, 1), Color("d9d4c6"))  # long claws
		_attach(r, arm, a)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-5, 0, -5), Vector3i(4, 9, 4), skin)
	_fill(h, Vector3i(-2, 1, 4), Vector3i(1, 2, 4), Color("2a0c10"))  # mouth
	h.add(Vector3i(-2, 2, 4), Color("f2efe6"))
	h.add(Vector3i(1, 2, 4), Color("f2efe6"))
	_fill(h, Vector3i(-6, 8, -6), Vector3i(5, 10, 5), hair, 0.2, 5)
	_fill(h, Vector3i(-6, -6, -6), Vector3i(5, 10, -6), hair, 0.2, 6)
	_fill(h, Vector3i(-6, -3, -5), Vector3i(-6, 9, 5), hair, 0.2, 8)
	_fill(h, Vector3i(5, -3, -5), Vector3i(5, 9, 5), hair, 0.2, 9)
	for x in [-5, -4, 3, 4]:
		for y in range(-1, 8):
			h.add(Vector3i(x, y, 5), hair)  # strands over the face
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 5.5, 5.15), Vector3(1.6, 1.0, 0.4), Color("ff3b3b"))
	_glow(r.head, Vector3(1.5, 5.5, 5.15), Vector3(1.6, 1.0, 0.4), Color("ff3b3b"))
	return r


# ------------------------------------------------------------------ Manananggal (flyer)

## Upper body only, long hair, bat wings on the arm pivots (flap on Z), a ragged red trail below.
static func _manananggal() -> Dictionary:
	var skin := Color("b7a596")
	var dress := Color("5a1f2a")
	var hair := Color("0f0c10")
	var wing := Color("3a2430")
	var rib := Color("1d1218")
	var r := _rig(0, 2.0, 9, 4.5)
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-4, 0, -2), Vector3i(3, 9, 2), dress, 0.25, 11)
	for i in 6:
		var x := -4 + (i * 3) % 8
		_fill(t, Vector3i(x, -2 - i % 3, -1), Vector3i(x, -1, 0), dress.darkened(0.3))  # ragged hem
	_attach(r, r.body, t)
	_glow(r.body, Vector3(-0.5, -3.5, 0), Vector3(3, 2.5, 2), Color("b3122c"), 1.6)
	for side in [-1, 1]:
		var arm: Node3D = r.arm_l if side < 0 else r.arm_r
		var w := VoxelMesher.new()
		for x in range(1, 15):
			var depth := int(8 - absf(x - 6) * 0.6)
			for y in range(-depth, 1):
				w.add(Vector3i(x * side, y, 0), rib if x % 4 == 0 or y == 0 else wing)
		_fill(w, Vector3i(mini(0, side), -1, -1), Vector3i(maxi(0, side), 0, 0), skin)
		_attach(r, arm, w)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 8, 3), skin)
	_fill(h, Vector3i(-2, 1, 3), Vector3i(1, 2, 3), Color("2a0c10"))
	h.add(Vector3i(-2, 2, 3), Color("f2efe6"))
	h.add(Vector3i(1, 2, 3), Color("f2efe6"))
	_fill(h, Vector3i(-5, 7, -5), Vector3i(4, 9, 4), hair, 0.2, 21)
	_fill(h, Vector3i(-5, -9, -5), Vector3i(4, 9, -5), hair, 0.2, 22)
	_fill(h, Vector3i(-5, -6, -4), Vector3i(-5, 8, 3), hair, 0.2, 23)
	_fill(h, Vector3i(4, -6, -4), Vector3i(4, 8, 3), hair, 0.2, 24)
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 4.5, 4.1), Vector3(1.6, 1.0, 0.4), Color("ff3b3b"))
	_glow(r.head, Vector3(1.5, 4.5, 4.1), Vector3(1.6, 1.0, 0.4), Color("ff3b3b"))
	return r


# ------------------------------------------------------------------ Duwende (late waves: swarms)

## A knee-high goblin of the anthills: red pointed cap, white beard, earthy coat, glinting gold eyes.
static func _duwende() -> Dictionary:
	var skin := Color("a9805a")
	var coat := Color("5d6b2f")
	var cap := Color("c0392b")
	var r := _rig(3, 1.5, 5, 3.5)
	_attach(r, r.leg_l, _limb(r, r.leg_l, 2, 3, 2, coat, Color("3b2a1d"), 2))
	_attach(r, r.leg_r, _limb(r, r.leg_r, 2, 3, 2, coat, Color("3b2a1d"), 2))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-3, 0, -2), Vector3i(2, 5, 2), coat, 0.2, 31)
	_fill(t, Vector3i(-3, 1, -2), Vector3i(2, 1, 2), Color("3b2a1d"))   # belt
	_attach(r, r.body, t)
	_attach(r, r.arm_l, _limb(r, r.arm_l, 2, 4, 2, coat, skin, 2))
	_attach(r, r.arm_r, _limb(r, r.arm_r, 2, 4, 2, coat, skin, 2))
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-3, 0, -3), Vector3i(2, 5, 2), skin)
	_fill(h, Vector3i(-3, -2, 2), Vector3i(2, 1, 3), Color("eeeae0"))       # beard
	_fill(h, Vector3i(-4, 5, -4), Vector3i(3, 6, 3), cap)                    # cap brim
	_fill(h, Vector3i(-3, 7, -3), Vector3i(2, 9, 2), cap)
	_fill(h, Vector3i(-2, 10, -2), Vector3i(1, 12, 1), cap)
	h.add(Vector3i(0, 13, 1), cap)                                           # the tip bends forward
	_fill(h, Vector3i(-5, 2, -1), Vector3i(-4, 4, 0), skin)                  # pointy ears
	_fill(h, Vector3i(3, 2, -1), Vector3i(4, 4, 0), skin)
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 3.5, 3.1), Vector3(1.2, 1.0, 0.4), Color("ffd23b"), 3.0)
	_glow(r.head, Vector3(1.5, 3.5, 3.1), Vector3(1.2, 1.0, 0.4), Color("ffd23b"), 3.0)
	return r


# ------------------------------------------------------------------ Santelmo (late waves: flies)

## A floating ball of ghost fire: a white-hot core in layered orange flames, trailing embers; no limbs.
static func _santelmo() -> Dictionary:
	var r := _rig(0, 0.0, 6, 0.0)
	_glow(r.body, Vector3(0, 3, 0), Vector3(5, 5, 5), Color("fff3c2"), 6.0)       # core
	_glow(r.body, Vector3(0, 3, 0), Vector3(8, 7, 8), Color(1.0, 0.55, 0.12, 0.85), 3.0)
	_glow(r.body, Vector3(0, 6.5, 0), Vector3(4, 5, 4), Color(1.0, 0.35, 0.08, 0.8), 3.0)   # flame tip
	for i in 5:
		var a := TAU * i / 5.0
		_glow(r.body, Vector3(cos(a) * 3.5, 0.5 - i * 0.6, sin(a) * 3.5), Vector3(1.2, 1.2, 1.2), Color("ffb347"), 4.0)
	var light := OmniLight3D.new()
	light.light_color = Color("ff9a3c")
	light.light_energy = 2.2
	light.omni_range = 4.5
	light.position = Vector3(0, 3, 0) * V
	r.body.add_child(light)
	var h := VoxelMesher.new()   # a hollow face in the fire
	_fill(h, Vector3i(-2, -2, 3), Vector3i(-1, -1, 3), Color("2a0c06"))
	_fill(h, Vector3i(1, -2, 3), Vector3i(2, -1, 3), Color("2a0c06"))
	_fill(h, Vector3i(-1, -5, 3), Vector3i(1, -4, 3), Color("2a0c06"))
	_attach(r, r.head, h)
	return r


# ------------------------------------------------------------------ Sigbin (late waves: armored)

## A hunched hound-beast that walks backward with its head low between its legs: grey hide with bony
## plates down the back, huge ears, a long whip tail, ember eyes. Tough (plated).
static func _sigbin() -> Dictionary:
	var hide := Color("5d5a62")
	var plate := Color("8c8794")
	var r := _rig(6, 3.0, 6, 4.0)
	for leg in [r.leg_l, r.leg_r]:
		_attach(r, leg, _limb(r, leg, 3, 6, 3, hide, hide.darkened(0.3), 3, 0.2))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-5, 0, -9), Vector3i(4, 6, 4), hide, 0.25, 41)
	for z in range(-8, 4, 3):   # bony plates down the back
		_fill(t, Vector3i(-2, 7, z), Vector3i(1, 8, z + 1), plate)
	for k in 8:                 # the whip tail curls up behind
		t.add(Vector3i(0, 6 + k / 2, -10 - k), hide.darkened(0.2))
	_attach(r, r.body, t)
	_attach(r, r.arm_l, _limb(r, r.arm_l, 3, 6, 3, hide, hide.darkened(0.3), 3, 0.2))
	_attach(r, r.arm_r, _limb(r, r.arm_r, 3, 6, 3, hide, hide.darkened(0.3), 3, 0.2))
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-3, -4, 2), Vector3i(2, 1, 9), hide, 0.2, 42)     # long low snout
	_fill(h, Vector3i(-5, 1, 2), Vector3i(-4, 7, 4), hide.darkened(0.15))   # huge ears
	_fill(h, Vector3i(3, 1, 2), Vector3i(4, 7, 4), hide.darkened(0.15))
	_fill(h, Vector3i(-2, -4, 9), Vector3i(1, -3, 9), Color("2a0c10"))
	for x in [-2, 1]:
		h.add(Vector3i(x, -5, 8), Color("f2efe6"))   # fangs
	_attach(r, r.head, h)
	r.head.position.y -= 3 * V   # head low
	_glow(r.head, Vector3(-1.5, -0.5, 8.6), Vector3(1.2, 1.0, 0.4), Color("ff6a2a"), 4.0)
	_glow(r.head, Vector3(1.5, -0.5, 8.6), Vector3(1.2, 1.0, 0.4), Color("ff6a2a"), 4.0)
	return r


# ------------------------------------------------------------------ Tiyanak (runner)

static func _tiyanak() -> Dictionary:
	var skin := Color("d9c3aa")
	var diaper := Color("efe8dc")
	var r := _rig(4, 2.0, 6, 4.5)
	_attach(r, r.leg_l, _limb(r, r.leg_l, 3, 4, 3, skin, skin.darkened(0.08), 2))
	_attach(r, r.leg_r, _limb(r, r.leg_r, 3, 4, 3, skin, skin.darkened(0.08), 2))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-4, 0, -3), Vector3i(3, 5, 2), skin)
	_fill(t, Vector3i(-4, 0, -3), Vector3i(3, 1, 2), diaper)
	_attach(r, r.body, t)
	_attach(r, r.arm_l, _limb(r, r.arm_l, 2, 5, 2, skin, skin.darkened(0.1), 2))
	_attach(r, r.arm_r, _limb(r, r.arm_r, 2, 5, 2, skin, skin.darkened(0.1), 2))
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-6, 0, -5), Vector3i(5, 10, 5), skin)
	_fill(h, Vector3i(-2, 1, 5), Vector3i(1, 2, 5), Color("3a0d12"))  # mouth
	for x in [-2, 1]:
		h.add(Vector3i(x, 1, 5), Color("fbfaf4"))  # fangs
	for p in [Vector3i(-1, 11, 0), Vector3i(0, 11, -1), Vector3i(1, 11, 1), Vector3i(0, 12, 0)]:
		h.add(p, Color("3b2a20"))  # baby hair tuft
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-2.5, 5.5, 6.15), Vector3(2.2, 2.2, 0.4), Color("ff2d2d"), 4.0)
	_glow(r.head, Vector3(2.5, 5.5, 6.15), Vector3(2.2, 2.2, 0.4), Color("ff2d2d"), 4.0)
	return r


# ------------------------------------------------------------------ Harbor town

## Pontianak (harbor walker): a tall pale woman in a long white dress, black hair to the knees, long nails.
static func _pontianak() -> Dictionary:
	var skin := Color("d8d2c8")
	var dress := Color("e9e4da")
	var hair := Color("0d0b0e")
	var r := _rig(8, 2.0, 11, 5.5)
	for leg in [r.leg_l, r.leg_r]:   # the dress hides the legs down to bare feet
		_attach(r, leg, _limb(r, leg, 4, 8, 4, dress, dress.darkened(0.12), 7, 0.1))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-5, 0, -3), Vector3i(4, 11, 2), dress, 0.12, 51)
	for p in [Vector3i(-2, 6, 2), Vector3i(1, 3, 2), Vector3i(3, 8, 2)]:
		t.add(p + Vector3i(0, 0, 1), Color("7a1a22"))   # old blood stains
	_attach(r, r.body, t)
	for arm in [r.arm_l, r.arm_r]:
		var a := _limb(r, arm, 3, 11, 3, dress, skin, 4)
		for x in [-1, 0, 1]:
			_fill(a, Vector3i(x, -14, 1), Vector3i(x, -12, 1), Color("2b2326"))   # long dark nails
		_attach(r, arm, a)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 9, 3), skin)
	_fill(h, Vector3i(-1, 1, 3), Vector3i(0, 2, 3), Color("3a0d12"))
	_fill(h, Vector3i(-5, 8, -5), Vector3i(4, 10, 4), hair, 0.15, 52)
	_fill(h, Vector3i(-5, -16, -5), Vector3i(4, 9, -5), hair, 0.15, 53)   # down her back to the knees
	_fill(h, Vector3i(-5, -10, -4), Vector3i(-5, 9, 3), hair, 0.15, 54)
	_fill(h, Vector3i(4, -10, -4), Vector3i(4, 9, 3), hair, 0.15, 55)
	for x in [-4, -3, 2, 3]:
		_fill(h, Vector3i(x, -6, 4), Vector3i(x, 8, 4), hair)   # strands over the face
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 5.5, 4.15), Vector3(1.4, 0.8, 0.4), Color("ff3b3b"))
	_glow(r.head, Vector3(1.5, 5.5, 4.15), Vector3(1.4, 0.8, 0.4), Color("ff3b3b"))
	return r


## Toyol (harbor swarm): a small grey-green imp child, bald with a big head, pointed ears and red eyes.
static func _toyol() -> Dictionary:
	var skin := Color("7f9a7a")
	var r := _rig(3, 1.5, 5, 3.5)
	for leg in [r.leg_l, r.leg_r]:
		_attach(r, leg, _limb(r, leg, 2, 3, 2, skin, skin.darkened(0.15), 1))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-3, 0, -2), Vector3i(2, 5, 2), skin, 0.15, 61)
	_fill(t, Vector3i(-3, 0, -2), Vector3i(2, 1, 2), Color("4a2f24"))   # loincloth
	_attach(r, r.body, t)
	_attach(r, r.arm_l, _limb(r, r.arm_l, 2, 4, 2, skin, skin.darkened(0.1), 1))
	_attach(r, r.arm_r, _limb(r, r.arm_r, 2, 4, 2, skin, skin.darkened(0.1), 1))
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 7, 3), skin)
	_fill(h, Vector3i(-6, 3, -1), Vector3i(-5, 6, 0), skin)   # pointed ears
	_fill(h, Vector3i(4, 3, -1), Vector3i(5, 6, 0), skin)
	h.add(Vector3i(-6, 7, -1), skin)
	h.add(Vector3i(5, 7, -1), skin)
	_fill(h, Vector3i(-2, 1, 4), Vector3i(1, 1, 4), Color("2a0c10"))   # grin
	h.add(Vector3i(-1, 1, 4), Color("f2efe6"))
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 4.5, 4.15), Vector3(1.6, 1.6, 0.4), Color("ff2d2d"), 3.0)
	_glow(r.head, Vector3(1.5, 4.5, 4.15), Vector3(1.6, 1.6, 0.4), Color("ff2d2d"), 3.0)
	return r


## Jiangshi (harbor brute): the hopping corpse in an old official's robe and square hat, grey-green skin,
## a yellow paper talisman over the face; it hops with its arms held straight out (Zombie: HOPPING).
static func _jiangshi() -> Dictionary:
	var skin := Color("8fa08a")
	var robe := Color("1f3b4d")
	var trim := Color("c9a24a")
	var r := _rig(8, 2.0, 11, 6.0)
	for leg in [r.leg_l, r.leg_r]:
		_attach(r, leg, _limb(r, leg, 4, 8, 4, robe, Color("15151a"), 6, 0.1))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-5, 0, -3), Vector3i(4, 11, 2), robe, 0.15, 71)
	_fill(t, Vector3i(-5, 0, -3), Vector3i(4, 0, 2), trim)                 # hem
	_fill(t, Vector3i(-3, 4, 3), Vector3i(2, 8, 3), Color("a3322b"))       # embroidered square
	_fill(t, Vector3i(-2, 5, 3), Vector3i(1, 7, 3), trim)
	_attach(r, r.body, t)
	for arm in [r.arm_l, r.arm_r]:
		_attach(r, arm, _limb(r, arm, 4, 11, 4, robe, skin, 3, 0.1))     # wide sleeves, bare hands
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 8, 3), skin)
	_fill(h, Vector3i(-5, 9, -5), Vector3i(4, 9, 4), Color("15151a"))      # hat brim
	_fill(h, Vector3i(-4, 10, -4), Vector3i(3, 12, 3), Color("15151a"))
	_fill(h, Vector3i(-1, 13, -1), Vector3i(0, 13, 0), Color("c0392b"))     # red bobble
	_fill(h, Vector3i(-1, 2, 4), Vector3i(0, 9, 4), Color("f2d25a"))       # the talisman, from the brim down the face
	for y in [3, 5, 7]:
		_fill(h, Vector3i(-1, y, 5), Vector3i(0, y, 5), Color("b0201a"))   # its red writing
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-3.0, 5.0, 4.15), Vector3(1.0, 0.8, 0.4), Color("c8ff5a"), 2.5)
	_glow(r.head, Vector3(2.0, 5.0, 4.15), Vector3(1.0, 0.8, 0.4), Color("c8ff5a"), 2.5)
	return r


## Penanggalan (harbor flyer): a flying woman's head with long hair and her entrails trailing below.
static func _penanggalan() -> Dictionary:
	var skin := Color("c9b29c")
	var hair := Color("0f0c10")
	var gut := Color("8c1f2e")
	var r := _rig(0, 0.0, 4, 0.0)
	r.body.position.y += 11 * V   # the entrails hang clear of the ground (the boss walks; the others hover)
	var t := VoxelMesher.new()
	for i in 5:   # entrails hanging in loops under the head
		var x := -3 + i * 1.5
		for y in range(-10 + (i % 3) * 2, 0):
			t.add(Vector3i(int(x), y, (y + i) % 3 - 1), gut if (y + i) % 4 != 0 else gut.lightened(0.25))
	_fill(t, Vector3i(-2, 0, -2), Vector3i(1, 3, 1), skin.darkened(0.2))   # the neck
	_attach(r, r.body, t)
	_glow(r.body, Vector3(0, -3, 0), Vector3(4, 3, 3), Color("b3122c"), 1.4)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 8, 3), skin)
	_fill(h, Vector3i(-2, 1, 3), Vector3i(1, 2, 3), Color("2a0c10"))
	h.add(Vector3i(-2, 2, 3), Color("f2efe6"))
	h.add(Vector3i(1, 2, 3), Color("f2efe6"))
	_fill(h, Vector3i(-5, 7, -5), Vector3i(4, 9, 4), hair, 0.2, 81)
	_fill(h, Vector3i(-5, -8, -5), Vector3i(4, 9, -5), hair, 0.2, 82)
	_fill(h, Vector3i(-5, -6, -4), Vector3i(-5, 8, 3), hair, 0.2, 83)
	_fill(h, Vector3i(4, -6, -4), Vector3i(4, 8, 3), hair, 0.2, 84)
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 4.5, 4.1), Vector3(1.6, 1.0, 0.4), Color("ff3b3b"))
	_glow(r.head, Vector3(1.5, 4.5, 4.1), Vector3(1.6, 1.0, 0.4), Color("ff3b3b"))
	return r


## Krasue (harbor glow flyer): a floating head over a dangling heart and lungs that glow green in the dark.
static func _krasue() -> Dictionary:
	var skin := Color("e0cdb8")
	var hair := Color("161216")
	var r := _rig(0, 0.0, 4, 0.0)
	_glow(r.body, Vector3(0, -2.5, 0), Vector3(4, 4, 4), Color("9dff6b"), 1.8)     # heart
	_glow(r.body, Vector3(-2.5, -6, 0), Vector3(3, 5, 3), Color("5fe08a"), 1.4)    # lungs
	_glow(r.body, Vector3(2.5, -6, 0), Vector3(3, 5, 3), Color("5fe08a"), 1.4)
	_glow(r.body, Vector3(0, -11, 0), Vector3(1.5, 6, 1.5), Color("9dff6b"), 1.2)  # the trailing gut
	var light := OmniLight3D.new()
	light.light_color = Color("7dff8a")
	light.light_energy = 1.4
	light.omni_range = 3.5
	light.position = Vector3(0, -3, 0) * V
	r.body.add_child(light)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 8, 3), skin)
	_fill(h, Vector3i(-1, 1, 3), Vector3i(0, 1, 3), Color("7a1a22"))
	_fill(h, Vector3i(-5, 8, -5), Vector3i(4, 9, 4), hair, 0.2, 91)
	_fill(h, Vector3i(-5, -4, -5), Vector3i(4, 9, -5), hair, 0.2, 92)
	_fill(h, Vector3i(-5, -2, -4), Vector3i(-5, 8, 2), hair, 0.2, 93)
	_fill(h, Vector3i(4, -2, -4), Vector3i(4, 8, 2), hair, 0.2, 94)
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-1.5, 4.5, 4.1), Vector3(1.4, 0.8, 0.4), Color("c8ff5a"), 2.5)
	_glow(r.head, Vector3(1.5, 4.5, 4.1), Vector3(1.4, 0.8, 0.4), Color("c8ff5a"), 2.5)
	return r


# ------------------------------------------------------------------ Kapre (brute)

## The box around every mesh of a built model, in the model's own space (its scale and rotation included).
static func mesh_box(model: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for n in model.find_children("*", "GeometryInstance3D", true, false):   # meshes only: a light's box is its reach
		var vi := n as GeometryInstance3D
		var xf := Transform3D.IDENTITY
		var p: Node = vi
		while p != null and p != model:   # the mesh's transform relative to the model (works before it is in the tree)
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var box := xf * vi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return Transform3D(Basis().scaled(model.scale), Vector3.ZERO) * out if not first else AABB()


static func _kapre() -> Dictionary:
	var skin := Color("4a3326")
	var fur := Color("3d2a1d")
	var leaf := Color("4f8c3a")
	var r := _rig(9, 3.0, 12, 8.0)
	_attach(r, r.leg_l, _limb(r, r.leg_l, 5, 9, 5, leaf, skin, 3, 0.2))
	_attach(r, r.leg_r, _limb(r, r.leg_r, 5, 9, 5, leaf, skin, 3, 0.2))
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-7, 0, -4), Vector3i(6, 12, 3), fur, 0.35, 11)
	_fill(t, Vector3i(-7, 0, -4), Vector3i(6, 2, 3), leaf, 0.25, 12)
	_attach(r, r.body, t)
	_attach(r, r.arm_l, _limb(r, r.arm_l, 4, 13, 4, fur, skin, 6, 0.3))
	_attach(r, r.arm_r, _limb(r, r.arm_r, 4, 13, 4, fur, skin, 6, 0.3))
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-5, 0, -5), Vector3i(4, 9, 4), skin)
	_fill(h, Vector3i(-6, 6, -6), Vector3i(5, 11, 5), fur, 0.3, 13)    # wild hair
	_fill(h, Vector3i(-5, -3, 3), Vector3i(4, 3, 5), fur, 0.25, 14)    # beard
	_fill(h, Vector3i(-1, 2, 5), Vector3i(0, 2, 8), Color("e9dcc0"))   # tabako (cigar)
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-0.5, 2.0, 9.0), Vector3(2.0, 1.2, 1.2), Color("ff7a1a"), 6.0)  # ember
	_glow(r.head, Vector3(-2.0, 5.5, 5.15), Vector3(1.6, 1.0, 0.4), Color("ffd23b"))
	_glow(r.head, Vector3(1.0, 5.5, 5.15), Vector3(1.6, 1.0, 0.4), Color("ffd23b"))
	return r


# ------------------------------------------------------------------ Sitan (the barangay's final boss)

## Sitan, Lord of the Underworld: a towering obsidian body cracked with embers, a ribcage that burns from
## inside, a bone skull face under a crown of black thorns, long horns sweeping back, a tattered robe and
## cape, long arms ending in bone claws. Faces +Z like every model; Zombie scales him (STATS scale).
static func _sitan() -> Dictionary:
	var obsidian := Color("17121c")
	var ash := Color("2a2230")
	var robe := Color("1b0f14")
	var trim := Color("5a0f14")
	var bone := Color("d8cfc0")
	var ember := Color("ff3b1f")
	var r := _rig(14, 3.0, 14, 8.5)
	for leg in [r.leg_l, r.leg_r]:
		var m := _limb(r, leg, 5, 14, 5, ash, obsidian, 6, 0.25)
		_fill(m, Vector3i(-2, -15, -1), Vector3i(2, -14, 3), obsidian)        # heavy feet, toes forward
		_attach(r, leg, m)
		_glow(leg, Vector3(0.0, -9.0, 2.6), Vector3(0.6, 5.0, 0.3), ember, 4.0)   # a crack down the shin
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-7, 0, -4), Vector3i(6, 14, 3), obsidian, 0.3, 41)      # torso
	for x in range(-4, 4):                                                     # the chest hollowed out ...
		for y in range(5, 14):
			t.remove(Vector3i(x, y, 3))
	for y in [6, 8, 10, 12]:                                                   # ... and caged by ribs
		_fill(t, Vector3i(-4, y, 4), Vector3i(3, y, 4), bone.darkened(0.25))
	_fill(t, Vector3i(-1, 5, 4), Vector3i(0, 13, 4), bone.darkened(0.15))     # breastbone
	# The robe: a skirt hanging from the waist round the sides and back (open in front, the legs show),
	# tattered at the hem, and a cape from the shoulders down the back.
	_fill(t, Vector3i(-8, -12, -5), Vector3i(7, 1, -2), robe, 0.3, 42)
	_fill(t, Vector3i(-8, -12, -5), Vector3i(-7, 1, 3), robe, 0.3, 43)
	_fill(t, Vector3i(6, -12, -5), Vector3i(7, 1, 3), robe, 0.3, 44)
	_fill(t, Vector3i(-8, 0, -5), Vector3i(7, 1, 4), trim)                    # the belt
	_fill(t, Vector3i(-9, -12, -7), Vector3i(8, 15, -6), robe, 0.35, 45)      # the cape
	for x in range(-9, 9):                                                     # a torn hem
		var cut := int(hash(Vector3i(x, 7, 7)) % 4)
		for y in range(-12, -12 + cut):
			t.remove(Vector3i(x, y, -7))
			t.remove(Vector3i(x, y, -6))
			t.remove(Vector3i(x, y, -5))
	for sx in [-1, 1]:                                                         # bone spikes on the shoulders
		for k in 3:
			var bx: int = sx * (6 + k)
			_fill(t, Vector3i(bx, 14, -1), Vector3i(bx, 16 + k * 2, 0), bone.darkened(0.1 * k))
	_attach(r, r.body, t)
	_glow(r.body, Vector3(0.0, 9.5, 3.3), Vector3(8.0, 9.0, 0.4), ember, 5.0)   # the fire behind the ribs
	for arm in [r.arm_l, r.arm_r]:
		var a := _limb(r, arm, 3, 18, 3, robe, obsidian, 8, 0.25)
		for f in [-1, 0, 1]:                                                   # three long claws
			_fill(a, Vector3i(f, -23, 1), Vector3i(f, -19, 1), bone)
		_attach(r, arm, a)
		_glow(arm, Vector3(0.0, -13.0, 1.6), Vector3(0.4, 4.0, 0.3), ember, 3.5)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-4, 0, -4), Vector3i(3, 9, 4), bone, 0.15, 46)          # the skull
	_fill(h, Vector3i(-3, -3, 1), Vector3i(2, -1, 4), bone.darkened(0.1))     # jaw
	for c in [Vector3i(-3, 4, 4), Vector3i(0, 4, 4)]:                          # eye sockets, sunk into the skull
		for x in 3:
			for y in 3:
				h.remove(c + Vector3i(x, y, 0))
	for x in range(-2, 2):                                                     # the mouth's slit
		h.remove(Vector3i(x, -2, 4))
	_fill(h, Vector3i(-1, 2, 5), Vector3i(0, 2, 5), Color("0a0608"))          # nose hole
	_fill(h, Vector3i(-5, 2, -5), Vector3i(4, 10, -1), obsidian, 0.2, 47)     # a hood behind the face
	# Horns: from the temples, out, up and sweeping back, thinning toward the tips.
	for sx in [-1, 1]:
		var pts := [Vector3i(5, 7, 0), Vector3i(7, 9, -1), Vector3i(8, 12, -3), Vector3i(8, 15, -6), Vector3i(7, 17, -9), Vector3i(6, 18, -12)]
		for i in pts.size():
			var c: Vector3i = pts[i]
			c.x *= sx
			var w := 1 if i < 3 else 0
			_fill(h, c - Vector3i(w, w, w), c + Vector3i(w, w, w), bone.darkened(0.05 * i))
	for i in 7:                                                                # the crown of black thorns
		var x := -4 + i * 1 + (i % 2)
		_fill(h, Vector3i(x, 10, -1 + (i % 3)), Vector3i(x, 12 + (i % 3) * 2, -1 + (i % 3)), obsidian)
	_attach(r, r.head, h)
	# His staff: a long bone shaft with a horned skull on top, held in the right hand (its own pivot, so the
	# animation can keep it upright while the arm swings, raise it overhead and slam it down).
	r.staff = _pivot(r.arm_r, Vector3(0, -20, 2))
	var st := VoxelMesher.new()
	_fill(st, Vector3i(-1, -7, -1), Vector3i(0, 22, 0), bone.darkened(0.3), 0.25, 48)     # the shaft, to the ground
	for y in [-2, 6, 14]:                                                                  # sinew bindings
		_fill(st, Vector3i(-1, y, -1), Vector3i(0, y + 1, 0), trim)
	_fill(st, Vector3i(-3, 23, -3), Vector3i(2, 28, 2), bone, 0.15, 49)                   # the skull
	_fill(st, Vector3i(-2, 21, -2), Vector3i(1, 22, 1), bone.darkened(0.2))               # its jaw
	_fill(st, Vector3i(-2, 25, 3), Vector3i(-1, 26, 3), Color("0a0608"))                  # eye sockets
	_fill(st, Vector3i(0, 25, 3), Vector3i(1, 26, 3), Color("0a0608"))
	for sx in [-1, 1]:                                                                     # little curled horns
		_fill(st, Vector3i(sx * 3, 27, 0), Vector3i(sx * 4, 29, 0), bone.darkened(0.15))
		_fill(st, Vector3i(sx * 4, 30, -1), Vector3i(sx * 4, 31, -1), bone.darkened(0.25))
	_attach(r, r.staff, st)
	_glow(r.staff, Vector3(-1.5, 25.5, 3.6), Vector3(1.6, 1.6, 0.4), Color("b44bff"), 9.0)   # its eyes burn violet
	_glow(r.staff, Vector3(0.5, 25.5, 3.6), Vector3(1.6, 1.6, 0.4), Color("b44bff"), 9.0)
	_glow(r.staff, Vector3(-0.5, 32.5, 0.0), Vector3(2.5, 2.5, 2.5), Color("7a2cff"), 5.0)   # a wisp over it
	_glow(r.head, Vector3(-1.5, 5.5, 4.3), Vector3(2.6, 2.6, 0.4), Color("ff1a1a"), 8.0)   # eyes, deep in the sockets
	_glow(r.head, Vector3(1.5, 5.5, 4.3), Vector3(2.6, 2.6, 0.4), Color("ff1a1a"), 8.0)
	_glow(r.head, Vector3(0.0, -1.5, 4.3), Vector3(4.0, 0.8, 0.4), ember, 3.0)
	_glow(r.head, Vector3(-0.5, 13.5, 0.0), Vector3(7.0, 0.5, 0.5), ember, 2.5)   # embers under the thorns
	return r


# ------------------------------------------------------------------ Tikbalang (boss)

static func _tikbalang() -> Dictionary:
	var coat := Color("5a3a22")
	var mane := Color("16110d")
	var hoof := Color("221a14")
	var r := _rig(12, 2.5, 11, 6.5)
	for leg in [r.leg_l, r.leg_r]:
		var m := _limb(r, leg, 3, 12, 3, coat, coat.darkened(0.15), 6)
		_fill(m, Vector3i(-2, -13, -2), Vector3i(1, -12, 2), hoof)
		_attach(r, leg, m)
	var t := VoxelMesher.new()
	_fill(t, Vector3i(-4, 0, -3), Vector3i(3, 11, 2), coat, 0.15, 21)
	_fill(t, Vector3i(-1, 4, -4), Vector3i(0, 13, -4), mane, 0.2, 22)  # mane down the back
	_attach(r, r.body, t)
	for arm in [r.arm_l, r.arm_r]:
		var a := _limb(r, arm, 3, 14, 3, coat, coat.darkened(0.12), 7)
		_fill(a, Vector3i(-1, -15, -1), Vector3i(1, -15, 1), hoof)
		_attach(r, arm, a)
	var h := VoxelMesher.new()
	_fill(h, Vector3i(-3, 0, -3), Vector3i(2, 8, 3), coat)              # skull
	_fill(h, Vector3i(-2, 1, 4), Vector3i(1, 5, 10), coat.lightened(0.05))  # long horse snout
	_fill(h, Vector3i(-2, 1, 10), Vector3i(1, 2, 10), Color("1a1210"))  # nostrils / mouth
	for e in [Vector3i(-3, 9, -1), Vector3i(2, 9, -1)]:
		_fill(h, e, e + Vector3i(0, 2, 0), coat.darkened(0.2))         # ears
	_fill(h, Vector3i(-1, 6, -5), Vector3i(0, 10, 2), mane, 0.2, 23)
	_attach(r, r.head, h)
	_glow(r.head, Vector3(-3.1, 5.5, 2.5), Vector3(0.4, 1.2, 1.6), Color("ff1f1f"), 5.0)
	_glow(r.head, Vector3(2.1, 5.5, 2.5), Vector3(0.4, 1.2, 1.6), Color("ff1f1f"), 5.0)
	return r
