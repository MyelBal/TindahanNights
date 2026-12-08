class_name TierMakeover
extends Node3D
## The new store taken apart for its reveal. The real building is only HIDDEN, never moved: what flies in are copies
## of its boxes, sliced into columns so the store builds itself from left to right. Giving the building back is
## switching visibility on again, so nothing can be left out of place by a skip, an abort or a rebuild.
##
## The store's walls are batched into MultiMeshes (StoreInterior._panel), so there is no node per wall to animate.

const COLUMNS := 6
const TOP_Y := 3.0            # a box centred above this drops from the sky, below it rises from the ground
const RISE := -2.5
const DROP := 2.0
const GROUND_TOP := 0.1       # paving and floor tiles stay: the empty lot the store rises out of
const STEP := 0.19            # seconds between two parts setting off
const PART_SEC := 0.5

var parts: Array[Node3D] = []       # in building order
var signature: Node3D               # Osev's pole sign, PureG's welcome banner, SN's tall facade; null for Dale
var _from: Array[float] = []        # each part's starting height offset
var _hidden: Array[Node3D] = []
var _glow: Array = []               # [column, MultiMeshInstance3D] of the lamps in the copies
var _labels: Array = []             # [column, Label3D] copies of the signs
var _sign_labels: Array[Label3D] = []   # the signature's own words
var _boxes := {}                    # bucket key -> {"glow": bool -> [[Transform3D, Color]]}
var _meshes := {}                   # bucket key -> [MeshInstance3D copies]
var _tier := 2
var _rect := Rect2()
var _pivot := Vector3.ZERO          # the point the signature unrolls from
var _lit_mat: StandardMaterial3D
var _dim_mat: StandardMaterial3D


## Hide the building under `decor` (and the `others` that would float over an empty lot) and make the copies.
## `rect` is the store's footprint (StoreLayout.footprint). Call once; this node sits at the world's origin.
func capture(decor: Node3D, others: Array, rect: Rect2, tier: int) -> void:
	_rect = rect
	_tier = tier
	keep_hidden(others)
	for child in decor.get_children():
		var c := child as Node3D
		if c == null or not c.visible:
			continue
		var leaves: Array = c.find_children("*", "GeometryInstance3D", true, false)
		if c is GeometryInstance3D:
			leaves.append(c)
		var taken: Array[GeometryInstance3D] = []
		for leaf: GeometryInstance3D in leaves:
			if _shown_under(leaf, c) and not _is_ground(leaf):
				taken.append(leaf)
				_take(leaf)
		# The node AND its meshes: the store shows some nodes again every frame (a closed window's shutter), and
		# hiding the node keeps out whatever it adds to them while we play (goods on a shelf).
		for leaf in taken:
			if leaf != c:
				_hide(leaf)
		if not taken.is_empty():
			_hide(c)
	_assemble()
	animate(0.0, 0.0)


## Hide whichever of `nodes` is showing. Called every frame too: the store adds order markers and customers, and shows
## some of them again, while the scene plays.
func keep_hidden(nodes: Array) -> void:
	for n in nodes:
		if n is Node3D and is_instance_valid(n) and (n as Node3D).visible:
			_hide(n)


## Switch the real building back on. Safe to call twice, and after the store rebuilt itself under us.
func restore() -> void:
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()
	visible = false


## When part `i` sets off (seconds after the build starts).
static func part_at(i: int) -> float:
	return float(i) * STEP


## Overshoot ease (TRANS_BACK, ease out), exactly 1 at k = 1.
static func back_out(k: float) -> float:
	var j := clampf(k, 0.0, 1.0) - 1.0
	return 1.0 + 2.70158 * j * j * j + 1.70158 * j * j


## `build` seconds into the building (0 or less: an empty lot), `unroll` 0..1 for a signature that unrolls.
func animate(build: float, unroll: float) -> void:
	for i in parts.size():
		var k := (build - part_at(i)) / PART_SEC
		parts[i].visible = k > 0.0
		parts[i].position.y = _from[i] * (1.0 - back_out(k))
	if signature == null:
		return
	if _tier == 3:   # the pole sign rises with the last parts, then only waits for its light
		var k := (build - part_at(parts.size())) / PART_SEC
		signature.visible = k > 0.0
		signature.position.y = RISE * (1.0 - back_out(k))
		return
	signature.visible = unroll > 0.0
	var s := maxf(0.001, back_out(unroll))
	var scale_v := Vector3(s, 1, 1) if _tier == 4 else Vector3(1, s, 1)
	signature.scale = scale_v
	signature.position = _pivot * (Vector3.ONE - scale_v)


## Lamps and signs of the first `columns` columns are on; the rest are dark.
func light_columns(columns: int) -> void:
	for g in _glow:
		(g[1] as MultiMeshInstance3D).material_override = _lit_mat if int(g[0]) < columns else _dim_mat
	for l in _labels:
		(l[1] as Label3D).visible = int(l[0]) < columns


## The signature's own light: the pole's light box and its name (an unrolled banner or facade is lit as it appears).
func light_signature(on: bool) -> void:
	if signature == null:
		return
	for m: MultiMeshInstance3D in signature.find_children("*", "MultiMeshInstance3D", false, false):
		if m.has_meta("glow"):
			m.material_override = _lit_mat if on else _dim_mat
	for l in _sign_labels:
		l.visible = on


func _hide(n: Node3D) -> void:
	n.visible = false
	if not _hidden.has(n):
		_hidden.append(n)


## Visible, as far up as `top` (whose own visibility the caller has checked).
static func _shown_under(n: Node3D, top: Node3D) -> bool:
	while n != null and n != top:
		if not n.visible:
			return false
		n = n.get_parent() as Node3D
	return true


## The node's place in the world, from the chain of its parents (also right for nodes not yet in the tree).
static func _world_xf(n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## The paving and floors are single slabs. A batch of boxes is always building (and a headless run cannot measure it).
static func _is_ground(leaf: GeometryInstance3D) -> bool:
	if leaf is MultiMeshInstance3D:
		return false
	var box: AABB = _world_xf(leaf) * leaf.get_aabb()
	return box.end.y <= GROUND_TOP


## Is `p` on the outside of the building? Fittings inside are not copied: the walls hide them anyway.
func _outside(p: Vector3) -> bool:
	return p.z > _rect.end.y - 0.3 or p.y > 3.55 or not _rect.grow(-0.3).has_point(Vector2(p.x, p.z))


func _take(leaf: GeometryInstance3D) -> void:
	if leaf is MultiMeshInstance3D:
		var mmi := leaf as MultiMeshInstance3D
		var mat := mmi.material_override as StandardMaterial3D
		var glow := mat != null and mat.emission_enabled
		var mm := mmi.multimesh
		for i in mm.instance_count:
			var xf: Transform3D = _world_xf(mmi) * mm.get_instance_transform(i)
			_add_box(xf.origin, xf.basis.get_scale(), mm.get_instance_color(i) if mm.use_colors else Color.WHITE, glow)
		return
	var p := _world_xf(leaf).origin
	if not _outside(p):
		return
	var copy := leaf.duplicate(0) as GeometryInstance3D
	copy.transform = _world_xf(leaf)
	copy.visible = true
	if copy is Label3D:
		var l := copy as Label3D
		if _is_signature(p):
			_sign_labels.append(l)
		else:
			_labels.append([_column(p.x), l])
	else:
		var key := _key(p, p.y)
		if not _meshes.has(key):
			_meshes[key] = []
		(_meshes[key] as Array).append(copy)


## One box of a batch, cut at the column lines (a wall as wide as the store still builds from left to right).
func _add_box(center: Vector3, size: Vector3, color: Color, glow: bool) -> void:
	if _is_signature(center):
		_put("sig", glow, Transform3D(Basis.from_scale(size), center), color)
		return
	var width := (_rect.size.x + 0.4) / float(COLUMNS)
	var x0 := center.x - size.x * 0.5
	var x1 := center.x + size.x * 0.5
	for i in COLUMNS:
		var lo := x0 if i == 0 else maxf(x0, _rect.position.x - 0.2 + width * i)
		var hi := x1 if i == COLUMNS - 1 else minf(x1, _rect.position.x - 0.2 + width * (i + 1))
		if hi - lo < 0.001:
			continue
		var at := Vector3((lo + hi) * 0.5, center.y, center.z)
		_put(i * 2 + (1 if center.y >= TOP_Y else 0), glow, Transform3D(Basis.from_scale(Vector3(hi - lo, size.y, size.z)), at), color)


func _put(key: Variant, glow: bool, xf: Transform3D, color: Color) -> void:
	if not _boxes.has(key):
		_boxes[key] = {}
	if not (_boxes[key] as Dictionary).has(glow):
		_boxes[key][glow] = []
	(_boxes[key][glow] as Array).append([xf, color])


func _column(x: float) -> int:
	return clampi(int((x - _rect.position.x + 0.2) / ((_rect.size.x + 0.4) / float(COLUMNS))), 0, COLUMNS - 1)


func _key(p: Vector3, y: float) -> int:
	return _column(p.x) * 2 + (1 if y >= TOP_Y else 0)


## The tier's signature, told apart by where the store's builder puts it (StoreInterior._grown_shell and _grown_facade).
func _is_signature(p: Vector3) -> bool:
	var front := _rect.end.y
	match _tier:
		3:
			return p.x > _rect.end.x + 0.3 and p.z > front + 0.5
		4:
			return absf(p.z - (front + 1.57)) < 0.04 and absf(p.x - _rect.get_center().x) < 0.1 and absf(p.y - 2.6) < 0.1
		5:
			return p.y > 4.0 and p.z > front + 0.05 and p.z < front + 0.4
	return false


func _assemble() -> void:
	_lit_mat = StandardMaterial3D.new()
	_lit_mat.vertex_color_use_as_albedo = true
	_lit_mat.vertex_color_is_srgb = true
	_dim_mat = _lit_mat.duplicate() as StandardMaterial3D
	_dim_mat.albedo_color = Color(0.4, 0.4, 0.45)
	_lit_mat.emission_enabled = true
	_lit_mat.emission = Color.WHITE
	_lit_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	_lit_mat.emission_energy_multiplier = 2.5
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	var unit := BoxMesh.new()
	for key in COLUMNS * 2:
		if not _boxes.has(key) and not _meshes.has(key):
			continue
		var part := Node3D.new()
		add_child(part)
		for glow in _boxes.get(key, {}):
			var mmi := _batch(unit, _boxes[key][glow])
			mmi.material_override = _dim_mat if glow else plain
			part.add_child(mmi)
			if glow:
				_glow.append([key / 2, mmi])
		for m: Node3D in _meshes.get(key, []):
			part.add_child(m)
		parts.append(part)
		_from.append(DROP if key % 2 == 1 else RISE)
	if _boxes.has("sig") or not _sign_labels.is_empty():
		signature = Node3D.new()
		add_child(signature)
		var top := 0.0
		for glow in _boxes.get("sig", {}):
			for b in _boxes.sig[glow]:
				var xf: Transform3D = b[0]
				top = maxf(top, xf.origin.y + xf.basis.get_scale().y * 0.5)
			var mmi := _batch(unit, _boxes.sig[glow])
			mmi.material_override = _dim_mat if glow else plain
			if glow:
				mmi.set_meta("glow", true)
			signature.add_child(mmi)
		for l in _sign_labels:
			signature.add_child(l)
		_pivot = Vector3(_rect.get_center().x, top, 0.0)
	for l in _labels:
		add_child(l[1])
	_boxes.clear()
	_meshes.clear()
	light_columns(0)
	light_signature(_tier != 3)


func _batch(unit: Mesh, boxes: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = unit
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi
