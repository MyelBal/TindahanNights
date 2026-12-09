class_name TowerModels
extends RefCounted
## Voxel towers (1/16 m voxels). Level 1 -> 2 grows and adds detail; level 3 EVOLVES into an
## otherworldly form with glowing parts. Returns {root, head, muzzle, spin: Array[Node3D]}.
## `head` turns toward the target, `muzzle` is where shots start, `spin` nodes rotate for flair.

const V := 0.0625


## Signature color of each tower line (trims, runes, studs) before it evolves.
const ACCENT := {"turret": Color("ffd166"), "wizard": Color("c58bff"), "cannon": Color("ff9a4a"), "salt": Color("bff4ff"), "bomb": Color("ff5a3a"),
	"railgun": Color("ffb02e"), "garage": Color("ffb347"), "airfield": Color("8fd3ff"), "barracks": Color("7ee081"), "parol": Color("ff4f6d"), "kampana": Color("d9a441"), "lechon": Color("ff7a1a"), "bakod": Color("c9b26a"), "paputok": Color("ff3b2e")}


## A copy of the (type, level, branch) form. Meshing a tower took 10-20 ms (more on a phone) on every build,
## upgrade and placement preview; now each form is meshed once (ModelTemplates) and copied. The copies share
## meshes and materials, which is safe: towers only change their own nodes (material_override, visible).
static func build(type: String, level: int, branch := "a") -> Dictionary:
	return ModelTemplates.copy_of(_key(type, level, branch), _make.bind(type, level, branch), "root")


## Has ModelTemplates' worker build this form in the background before a build or an upgrade needs it.
static func prebuild(type: String, level: int, branch := "a") -> void:
	ModelTemplates.queue(_key(type, level, branch), _make.bind(type, level, branch))


static func _key(type: String, level: int, branch: String) -> String:
	return "tower:%s:%d:%s" % [type, level, branch]


static func _make(type: String, level: int, branch: String) -> Dictionary:
	var r := _build_body(type, level, branch)
	_plinth(r, type, level, branch)
	return r


## Every tower stands on the same designed base: the steel lift deck it rides up its pad's shaft on
## (TowerLift; user: "revise the base and foundation of the towers"). Flush with the trapdoor's collar when up:
## diamond plate with a hazard-striped edge, a trim in the line's color, four lock clamps at the corners, a
## glowing rune plate at the front and gold level studs (one per level). Evolved forms glow brighter.
const DECK := "Deck"
const DECK_HALF := 11   # voxels: 22 x 22 (1.375 m), inside the hatch's 1.44 m opening (TowerHatch.HOLE)


static func _plinth(r: Dictionary, type: String, level: int, branch: String) -> void:
	var accent: Color = evolve_color(type, branch) if level >= 3 else ACCENT.get(type, Color("ffd166"))
	var deck := Node3D.new()
	deck.name = DECK
	(r.root as Node3D).add_child(deck)
	var m := VoxelMesher.new()
	var steel := Color("4a525c")
	var plate := Color("6b7480")
	var h := DECK_HALF
	for x in range(-h, h):
		for z in range(-h, h):
			var edge := mini(mini(x + h, h - 1 - x), mini(z + h, h - 1 - z))
			for y in range(-4, 0):
				var c := steel.darkened(0.08 * float((x + y + z) % 2))
				if y == -1:
					if edge == 0:
						c = Color("f2c14e") if posmod(x + z, 4) < 2 else Color("22252a")   # hazard stripes
					elif edge == 2:
						c = accent.darkened(0.2)   # the line's trim
					else:
						c = plate.darkened(0.1 if (posmod(x, 3) == 0) != (posmod(z, 3) == 0) else 0.0)   # diamond plate
				m.add(Vector3i(x, y, z), c)
	for sx in [-1, 1]:   # lock clamps: the deck is bolted in place up here
		for sz in [-1, 1]:
			var cx: int = -h + 1 if sx < 0 else h - 3
			var cz: int = -h + 1 if sz < 0 else h - 3
			_box(m, Vector3i(cx, 0, cz), Vector3i(cx + 1, 0, cz + 1), Color("2b3036"))
	_mesh(deck, m)
	_glow(deck, Vector3(0, 0.25, h - 1.5), Vector3(4.0, 0.5, 1.0), accent, 1.5 + level)
	for i in level:
		_glow(deck, Vector3((i - (level - 1) * 0.5) * 2.2, 0.25, -h + 1.5), Vector3(1.1, 0.5, 1.1), Color("ffd166"), 3.0)


## The height of a built model above its deck (metres), for how deep its shaft must be.
static func height(model: Node3D) -> float:
	var top := 0.0
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var box := mi.mesh.get_aabb()
		var rel := model.global_transform.affine_inverse() * mi.global_transform if mi.is_inside_tree() else _rel(model, mi)
		top = maxf(top, (rel * box).end.y)
	return top


static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var tr := Transform3D()
	var p: Node = n
	while p and p != root:
		tr = (p as Node3D).transform * tr
		p = p.get_parent()
	return tr


static func _build_body(type: String, level: int, branch := "a") -> Dictionary:
	var r := {"root": Node3D.new(), "head": null, "muzzle": null, "spin": []}
	if level >= 3 and branch == "b":
		match type:
			"turret": _sniper(r)
			"wizard": _babaylan(r)
			"cannon": _battery(r)
			"bomb": _bomb(r, 3, true)
			"railgun": _kulog(r, 3, true)
			"garage": _garage(r, 3, true)
			"airfield": _airfield(r, 3, true)
			"barracks": _barracks(r, 3, true)
			"parol": _parol(r, 3, true)
			"kampana": _kampana(r, 3, true)
			"lechon": _lechon(r, 3, true)
			"bakod": _bakod(r, 3, true)
			"paputok": _paputok(r, 3, true)
			_: _bawang(r)
		return r
	match type:
		"turret": _turret(r, level)
		"wizard": _wizard(r, level)
		"cannon": _cannon(r, level)
		"bomb": _bomb(r, level, false)
		"railgun": _kulog(r, level, false)
		"garage": _garage(r, level, false)
		"airfield": _airfield(r, level, false)
		"barracks": _barracks(r, level, false)
		"parol": _parol(r, level, false)
		"kampana": _kampana(r, level, false)
		"lechon": _lechon(r, level, false)
		"bakod": _bakod(r, level, false)
		"paputok": _paputok(r, level, false)
		_: _salt(r, level)
	return r


# ------------------------------------------------------------------ helpers

static func _node(parent: Node3D, voxel_pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = voxel_pos * V
	parent.add_child(n)
	return n


static func _mesh(parent: Node3D, m: VoxelMesher) -> void:
	for mesh in m.build_chunks(V, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		parent.add_child(mi)


static func _box(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color, jitter := 0.0) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var col := c
				if jitter > 0.0:
					col = c.darkened(float(hash(Vector3i(x, y, z)) % 100) / 100.0 * jitter)
				m.add(Vector3i(x, y, z), col)


static func _cyl(m: VoxelMesher, r: float, y0: int, y1: int, c: Color, jitter := 0.0) -> void:
	var ri := int(ceil(r))
	for x in range(-ri, ri + 1):
		for z in range(-ri, ri + 1):
			if Vector2(x, z).length() <= r:
				_box(m, Vector3i(x, y0, z), Vector3i(x, y1, z), c, jitter)


## The most a model's glowing part may emit (GLOW_CAP; PALE_CAP for near-white colors). Above it, bloom
## and tonemapping wash any color out to a white blob on the tower (user: "glowing white blobs at the
## towers themselves", every tower).
const GLOW_CAP := 1.8
const PALE_CAP := 1.0


## Emissive glowing box (unshaded) so evolved parts pop at night, colored, never blown out (glow_energy).
static func _glow(parent: Node3D, voxel_pos: Vector3, voxel_size: Vector3, c: Color, energy := 3.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = voxel_size * V
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = glow_energy(c, energy)
	bm.material = mat
	mi.mesh = bm
	mi.position = voxel_pos * V
	parent.add_child(mi)
	return mi


## The emission a glowing part gets: what it asks for, capped (pale colors lower, they blow out first).
static func glow_energy(c: Color, asked: float) -> float:
	return minf(asked, PALE_CAP if c.s < 0.3 else GLOW_CAP)


static func _ring(parent: Node3D, radius: float, y: float, c: Color) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, y, 0)
	parent.add_child(pivot)
	for i in 10:
		var a := TAU * i / 10.0
		_glow(pivot, Vector3(cos(a), 0, sin(a)) * radius / V, Vector3(1.2, 1.2, 1.2), c, 4.0)
	return pivot


# ------------------------------------------------------------------ Turret -> Plasma Gatling

static func _turret(r: Dictionary, level: int) -> void:
	var stone := Color("8d8a83")
	var metal := Color("3a3f4b")
	var base := VoxelMesher.new()
	var h := 5 + level * 2
	_box(base, Vector3i(-6, 0, -6), Vector3i(5, h, 5), stone, 0.15)
	if level >= 2:
		for i in range(-6, 6, 2):
			_box(base, Vector3i(i, h + 1, -7), Vector3i(i, h + 2, -7), Color("c9b27a"))  # sandbags
			_box(base, Vector3i(i, h + 1, 6), Vector3i(i, h + 2, 6), Color("c9b27a"))
	if level == 3:
		_box(base, Vector3i(-6, 0, -6), Vector3i(5, 1, 5), Color("2a2f3a"))
	_mesh(r.root, base)
	var head := _node(r.root, Vector3(0, h + 1, 0))
	var hm := VoxelMesher.new()
	if level < 3:
		_box(hm, Vector3i(-3, 0, -3), Vector3i(2, 4, 2), metal)
		_box(hm, Vector3i(-3, 3, -3), Vector3i(2, 3, 2), Color("c7362f"))
		for bx in ([0] if level == 1 else [-2, 1]):
			_box(hm, Vector3i(bx - 1, 1, 3), Vector3i(bx, 2, 9 + level), Color("1f232b"))
		if level == 2:
			_box(hm, Vector3i(3, 0, -2), Vector3i(4, 2, 1), Color("6b7f3a"))  # ammo box
	else:
		_box(hm, Vector3i(-4, 0, -4), Vector3i(3, 5, 3), Color("20242c"))
		for i in 6:
			var a := TAU * i / 6.0
			var bx := int(round(cos(a) * 2.0))
			var by := 3 + int(round(sin(a) * 2.0))
			_box(hm, Vector3i(bx, by, 4), Vector3i(bx, by, 13), Color("2c313c"))
		_glow(head, Vector3(-0.5, 3, 14), Vector3(6, 6, 0.6), Color("3ff7ff"), 6.0)
		_glow(head, Vector3(-0.5, 6.2, 0), Vector3(8, 0.6, 8), Color("3ff7ff"), 4.0)
		r.spin.append(_ring(r.root, 0.75, (h + 5) * V, Color("3ff7ff")))
	_mesh(head, hm)
	r.head = head
	r.muzzle = _node(head, Vector3(-0.5, 2.5 if level < 3 else 3.0, 12 if level < 3 else 14))


# ------------------------------------------------------------------ Albularyo -> Tesla Albularyo

static func _wizard(r: Dictionary, level: int) -> void:
	var m := VoxelMesher.new()
	var head: Node3D
	if level == 1:
		_cyl(m, 4.5, 0, 16, Color("b08a55"), 0.2)          # bamboo hut tower
		_cyl(m, 6.5, 17, 18, Color("7a5134"))
		for y in range(19, 24):
			_cyl(m, 6.5 - (y - 19) * 1.3, y, y, Color("c9a35b"), 0.2)  # nipa roof
		head = _node(r.root, Vector3(0, 26, 0))
		_glow(head, Vector3.ZERO, Vector3(4, 4, 4), Color("b06bff"), 4.0)
	elif level == 2:
		_cyl(m, 5.5, 0, 26, Color("8d8a83"), 0.2)          # stone tower
		_cyl(m, 7.0, 27, 28, Color("5a4a6a"))
		for y in range(29, 36):
			_cyl(m, 7.0 - (y - 29) * 1.0, y, y, Color("6b3fa0"), 0.15)
		_box(m, Vector3i(5, 14, -1), Vector3i(6, 22, 0), Color("ffd166"))  # banner
		head = _node(r.root, Vector3(0, 39, 0))
		_glow(head, Vector3.ZERO, Vector3(5, 5, 5), Color("c58bff"), 5.0)
		r.spin.append(_ring(head, 0.45, 0.0, Color("c58bff")))
	else:
		# Anito: a carved spirit idol floating above a dark plinth, gold eyes, orbiting runes.
		_cyl(m, 5.0, 0, 3, Color("2a2234"))
		var idol := _node(r.root, Vector3(0, 8, 0))
		var im := VoxelMesher.new()
		_box(im, Vector3i(-4, 0, -3), Vector3i(3, 22, 2), Color("6b4226"), 0.25)
		_box(im, Vector3i(-5, 14, -4), Vector3i(4, 23, 3), Color("7a4c2c"), 0.2)   # big head
		_box(im, Vector3i(-3, 16, 4), Vector3i(2, 17, 4), Color("2b1a10"))        # mouth
		_box(im, Vector3i(-6, 22, -2), Vector3i(5, 24, 1), Color("ffd166"))        # crown band
		_mesh(idol, im)
		_glow(idol, Vector3(-2.5, 20.5, 4.2), Vector3(2, 1.2, 0.4), Color("ffd166"), 6.0)
		_glow(idol, Vector3(1.5, 20.5, 4.2), Vector3(2, 1.2, 0.4), Color("ffd166"), 6.0)
		for i in 4:
			_glow(idol, Vector3(0, 26 + i * 2, 0), Vector3(2.5 - i * 0.5, 2, 2.5 - i * 0.5), Color("7df9ff"), 5.0)
		r.spin.append(_ring(r.root, 0.9, 1.2, Color("ffd166")))
		r.spin.append(_ring(r.root, 0.6, 2.4, Color("7df9ff")))
		head = _node(idol, Vector3(0, 30, 0))
	_mesh(r.root, m)
	r.head = head
	r.muzzle = head


# ------------------------------------------------------------------ Lantaka -> Meteor Caller

## The cannon barrel's resting elevation (radians): about the launch angle of a lob at mid range.
const LOB_PITCH := 0.75


## How high a lobbed ball arcs over a shot of `dist` m (Tower._projectile), and the barrel elevation that
## launches it: the arc's slope at the muzzle.
static func lob_height(dist: float) -> float:
	return clampf(dist * 0.35, 1.0, 4.0)


static func lob_pitch(dist: float) -> float:
	return atan2(lob_height(dist) * PI, maxf(0.5, dist))


static func _cannon(r: Dictionary, level: int) -> void:
	var m := VoxelMesher.new()
	var bronze := Color("b8862f")
	if level == 1:
		_box(m, Vector3i(-5, 0, -5), Vector3i(4, 3, 4), Color("7a5134"))
		for wx in [-6, 5]:
			_box(m, Vector3i(wx, 0, -3), Vector3i(wx, 4, 2), Color("4b3121"))  # wheels
	elif level == 2:
		_box(m, Vector3i(-7, 0, -7), Vector3i(6, 5, 6), Color("8d8a83"), 0.2)
		for x in range(-7, 7, 3):
			_box(m, Vector3i(x, 6, -7), Vector3i(x + 1, 7, -7), Color("8d8a83"))  # battlements
	else:
		_cyl(m, 7.5, 0, 4, Color("1d1b1f"), 0.3)
		for i in 8:
			var a := TAU * i / 8.0
			_box(m, Vector3i(int(cos(a) * 7), 1, int(sin(a) * 7)), Vector3i(int(cos(a) * 7), 3, int(sin(a) * 7)), Color("ff6a1a"))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 5 if level == 1 else (7 if level == 2 else 5), 0))
	var hm := VoxelMesher.new()
	if level < 3:
		# The barrel pivots on its trunnions (r.barrel) and points up the way its ball is lobbed (user: "make
		# the canon also point or aim upwards"); Tower tilts it to each shot's launch angle.
		var length := 10 if level == 1 else 14
		_cyl(hm, 2.2 if level == 1 else 2.8, 0, 0, bronze)
		var barrel := _node(head, Vector3(0, 1.5, 0))
		barrel.rotation.x = -LOB_PITCH
		var bm := VoxelMesher.new()
		for z in range(-3, length):
			for x in range(-2, 3):
				for y in range(0, 4):
					if Vector2(x, y - 1.5).length() <= (2.2 if level == 1 else 2.8) - z * 0.04:
						bm.add(Vector3i(x, y, z), bronze if z % 5 != 0 else bronze.lightened(0.25))
		_mesh(_node(barrel, Vector3(0, -1.5, 0)), bm)
		r.muzzle = _node(barrel, Vector3(0, 0, length))
		r["barrel"] = barrel
	else:
		# Meteor mortar: fat black barrel pointing up-forward with lava cracks.
		for y in range(0, 14):
			for x in range(-4, 5):
				for z in range(-4, 5):
					var rr := Vector2(x, z).length()
					if rr <= 4.2 and rr >= 2.0:
						hm.add(Vector3i(x, y, z + y / 3), Color("26232a") if (x + y) % 4 != 0 else Color("3a2f2a"))
		for y in [3, 7, 11]:
			_glow(head, Vector3(4.3, y, y / 3.0), Vector3(0.5, 1, 3), Color("ff6a1a"), 5.0)
			_glow(head, Vector3(-4.3, y, y / 3.0), Vector3(0.5, 1, 3), Color("ff6a1a"), 5.0)
		_glow(head, Vector3(0, 13.5, 4.5), Vector3(4, 0.4, 4), Color("ffb347"), 6.0)
		r.muzzle = _node(head, Vector3(0, 14, 4.5))
	_mesh(head, hm)
	r.head = head


# ------------------------------------------------------------------ Big Bomb Tower -> Mega Bomb / Cluster Bomb

## A squat stone mortar pit with a big round bomb waiting on top, its fuse glowing; bigger at each level.
## Mega Bomb: a huge red-banded bomb; Cluster Bomb: a ring of little bomblets around the big one.
static func _bomb(r: Dictionary, level: int, cluster: bool) -> void:
	var m := VoxelMesher.new()
	var stone := Color("6e6a63")
	_cyl(m, 5.5 + level, 0, 2 + level, stone, 0.25)
	_box(m, Vector3i(-6 - level, 0, -1), Vector3i(-5 - level, 3 + level, 0), Color("4b3121"))
	_box(m, Vector3i(5 + level, 0, -1), Vector3i(6 + level, 3 + level, 0), Color("4b3121"))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 3 + level, 0))
	var hm := VoxelMesher.new()
	var rad := 3.0 + level * 0.8
	var body := Color("1d1b1f")
	for x in range(-6, 7):
		for y in range(0, 12):
			for z in range(-6, 7):
				if Vector3(x, y - rad, z).length() <= rad:
					var c := body
					if level >= 3 and not cluster and absf(y - rad) < 0.8:
						c = Color("c0302a")   # Mega Bomb's red band
					hm.add(Vector3i(x, y, z), c if (x + y + z) % 5 != 0 else c.lightened(0.08))
	var top := int(rad * 2.0)
	_box(hm, Vector3i(-1, top, -1), Vector3i(0, top + 1, 0), Color("8a8f98"))   # cap
	_mesh(head, hm)
	_glow(head, Vector3(0, top + 2.5, 0), Vector3(0.8, 0.8, 0.8), Color("ffd166") if level < 3 else Color("ff3d2e"), 6.0)
	if cluster:
		for k in 5:
			var a := TAU * k / 5.0
			var bl := VoxelMesher.new()
			for x in range(-2, 3):
				for y in range(0, 4):
					for z in range(-2, 3):
						if Vector3(x, y - 1.5, z).length() <= 1.8:
							bl.add(Vector3i(x, y, z), body)
			var holder := _node(r.root, Vector3(cos(a) * 9.0, 2 + level, sin(a) * 9.0))
			_mesh(holder, bl)
			_glow(holder, Vector3(0, 4.2, 0), Vector3(0.5, 0.5, 0.5), Color("ffd166"), 5.0)
	r.spin.append(_ring(r.root, 0.9 + level * 0.15, 0.6, Color("ff9a4a") if level < 3 else evolve_color("bomb", "b" if cluster else "a")))
	r.head = head
	r.muzzle = _node(head, Vector3(0, top, 0))


# ------------------------------------------------------------------ Asin Shrine -> Holy Spring

static func _salt(r: Dictionary, level: int) -> void:
	var m := VoxelMesher.new()
	if level < 3:
		var w := 5 if level == 1 else 7
		_box(m, Vector3i(-w, 0, -w), Vector3i(w - 1, 4, w - 1), Color("d9cbb0"), 0.15)  # altar
		_cyl(m, 3.0, 5, 6, Color("f7f5ef"))                                              # salt bowl
		for gx in [-w, w - 1]:
			for y in range(7, 13 + level * 2):
				m.add(Vector3i(gx, y, -w), Color("7a5134"))                               # posts
			for y in range(8, 11 + level * 2, 2):
				m.add(Vector3i(gx, y, -w + 1), Color("f3ecd8"))                           # garlic bulbs
		if level == 2:
			for y in range(17, 20):
				_box(m, Vector3i(-w - 1 + (y - 17), y, -w - 1), Vector3i(w - (y - 17), y, w - 1), Color("8c3b2a"))  # roof
	else:
		_cyl(m, 7.0, 0, 3, Color("cfe8ff"), 0.1)       # crystal basin
		_cyl(m, 5.0, 4, 4, Color("e9f7ff"))
		r.spin.append(_ring(r.root, 0.7, 0.5, Color("8fe3ff")))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 8 if level < 3 else 6, 0))
	if level == 3:
		_glow(head, Vector3(0, 0, 0), Vector3(8, 1, 8), Color("8fe3ff"), 5.0)  # glowing water
		for i in 3:
			_glow(head, Vector3(0, 6 + i * 4, 0), Vector3(2.5 - i * 0.6, 3, 2.5 - i * 0.6), Color("bff4ff"), 6.0)
	else:
		_glow(head, Vector3(0, 0, 0), Vector3(3, 0.6, 3), Color("fff8e8"), 1.5)
	r.head = head
	r.muzzle = head


## Signature glow color of an evolved form (burst and UI accents).
static func evolve_color(type: String, branch: String) -> Color:
	if branch == "b":
		return {"turret": Color("9dff6a"), "wizard": Color("ff8a2a"), "cannon": Color("e0412f"), "salt": Color("b6ff8f"), "bomb": Color("ffd166"),
			"railgun": Color("ff8a1e"), "garage": Color("7dff9a"), "airfield": Color("ff8a5a"), "barracks": Color("ffd166"), "parol": Color("fff3b0"), "kampana": Color("ff7a3a"), "lechon": Color("ff3d1a"), "bakod": Color("ff5a5a"), "paputok": Color("ff5a3a")}.get(type, Color.WHITE)
	return {"turret": Color("3ff7ff"), "wizard": Color("7df9ff"), "cannon": Color("ff6a1a"), "salt": Color("8fe3ff"), "bomb": Color("ff3d2e"),
		"railgun": Color("fff06a"), "garage": Color("ffb347"), "airfield": Color("8fd3ff"), "barracks": Color("7ee081"), "parol": Color("ffb347"), "kampana": Color("bff4ff"), "lechon": Color("ffd23a"), "bakod": Color("d9c28a"), "paputok": Color("ffd166")}.get(type, Color.WHITE)


# ------------------------------------------------------------------ Bakod -> Sandbag Wall / Thorn Fence

## The builders' supply yard: a stack of bamboo poles (or sandbags) with a little work light.
static func _bakod(r: Dictionary, level: int, thorn: bool) -> void:
	var m := VoxelMesher.new()
	var bamboo := Color("b5a05a")
	if level >= 3 and not thorn:   # Sandbag Wall: a pile of sandbags
		for y in 4:
			for x in range(-6 + y, 6 - y, 3):
				_box(m, Vector3i(x, y * 3, -3), Vector3i(x + 2, y * 3 + 2, 3), Color("c9b48a").darkened(0.05 * ((x + y) % 2)))
	else:
		for y in 2 + level:
			for z in range(-5, 6, 2):
				_box(m, Vector3i(-7, y * 2, z), Vector3i(6, y * 2 + 1, z), bamboo.darkened(0.06 * ((y + z) % 3)))
		if thorn:
			for z in range(-5, 6, 2):
				_box(m, Vector3i(7, (2 + level) * 2 - 1, z), Vector3i(9, (2 + level) * 2 - 1, z), Color("e8e0c0"))
	_box(m, Vector3i(-8, 0, 6), Vector3i(-8, 10, 6), Color("6b4a2f"))
	_mesh(r.root, m)
	_glow(r.root, Vector3(-8, 11, 6), Vector3(1.2, 1.2, 1.2), Color("ffd166"), 2.0)
	r.head = null
	r.muzzle = _node(r.root, Vector3(0, 6, 0))


# ------------------------------------------------------------------ Lechon Pit -> Inihaw Inferno / Mayon Pit

## A stone pit of glowing coals with two forked posts and a pig on a spit (the muzzle node, which the tower
## turns slowly); the Mayon Pit is a little volcano cone with a lava mouth instead.
static func _lechon(r: Dictionary, level: int, mayon: bool) -> void:
	var m := VoxelMesher.new()
	var stone := Color("5c5650")
	if mayon:
		for y in 14:
			var rad := 10.0 - y * 0.6
			for x in range(-10, 11):
				for z in range(-10, 11):
					var d := Vector2(x, z).length()
					if d <= rad and d > rad - 2.2:
						m.add(Vector3i(x, y, z), Color("6a5f55").lerp(Color("3a3430"), y / 14.0))
		_mesh(r.root, m)
		_glow(r.root, Vector3(0, 13, 0), Vector3(3.5, 0.6, 3.5), Color("ff5a1a"), 5.0)
		var lava := _node(r.root, Vector3(0, 14, 0))
		r.head = null
		r.muzzle = lava
		var light := OmniLight3D.new()
		light.light_color = Color("ff6a2a")
		light.light_energy = 3.0
		light.omni_range = 6.0
		lava.add_child(light)
		return
	for x in range(-7, 7):   # the pit's stone rim
		for z in range(-5, 5):
			if x == -7 or x == 6 or z == -5 or z == 4:
				for y in 3:
					m.add(Vector3i(x, y, z), stone.darkened(0.1 * float((x + z + y) % 2)))
	for x in [-8, 7]:   # forked posts
		_box(m, Vector3i(x, 0, 0), Vector3i(x, 9, 0), Color("6b4a2f"))
	_box(m, Vector3i(-8, 9, 0), Vector3i(7, 9, 0), Color("8a8f96"))   # the spit
	_mesh(r.root, m)
	_glow(r.root, Vector3(-0.5, 1.5, -0.5), Vector3(12, 0.6, 8), Color("ff5a1a") if level < 3 else Color("ffd23a"), 2.0 + level)
	var pig := _node(r.root, Vector3(0, 9, 0))
	var pm := VoxelMesher.new()
	var skin := Color("b5622a").lerp(Color("7a3a14"), 0.15 * level)
	for x in range(-6, 6):
		for y in range(-3, 4):
			for z in range(-3, 4):
				if Vector3((x + 0.5) / 6.0, y / 3.2, z / 3.2).length() <= 1.0:
					pm.add(Vector3i(x, y, z), skin.lightened(0.12 if y > 1 else 0.0))
	pm.add(Vector3i(6, 0, 0), Color("e8384f"))   # an apple in its mouth
	_mesh(pig, pm)
	var light := OmniLight3D.new()
	light.light_color = Color("ff7a2a")
	light.light_energy = 1.5 + level * 0.5
	light.omni_range = 4.0 + level
	light.position = Vector3(0, -0.4, 0)
	pig.add_child(light)
	r.head = null
	r.muzzle = pig


# ------------------------------------------------------------------ Kampanaryo -> Angelus / Bells of Balangiga

## An adobe belfry (coral-stone blocks) with an open arched top and a bronze bell hanging in it (the muzzle
## node, which swings when it rings); taller each level; the Bells of Balangiga hang three bells.
static func _kampana(r: Dictionary, level: int, balangiga: bool) -> void:
	var m := VoxelMesher.new()
	var adobe := Color("c9b28a")
	var h := 14 + level * 4
	_box(m, Vector3i(-5, 0, -5), Vector3i(4, h, 4), adobe, 0.12)
	_box(m, Vector3i(-6, h + 1, -6), Vector3i(5, h + 1, 5), adobe.darkened(0.15))
	for c in [Vector2i(-5, -5), Vector2i(3, -5), Vector2i(-5, 3), Vector2i(3, 3)]:   # belfry pillars
		_box(m, Vector3i(c.x, h + 2, c.y), Vector3i(c.x + 1, h + 11, c.y + 1), adobe)
	_box(m, Vector3i(-6, h + 12, -6), Vector3i(5, h + 12, 5), adobe.darkened(0.15))
	for y in 6:   # tiled pyramid roof
		_box(m, Vector3i(-6 + y, h + 13 + y, -6 + y), Vector3i(5 - y, h + 13 + y, 5 - y), Color("a8452e").darkened(0.04 * y))
	_box(m, Vector3i(0, h + 19, 0), Vector3i(0, h + 23, 0), Color("d9a441"))   # cross
	_box(m, Vector3i(-1, h + 21, 0), Vector3i(1, h + 21, 0), Color("d9a441"))
	for x in range(-2, 2):   # a little arched window
		for y in range(h - 6, h - 2):
			m.remove(Vector3i(x, y, 4))
	_mesh(r.root, m)
	var bell := _node(r.root, Vector3(0, h + 11, 0))
	var bm := VoxelMesher.new()
	var bronze := Color("b8862b") if not balangiga else Color("8a6a3e")
	for x0 in ([-3, 3] if balangiga else []) + [0]:
		for y in range(0, 7):
			var rad := 1.2 + y * 0.45
			for x in range(-4, 5):
				for z in range(-4, 5):
					if Vector2(x, z).length() <= rad:
						bm.add(Vector3i(x + x0 * 3, -y, z), bronze.lightened(0.15 if y == 6 else 0.0))
	_mesh(bell, bm)
	_glow(bell, Vector3(0, -6.5, 0), Vector3(4, 0.6, 4), evolve_color("kampana", "b" if balangiga else "a") if level >= 3 else Color("ffd166"), 1.5 + level)
	r.head = null
	r.muzzle = bell


# ------------------------------------------------------------------ Paputok Rack -> Dragon Dance / Judas Belt

## A red lacquered rack (two posts, a crossbar with gold caps) hung with firecracker strings, one more per
## level; the Dragon Dance has a gold-and-red dragon head on top, the Judas Belt one long belt looped over a
## taller frame. The muzzle is the crossbar, where the lit string leaves.
static func _paputok(r: Dictionary, level: int, belt: bool) -> void:
	var m := VoxelMesher.new()
	var lacquer := Color("9e1f1a")
	var gold := Color("d9a441")
	var h := 16 + level * 3 + (4 if belt else 0)
	_box(m, Vector3i(-7, 0, -3), Vector3i(6, 1, 2), Color("6b3b23"), 0.1)   # wooden foot
	for x in [-6, 5]:   # posts with gold caps
		_box(m, Vector3i(x, 2, -1), Vector3i(x, h, 0), lacquer, 0.08)
		_box(m, Vector3i(x - 1, h + 1, -2), Vector3i(x + 1, h + 1, 1), gold)
	_box(m, Vector3i(-6, h - 1, -1), Vector3i(5, h, 0), lacquer.lightened(0.1))   # crossbar
	var strings := 2 + level + (3 if belt else 0)
	for i in strings:
		var x := -4 + int(round(i * 8.0 / maxf(strings - 1, 1)))
		var length := 8 + (i % 2) * 3 + (4 if belt else 0)
		for y in range(h - 2 - length, h - 1):
			var red := Color("e0302a") if (y + i) % 2 == 0 else Color("c22520")
			m.add(Vector3i(x, y, 0), red)
			if (y - h) % 3 == 0:
				m.add(Vector3i(x, y, 1), gold)   # the paper bands
	if level >= 3 and not belt:   # Dragon Dance: a dragon head on the crossbar
		_box(m, Vector3i(-3, h + 1, -2), Vector3i(2, h + 5, 2), Color("d62b22"), 0.08)
		_box(m, Vector3i(-2, h + 2, 3), Vector3i(1, h + 3, 4), gold)   # snout
		_box(m, Vector3i(-4, h + 6, -1), Vector3i(-3, h + 8, 0), gold)   # horns
		_box(m, Vector3i(2, h + 6, -1), Vector3i(3, h + 8, 0), gold)
	_mesh(r.root, m)
	var tip := _node(r.root, Vector3(0, h + 1, 0))
	var accent := evolve_color("paputok", "b" if belt else "a") if level >= 3 else Color("ffb347")
	_glow(tip, Vector3(0, 0, 1.2), Vector3(1.2, 0.6, 0.6), accent, 1.0 + level * 0.3)   # a lit fuse
	if level >= 3 and not belt:
		_glow(r.root, Vector3(-1.5, h + 4.5, 2.6), Vector3(0.6, 0.6, 0.4), Color("ffd166"), 1.6)   # eyes
		_glow(r.root, Vector3(1.5, h + 4.5, 2.6), Vector3(0.6, 0.6, 0.4), Color("ffd166"), 1.6)
	r.head = null
	r.muzzle = tip


# ------------------------------------------------------------------ Parol Beacon -> Grand Parol / Star of Bethlehem

## A bamboo pole with a five-point star lantern (capiz red and gold) and paper tails; it grows and gets a
## second ring of points at level 3; the Star of Bethlehem is a big white-gold star. The star turns slowly.
static func _parol(r: Dictionary, level: int, star: bool) -> void:
	var m := VoxelMesher.new()
	var h := 18 + level * 3
	_box(m, Vector3i(0, 0, 0), Vector3i(0, h, 0), Color("b08a55"))
	_box(m, Vector3i(-1, 0, -1), Vector3i(1, 1, 1), Color("8a6a3e"))
	_mesh(r.root, m)
	var lantern := _node(r.root, Vector3(0, h + 7 + level, 0))
	var sm := VoxelMesher.new()
	var outer := 6.0 + level * 1.5 + (3.0 if star else 0.0)
	var inner := outer * 0.45
	var body := Color("fff3b0") if star else Color("e8384f")
	var rim := Color("ffd166")
	var n := int(ceil(outer))
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			var p := Vector2(x, y)
			var a := fposmod(atan2(p.x, p.y), TAU / 5.0) / (TAU / 5.0)   # 0..1 across one point
			var lim := lerpf(inner, outer, absf(a - 0.5) * 2.0)
			var d := p.length()
			if d <= lim:
				var c := rim if d > lim - 1.2 else body.lightened(0.15 * (1.0 - d / outer))
				for z in [-1, 0]:
					sm.add(Vector3i(x, y, z), c)
	for k in 3:   # paper tails
		var tx := -2 + k * 2
		_box(sm, Vector3i(tx, -n - 6 - k, 0), Vector3i(tx, -n, 0), [Color("ffd166"), Color("e8384f"), Color("4fb3ff")][k])
	_mesh(lantern, sm)
	_glow(lantern, Vector3(0, 0, 0.5), Vector3(outer * 0.9, outer * 0.9, 0.4), Color("ffe08a") if star else Color("ff6b6b"), 2.0 + level)
	var light := OmniLight3D.new()
	light.light_color = Color("fff1c2") if star else Color("ff9a8a")
	light.light_energy = 1.2 + level * 0.5
	light.omni_range = 3.0 + level
	lantern.add_child(light)
	r.spin.append(lantern)
	r.head = null
	r.muzzle = lantern


# ------------------------------------------------------------------ Tanod Outpost -> Tanod Squad / Bayanihan Brigade

## A bamboo barangay outpost (a kubo on stilts) with a TANOD flag; bigger at each level.
static func _barracks(r: Dictionary, level: int, brigade: bool) -> void:
	var m := VoxelMesher.new()
	var bamboo := Color("b08a55")
	for p in [Vector2i(-5, -5), Vector2i(4, -5), Vector2i(-5, 4), Vector2i(4, 4)]:
		_box(m, Vector3i(p.x, 0, p.y), Vector3i(p.x, 6, p.y), bamboo, 0.2)
	_box(m, Vector3i(-6, 6, -6), Vector3i(5, 6, 5), Color("8a6a3e"))
	_box(m, Vector3i(-5, 7, -5), Vector3i(4, 11 + level, 4), Color("c9a46a"), 0.15)      # woven walls
	for y in range(0, 4 + level):
		_box(m, Vector3i(-6 + y, 12 + level + y, -6), Vector3i(5 - y, 12 + level + y, 5), Color("6b8f3a").darkened(0.05 * y))   # nipa roof
	_box(m, Vector3i(5, 0, -6), Vector3i(5, 18 + level, -6), Color("6b4a2f"))           # flagpole
	_mesh(r.root, m)
	_glow(r.root, Vector3(7, 16 + level, -6), Vector3(4, 2.5, 0.3), Color("7ee081") if not brigade else Color("ffd166"), 2.0)   # TANOD flag
	r.head = null
	r.muzzle = _node(r.root, Vector3(0, 8, 0))


# ------------------------------------------------------------------ Air Base -> Sky Lancers / Bomber Wing

## A short runway with blinking lights and a little control tower with a radar dish that turns.
static func _airfield(r: Dictionary, level: int, bomber: bool) -> void:
	var m := VoxelMesher.new()
	_box(m, Vector3i(-3, 0, -9), Vector3i(2, 0, 8), Color("3a3f4b"))                 # runway
	for z in range(-8, 8, 3):
		_box(m, Vector3i(0, 1, z), Vector3i(0, 1, z + 1), Color("f4f4f4"))            # center line
	_box(m, Vector3i(4, 0, -3), Vector3i(8, 10 + level * 2, 2), Color("d9d4c7"), 0.1)   # control tower
	_box(m, Vector3i(3, 11 + level * 2, -4), Vector3i(9, 13 + level * 2, 3), Color("8fd3ff"))   # glass cab
	_mesh(r.root, m)
	var c: Color = Color("ff8a5a") if bomber else Color("8fd3ff")
	for z in [-8, 8]:
		_glow(r.root, Vector3(-3, 1.2, z), Vector3(0.8, 0.8, 0.8), c, 4.0)
		_glow(r.root, Vector3(2, 1.2, z), Vector3(0.8, 0.8, 0.8), c, 4.0)
	var dish := _node(r.root, Vector3(6, 14 + level * 2, 0))
	var dm := VoxelMesher.new()
	_box(dm, Vector3i(-3, 0, 0), Vector3i(2, 2, 0), Color("c9ced6"))
	_mesh(dish, dm)
	r.spin.append(dish)
	r.head = null
	r.muzzle = _node(r.root, Vector3(0, 2, 0))


# ------------------------------------------------------------------ Jeepney Garage -> Tangke / Monster Jeep

## A little cinder-block garage with a striped roll-up door and a GARAHE sign; it grows a second bay at
## level 2; evolved, an armored hangar (Tangke) or a big painted jeepney depot (Monster Jeep).
static func _garage(r: Dictionary, level: int, monster: bool) -> void:
	var block := Color("9a948a") if level < 3 else (Color("5b6340") if not monster else Color("3a7bd5"))
	var m := VoxelMesher.new()
	var w := 6 + level
	_box(m, Vector3i(-w, 0, -6), Vector3i(w - 1, 9 + level, 5), block, 0.12)
	_box(m, Vector3i(-w - 1, 10 + level, -7), Vector3i(w, 10 + level, 6), Color("b8562e") if level < 3 else Color("2b2f37"))   # roof
	for x in range(-w + 1, w - 1):
		for y in range(1, 8):
			if (y + 1) % 2 == 0:
				m.add(Vector3i(x, y, 6), Color("d8352f") if level < 3 else Color("ffd166"))   # roll-up door stripes
			else:
				m.add(Vector3i(x, y, 6), Color("e8e4da"))
	_mesh(r.root, m)
	_glow(r.root, Vector3(0, 9.5 + level, 6.6), Vector3(7, 1.6, 0.4), Color("ffb347") if not monster else Color("7dff9a"), 2.5 + level)
	var head := _node(r.root, Vector3(0, 4, 6))
	r.head = null
	r.muzzle = head


# ------------------------------------------------------------------ Kulog Coil -> Storm Lance / Forked Kulog

const KULOG_AMBER_BY_LV := {1: Color("ffb02e"), 2: Color("ffc93a"), 3: Color("fff06a"), 4: Color("ff9a2e")}   # by Tower._fx_lv


## An iron column on four splayed braces, wound with copper coils that glow amber between the turns (more
## and brighter by level). On top a turning drum with a copper lance and a crackling orb at its tip. Storm
## Lance: taller, a crown of gilt spikes and a bigger orb. Forked Kulog: a three-pronged fork, an orb on each.
static func _kulog(r: Dictionary, level: int, forked: bool) -> void:
	var iron := Color("3b3f46")
	var dark := Color("23252b")
	var copper := Color("b8732e")
	var gilt := Color("d9a441")
	var amber: Color = KULOG_AMBER_BY_LV[4 if forked else clampi(level, 1, 3)]   # level 0: the build preview
	var m := VoxelMesher.new()
	var h := 9 + level * 2
	_cyl(m, 6.0, 0, 1, dark)
	for sx in [-1, 1]:          # four iron braces, splayed out from the column's foot
		for sz in [-1, 1]:
			for y in 5:
				var p := Vector3i(sx * (7 - y), y, sz * (7 - y))
				_box(m, Vector3i(mini(p.x, p.x + sx), y, mini(p.z, p.z + sz)), Vector3i(maxi(p.x, p.x + sx), y, maxi(p.z, p.z + sz)), iron)
	_cyl(m, 3.0, 1, h, iron, 0.1)
	for y in range(3, h - 1, 2):
		_cyl(m, 4.2, y, y, copper, 0.15)                                                   # the coils
	_mesh(r.root, m)
	for y in range(4, h - 1, 4 if level == 1 else 2):   # amber light through the gaps between the turns, four sides
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var at := Vector3(d.x * 3.6 + 0.5, float(y) + 0.5, d.y * 3.6 + 0.5)
			var sz := Vector3(0.5, 0.7, 2.2) if d.x != 0.0 else Vector3(2.2, 0.7, 0.5)
			_glow(r.root, at, sz, amber, 1.2 + 0.3 * level)
	var head := _node(r.root, Vector3(0, h + 1, 0))
	var hm := VoxelMesher.new()
	_cyl(hm, 3.5, 0, 3, dark)                                                              # the drum
	_cyl(hm, 2.5, 4, 4, copper)
	var tips: Array[Vector3] = []
	if forked:
		for k in 3:
			var x := (k - 1) * 4
			_box(hm, Vector3i(x - 1, 1, 4), Vector3i(x, 1, 11), copper)
			_box(hm, Vector3i(x - 1, 2, 9), Vector3i(x, 2, 10), gilt)
			tips.append(Vector3(x - 0.5, 1.5, 12.5))
		_box(hm, Vector3i(-5, 1, 3), Vector3i(4, 2, 4), copper)                            # the fork's yoke
	else:
		var length := 6 + level * 2
		_box(hm, Vector3i(-1, 1, 3), Vector3i(0, 2, 3 + length), copper)                   # the lance
		for z in range(5, 3 + length, 3):
			_box(hm, Vector3i(-2, 1, z), Vector3i(1, 2, z), dark)                         # its insulators
		tips.append(Vector3(-0.5, 1.5, 4.5 + length))
		if level >= 3:
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_box(hm, Vector3i(sx * 2 - (1 if sx < 0 else 0), 5, sz * 2 - (1 if sz < 0 else 0)), Vector3i(sx * 2 - (1 if sx < 0 else 0), 8, sz * 2 - (1 if sz < 0 else 0)), gilt)   # the crown
	_mesh(head, hm)
	var orb := 1.4 if forked else (1.6 + (0.6 if level >= 3 else 0.0))
	for t in tips:
		_glow(head, t, Vector3(orb, orb, orb), amber, 1.6 + 0.2 * level)
	_glow(head, Vector3(-0.5, 2.0, 3.6), Vector3(5.0, 1.0, 0.4), amber, 1.4)            # the drum's slit
	r.head = head
	r.muzzle = _node(head, tips[1] if forked else tips[0])
	if level >= 2:
		r.spin.append(_ring(r.root, 0.65, (h - 1) * V, amber))


# ------------------------------------------------------------------ Evolve branch B

## Sumpit Sniper: a tall bamboo lookout with one very long blowgun and a green-lit scope.
static func _sniper(r: Dictionary) -> void:
	var m := VoxelMesher.new()
	for p in [Vector2i(-4, -4), Vector2i(3, -4), Vector2i(-4, 3), Vector2i(3, 3)]:
		_box(m, Vector3i(p.x, 0, p.y), Vector3i(p.x, 18, p.y), Color("b08a55"), 0.2)   # bamboo stilts
	for y in [6, 12]:
		_box(m, Vector3i(-4, y, -4), Vector3i(3, y, -4), Color("8a6a3e"))
		_box(m, Vector3i(-4, y, 3), Vector3i(3, y, 3), Color("8a6a3e"))
	_box(m, Vector3i(-6, 19, -6), Vector3i(5, 20, 5), Color("7a5134"))                  # platform
	for y in range(26, 30):
		_box(m, Vector3i(-7 + (y - 26), y, -7 + (y - 26)), Vector3i(6 - (y - 26), y, 6 - (y - 26)), Color("c9a35b"), 0.2)  # nipa roof
	for c in [Vector2i(-6, -6), Vector2i(5, -6), Vector2i(-6, 5), Vector2i(5, 5)]:
		_box(m, Vector3i(c.x, 21, c.y), Vector3i(c.x, 25, c.y), Color("7a5134"))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 22, 0))
	var hm := VoxelMesher.new()
	_box(hm, Vector3i(-2, 0, -2), Vector3i(1, 2, 1), Color("3a3f4b"))
	_box(hm, Vector3i(-1, 1, 2), Vector3i(0, 1, 22), Color("d6b46a"))                     # blowgun
	for z in range(4, 22, 5):
		_box(hm, Vector3i(-1, 1, z), Vector3i(0, 1, z), Color("7a5134"))
	_box(hm, Vector3i(-1, 3, 0), Vector3i(0, 4, 6), Color("20242c"))                       # scope
	_mesh(head, hm)
	_glow(head, Vector3(-0.5, 3.5, 6.4), Vector3(1.6, 1.6, 0.4), Color("9dff6a"), 6.0)
	_glow(head, Vector3(-0.5, 1.5, 22.5), Vector3(1.2, 1.2, 0.6), Color("9dff6a"), 5.0)
	r.spin.append(_ring(r.root, 0.55, 20.5 * V, Color("9dff6a")))
	r.head = head
	r.muzzle = _node(head, Vector3(-0.5, 1.5, 23))


## Babaylan Flame: a red-roofed shrine tower crowned with a floating fire and two ember rings.
static func _babaylan(r: Dictionary) -> void:
	var m := VoxelMesher.new()
	_cyl(m, 5.5, 0, 22, Color("6e5a4c"), 0.25)
	for y in range(4, 22, 6):
		_cyl(m, 5.8, y, y, Color("b8862f"))                                              # gold bands
	_cyl(m, 7.5, 23, 24, Color("3b2220"))
	for y in range(25, 31):
		_cyl(m, 7.5 - (y - 25) * 1.2, y, y, Color("a8322a"), 0.15)                        # red roof
	_box(m, Vector3i(5, 10, -1), Vector3i(6, 18, 0), Color("ff8a2a"))                     # banner
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 36, 0))
	_glow(head, Vector3.ZERO, Vector3(5, 5, 5), Color("ff8a2a"), 6.0)
	_glow(head, Vector3(0, 4, 0), Vector3(3, 4, 3), Color("ffd166"), 6.0)
	_glow(head, Vector3(0, 7.5, 0), Vector3(1.4, 3, 1.4), Color("fff1b0"), 6.0)
	r.spin.append(_ring(head, 0.5, 0.0, Color("ff8a2a")))
	r.spin.append(_ring(r.root, 0.75, 1.0, Color("ffd166")))
	r.head = head
	r.muzzle = head


## Vulcan (was Lantaka Battery): a stone fort with three molten bronze barrels side by side and red-hot bands.
static func _battery(r: Dictionary) -> void:
	var m := VoxelMesher.new()
	var bronze := Color("b8862f")
	_box(m, Vector3i(-8, 0, -8), Vector3i(7, 6, 7), Color("6e6a63"), 0.25)
	for x in range(-8, 8, 3):
		_box(m, Vector3i(x, 7, -8), Vector3i(x + 1, 8, -8), Color("6e6a63"))
		_box(m, Vector3i(x, 7, 7), Vector3i(x + 1, 8, 7), Color("6e6a63"))
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 8, 0))
	var hm := VoxelMesher.new()
	_box(hm, Vector3i(-8, 0, -4), Vector3i(7, 2, 3), Color("4b3121"))                    # carriage
	for bx in [-5, 0, 5]:
		for z in range(-3, 14):
			for x in range(-2, 3):
				for y in range(3, 7):
					if Vector2(x, y - 4.5).length() <= 2.1:
						hm.add(Vector3i(bx + x, y, z), bronze if z % 4 != 0 else bronze.lightened(0.25))
	_mesh(head, hm)
	for bx in [-5, 0, 5]:
		_glow(head, Vector3(bx, 4.5, 14.2), Vector3(2.4, 2.4, 0.4), Color("e0412f"), 5.0)
		_glow(head, Vector3(bx, 7.2, 4), Vector3(1.0, 0.4, 3), Color("ff6a1a"), 4.0)
	r.head = head
	r.muzzle = _node(head, Vector3(0, 4.5, 14))


## Bawang Ward: a wide garlic-braid altar with a big ring of glowing bulbs circling it.
static func _bawang(r: Dictionary) -> void:
	var m := VoxelMesher.new()
	_box(m, Vector3i(-8, 0, -8), Vector3i(7, 3, 7), Color("d9cbb0"), 0.15)
	_cyl(m, 3.5, 4, 5, Color("f7f5ef"))
	for c in [Vector2i(-8, -8), Vector2i(7, -8), Vector2i(-8, 7), Vector2i(7, 7)]:
		for y in range(4, 20):
			m.add(Vector3i(c.x, y, c.y), Color("7a5134"))
		for y in range(6, 19, 2):
			m.add(Vector3i(c.x + (1 if c.x < 0 else -1), y, c.y), Color("f3ecd8"))     # garlic braids
	_mesh(r.root, m)
	var head := _node(r.root, Vector3(0, 7, 0))
	_glow(head, Vector3.ZERO, Vector3(5, 1, 5), Color("b6ff8f"), 4.0)
	_glow(head, Vector3(0, 4, 0), Vector3(2.5, 3, 2.5), Color("f3ecd8"), 3.0)
	r.spin.append(_ring(r.root, 1.3, 0.9, Color("f3ecd8")))
	r.spin.append(_ring(r.root, 1.0, 1.5, Color("b6ff8f")))
	r.head = head
	r.muzzle = head
