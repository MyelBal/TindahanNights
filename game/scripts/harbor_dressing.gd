class_name HarborDressing
extends Node3D
## Harbor town's look (TownRules "harbor", docs/STAGES.md): the barangay's ground, lanes and pads stay as they
## are (so creature paths, tower pads and the baked navigation stay valid, and a move mid-session needs no
## rebuild), and this dresses them: jade ridge caps and shop signs with red lanterns on the neighbors' houses,
## strings of paper lanterns on poles, and night-market stalls. World adds it while the town is the harbor.
##
## Everything stands only where the barangay's own trees may (TownBuilder's checks) and clear of every tower
## pad, house, prop and creature entrance; tests check the spots.

const S := TownBuilder.S
const POLE_H := 4.2            # meters
const LANTERN_STEP := 1.1      # meters between lanterns on a string
const STRING_MAX := 13.0       # poles further apart than this get no string between them
const STALL_SIZE := Vector2(2.4, 1.6)   # meters (x along the counter, z deep)
const LANTERN_RED := Color("b8281f")
const LANTERN_GLOW := 0.8      # under TowerModels.GLOW_CAP: a lantern glows, it does not bloom white
const JADE := Color("3f8f6b")
const SIGN_RED := Color("a3221d")
const SIGN_GOLD := Color("e9b949")
const AWNINGS := [[Color("c0392b"), Color("f3ead8")], [Color("2f6f73"), Color("f3ead8")], [Color("d98e1f"), Color("5a2b1b")]]

static var _pads := PackedVector3Array()   # LaneMap.pad_candidates(), computed once (spot_ok runs ~2800 times)
var _m := VoxelMesher.new()
var _lanterns: Array[Transform3D] = []
var _ropes: Array[Transform3D] = []


## Whether a dressing piece of radius `r` (meters) may stand at `p` (meters, x/z): where a barangay tree may,
## and clear of tower pads, houses, the shed, the props and the trees and rocks themselves.
static func spot_ok(p: Vector2, r: float) -> bool:
	var lim := TownBuilder.HALF * S - TownBuilder.FENCE_INSET - 1.0 - r
	if absf(p.x) > lim or absf(p.y) > lim:
		return false
	var v := Vector2i(roundi(p.x / S), roundi(p.y / S))
	if LaneMap.dist_to_lanes(Vector3(p.x, 0, p.y)) < 2.2 + r or TownBuilder._on_lot(p, 1.5 + r):
		return false
	if not TownBuilder._entrance_clear(v) or TownBuilder._on_plaza(v):
		return false
	if _pads.is_empty():
		_pads = LaneMap.pad_candidates()
	for pad in _pads:
		if Vector2(pad.x, pad.z).distance_to(p) < 1.6 + r:
			return false
	for h in TownBuilder.HOUSES:
		var o: Vector3i = h.origin
		var sz: Vector3i = h.size
		if Rect2(Vector2(o.x, o.z) * S, Vector2(sz.x, sz.z + 4) * S).grow(1.0 + r).has_point(p):   # + the porch
			return false
	if TownBuilder.shed_rect().grow(1.0 + r).has_point(p):
		return false
	var lo := TownBuilder.LAUNDRY_ORIGIN
	if Rect2(Vector2(lo.x, lo.z) * S, Vector2(TownBuilder.LAUNDRY_LENGTH, 1) * S).grow(1.0 + r).has_point(p):
		return false
	for prop in [Vector2i(58, 40), Vector2i(-60, 40), Vector2i(-70, 30), Vector2i(46, 50), Vector2i(-70, 48)]:
		if (Vector2(prop) * S).distance_to(p) < 2.5 + r:
			return false
	for t in TownBuilder.TREES + TownBuilder.ROCKS:
		if (Vector2(t) * S).distance_to(p) < 1.6 + r:
			return false
	return true


## Spots on a 1 m grid that pass spot_ok(r), each at least `spacing` from the ones before, nearest the store
## first; at most `limit`. Deterministic, so both players dress the town the same.
static func pick_spots(r: float, spacing: float, limit: int) -> Array[Vector2]:
	var cand: Array[Vector2] = []
	var half := int(TownBuilder.HALF * S)
	for x in range(-half, half + 1):
		for z in range(-half, half + 1):
			cand.append(Vector2(x, z))
	var store := StoreLayout.PLAZA.get_center()
	cand.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		var da := a.distance_squared_to(store)
		var db := b.distance_squared_to(store)
		return da < db if da != db else (a.x < b.x if a.x != b.x else a.y < b.y))
	var out: Array[Vector2] = []
	for c in cand:
		if out.size() >= limit:
			break
		var far := true
		for o in out:
			if o.distance_to(c) < spacing:
				far = false
				break
		if far and spot_ok(c, r):
			out.append(c)
	return out


static func stall_spots() -> Array[Vector2]:
	return pick_spots(maxf(STALL_SIZE.x, STALL_SIZE.y) * 0.5 + 0.4, 7.0, 5)


static func pole_spots(stalls: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in pick_spots(0.3, 6.0, 26):
		var clear := true
		for st in stalls:
			if st.distance_to(p) < 2.6:
				clear = false
		if clear:
			out.append(p)
	return out


## Pairs of poles a lantern string hangs between: each pole to its nearest neighbor (and the next nearest
## when that is close too), never longer than STRING_MAX; no pair twice.
static func strings(poles: Array[Vector2]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in poles.size():
		var near: Array = []
		for j in poles.size():
			if j != i and poles[i].distance_to(poles[j]) <= STRING_MAX:
				near.append(j)
		near.sort_custom(func(a: int, b: int) -> bool: return poles[i].distance_to(poles[a]) < poles[i].distance_to(poles[b]))
		for j in near.slice(0, 2):
			var pair := Vector2i(mini(i, j), maxi(i, j))
			if not out.has(pair):
				out.append(pair)
	return out


func build() -> void:
	name = "HarborDressing"
	for h in TownBuilder.HOUSES:
		_house_dress(h.origin, h.size)
	var stalls := stall_spots()
	for i in stalls.size():
		_stall(stalls[i], i)
	var poles := pole_spots(stalls)
	for p in poles:
		_pole(p)
	for pr in strings(poles):
		_string(poles[pr.x], poles[pr.y])
	for mesh in _m.build_chunks(S, 32):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		add_child(mi)
	_multi(_lanterns, Vector3(0.16, 0.2, 0.16), LANTERN_RED, LANTERN_GLOW)
	_multi(_ropes, Vector3(0.03, 0.03, 1.0), Color("3a2a20"), 0.0)


## A jade ridge cap with upturned red ends on the roof, a red shop sign with a gold border over the door and
## a lantern at each front corner of the eaves.
func _house_dress(o: Vector3i, size: Vector3i) -> void:
	var over := 2
	var layers := (mini(size.x, size.z) + 2 * over + 1) / 2
	var ridge_y := size.y + layers
	var mz := o.z + (size.z - 1) / 2
	for x in range(-over, size.x + over):
		_m.add(Vector3i(o.x + x, ridge_y, mz), JADE.darkened(0.1 if posmod(x, 2) == 0 else 0.0))
	for end in [o.x - over - 1, o.x + size.x + over]:
		_m.add(Vector3i(end, ridge_y, mz), SIGN_RED)
		_m.add(Vector3i(end, ridge_y + 1, mz), SIGN_RED)   # the tails curl up
	var fz := o.z + size.z
	var mid := o.x + size.x / 2
	for x in range(-4, 5):
		for y in range(7, 10):
			var rim := absi(x) == 4 or y == 7 or y == 9
			_m.add(Vector3i(mid + x, y, fz), SIGN_GOLD if rim else SIGN_RED)
	for x in [-2, 0, 2]:
		_m.add(Vector3i(mid + x, 8, fz + 1), SIGN_GOLD)   # the characters, as gold marks
	for x in [o.x - 1, o.x + size.x]:
		_lanterns.append(Transform3D(Basis(), Vector3(x + 0.5, size.y - 1.2, fz + 0.5) * S))


## A night-market stall: four posts, a counter with goods, a striped awning and a lantern; it faces the road.
func _stall(p: Vector2, k: int) -> void:
	var front := 1 if p.y < TownBuilder.road_z(p.x) else -1
	var hx := int(STALL_SIZE.x / S / 2.0)
	var hz := int(STALL_SIZE.y / S / 2.0)
	var c := Vector3i(roundi(p.x / S), 0, roundi(p.y / S))
	var stripes: Array = AWNINGS[k % AWNINGS.size()]
	for px in [-hx, hx - 1]:
		for pz in [-hz, hz - 1]:
			for y in 9:
				_m.add(c + Vector3i(px, y, pz), TownBuilder.DARK_WOOD)
	var cz := (hz - 2) * front   # the counter along the front
	for x in range(-hx + 1, hx - 1):
		for y in 4:
			_m.add(c + Vector3i(x, y, cz), TownBuilder.WOOD_LIGHT if y == 3 else TownBuilder.WOOD)
		_m.add(c + Vector3i(x, 4, cz), TownBuilder.PRODUCTS[(x + k) % TownBuilder.PRODUCTS.size()])
	for x in range(-hx - 1, hx + 1):   # the awning slopes down to the front
		for z in range(-hz - 1, hz + 1):
			var y := 9 + int(float(-z * front + hz) / float(2 * hz + 2) * 2.0)
			_m.add(c + Vector3i(x, y, z), stripes[posmod(x, 4) / 2])
	_lanterns.append(Transform3D(Basis(), Vector3(c.x + 0.5, 7.2, c.z + (hz + 0.5) * front) * S))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(STALL_SIZE.x, 1.2, STALL_SIZE.y)
	cs.shape = bs
	cs.position = Vector3(p.x, 0.6, p.y)
	body.add_child(cs)
	add_child(body)


func _pole(p: Vector2) -> void:
	var c := Vector3i(roundi(p.x / S), 0, roundi(p.y / S))
	for y in int(POLE_H / S):
		_m.add(c + Vector3i(0, y, 0), TownBuilder.DARK_WOOD)
	_m.add(c + Vector3i(0, int(POLE_H / S), 0), SIGN_RED)


## A sagging rope between two pole tops with paper lanterns hanging along it.
func _string(a: Vector2, b: Vector2) -> void:
	var top := POLE_H - 0.1
	var pa := Vector3(a.x + 0.5 * S, top, a.y + 0.5 * S)
	var pb := Vector3(b.x + 0.5 * S, top, b.y + 0.5 * S)
	var n := maxi(2, int(pa.distance_to(pb) / LANTERN_STEP))
	var sag := 0.08 * pa.distance_to(pb)
	var prev := pa
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var q := pa.lerp(pb, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var mid := (prev + q) * 0.5
		var seg := q - prev
		if seg.length() > 0.01:
			var basis := Basis.looking_at(seg.normalized(), Vector3.UP if absf(seg.normalized().y) < 0.99 else Vector3.RIGHT)
			_ropes.append(Transform3D(basis.scaled(Vector3(1, 1, seg.length())), mid))
		if i < n:
			_lanterns.append(Transform3D(Basis(), q - Vector3(0, 0.22, 0)))
		prev = q


func _multi(xforms: Array[Transform3D], size: Vector3, color: Color, glow: float) -> void:
	if xforms.is_empty():
		return
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow > 0.0:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
