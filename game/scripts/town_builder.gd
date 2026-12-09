class_name TownBuilder
extends RefCounted
## Builds the voxel barangay (0.25 m voxels) as chunked meshes with baked AO, plus box colliders.
## Voxel coords are integers; world position = coord * S. Ground top is at y = 0.
## Layout in meters is stable: store front counter ~ z -4.5, road ~ z 3, map 52 x 52 m.

const S := 0.25
const HALF := 104  # ground half-size in voxels (26 m)

const GRASS := [Color("4f7d34"), Color("5b8a3a"), Color("679644"), Color("74a24b"), Color("86ad55")]
const DIRT := [Color("8f6a45"), Color("9c7650"), Color("a8825a")]
const COBBLE := [Color("8a857c"), Color("958f84"), Color("7e7a72"), Color("a09a8d")]
const GROUT := Color("5e574e")
const SOIL := [Color("5b4330"), Color("6a4d36"), Color("4d3828"), Color("7a5a3c")]
const WOOD := Color("7a5134")
const WOOD_LIGHT := Color("9a6a43")
const DARK_WOOD := Color("4b3121")
## The four neighbors' houses (voxel origin, size, colors, porch). The two north houses sit well out to the sides
## so the north lanes (x -13.5 and x 10.5) and the store lot between them stay open; tests read this list.
const HOUSES := [
	{"origin": Vector3i(-92, 0, -48), "size": Vector3i(20, 12, 16), "wall": Color("e8dcc0"), "roof": Color("b5452f"), "porch": true},
	{"origin": Vector3i(58, 0, -52), "size": Vector3i(24, 12, 18), "wall": Color("cfe0e3"), "roof": Color("2f6f73"), "porch": false},
	{"origin": Vector3i(-72, 0, 28), "size": Vector3i(18, 10, 18), "wall": Color("c79a6b"), "roof": Color("8c3b2a"), "porch": false},
	{"origin": Vector3i(48, 0, 32), "size": Vector3i(20, 12, 16), "wall": Color("efe6d2"), "roof": Color("c0602c"), "porch": true},
]
## Tree and rock voxel spots. build() skips any that land on a lane, the store lot or a creature entrance, and a
## test checks that none is skipped. The last nine trees and last three rocks fill the outer band (21 to 25.5 m
## from the center) added when the town grew from 22 m to 26 m, spread over all four sides and not mirrored.
const TREES := [Vector2i(-60, -50), Vector2i(-59, -13), Vector2i(48, -10), Vector2i(68, -12), Vector2i(-15, 50),
		Vector2i(16, 56), Vector2i(-53, 70), Vector2i(71, 73), Vector2i(-80, -4), Vector2i(24, -90),
		Vector2i(-8, 72), Vector2i(59, -78), Vector2i(-80, -79), Vector2i(80, 2),
		Vector2i(-48, 92), Vector2i(56, 94), Vector2i(-96, -6), Vector2i(-94, 76), Vector2i(94, -36),
		Vector2i(96, 36), Vector2i(-30, -98), Vector2i(60, -98), Vector2i(-86, -96)]
const ROCKS := [Vector2i(-22, 24), Vector2i(49, 4), Vector2i(-12, -88), Vector2i(76, 44), Vector2i(-78, 50),
		Vector2i(2, 92), Vector2i(-88, 48), Vector2i(92, -88)]
## The clothesline beside the NW house (it moved with the house), running along +x from this voxel.
const LAUNDRY_ORIGIN := Vector3i(-92, 0, -26)
const LAUNDRY_LENGTH := 18
## The barangay boundary: a low bamboo fence this far (meters) inside the town edge, on all four sides, with a
## gap of GATE_GAP meters (centered) wherever a lane enters and where the road leaves the town, so those read as gates.
const FENCE_INSET := 0.5
const FENCE_THICK := 0.25
const GATE_GAP := 4.2
## Fence post spacing in voxels (1.5 m) and post height in voxels (1 m; the two rails sit at voxels 1 and 3).
const FENCE_POST_STEP := 6
const FENCE_HEIGHT := 4
const BAMBOO := [Color("c9b26b"), Color("b99e55"), Color("d6c27e"), Color("a88c4a")]
const BAMBOO_POST := Color("8d7440")
## The waiting shed (bus stop style) beside the road at the west end: voxel origin and size of its footprint
## (roof included), front open toward the road to the north. It sits clear of lanes, entries, trails and the SW house.
const SHED_ORIGIN := Vector3i(-92, 0, 26)
const SHED_SIZE := Vector3i(10, 12, 6)
## Trees and rocks must stay this far (meters) from every lane's entry point, so creatures' entrances stay open.
const ENTRY_CLEAR := 3.0
## ... and this far from the approach trails that lead to those entry points.
const TRAIL_CLEAR := 2.5
const LEAF := [Color("2f6a2c"), Color("3c7a33"), Color("4a8a3a"), Color("5a9b43"), Color("6fae4f")]
const PRODUCTS := [Color("d8432f"), Color("f2b632"), Color("3a7bd5"), Color("47a35a"), Color("f07c2a"), Color("e9e2d0"), Color("b03a8c")]

var grass_points := PackedVector3Array()
## Tower build pads (world positions, top of the stone platform).
var pads := PackedVector3Array()
var grass_colors := PackedColorArray()

var _m := VoxelMesher.new()
## The sari-sari store's own voxels (walls, roof, floor, shelves) go in a separate mesh, StoreShell, so a grown
## store (StoreLayout, Dale and up) can hide it; its collision shapes are in store_shapes to switch off.
var _shell_m := VoxelMesher.new()
var _in_shell := false
## Small props (fence, flower beds, laundry, road pebbles) go in their own mesh that casts no shadow: their
## shadows are tiny and never worth a draw in the sun's shadow pass.
var _props_m := VoxelMesher.new()
var _in_props := false
## Each neighbor's house in its own mesh (House_0..3), so a wrecked one can be hidden and come down brick by brick
## (HouseCrumble reads its voxels from the node's "voxels" meta).
var _house_m: Array[VoxelMesher] = []
var _in_house := -1
var house_nodes: Array[Node3D] = []
var store_shell: Node3D
var store_shapes: Array[CollisionShape3D] = []
var _store_blockers := Vector2i.ZERO   # [first, end) index range in _blockers
## Grass on the lot the store grows into (StoreLayout.MAX_RECT): its own field, hidden from Dale on.
var lot_grass_points := PackedVector3Array()
var lot_grass_colors := PackedColorArray()
const LOT_PAD := 0.6
var _blockers: Array[AABB] = []
## Material tag per blocker (parallel to _blockers) for hit effects; shape_tags maps collider shape index -> tag.
var _tags: Array[String] = []
var _tag := "wood"
static var shape_tags: Array[String] = []
var _occluders: Array[AABB] = []  # canopies and roofs: only used to test if a player is hidden
var _no_grass := {}
var _lane_cells := {}
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()


func build(root: Node3D, seed_value: int = 1225) -> void:
	var t0 := Time.get_ticks_msec()
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.03
	_noise2.seed = seed_value + 1
	_noise2.frequency = 0.12
	_tag = "store"
	_in_shell = true
	_store_blockers.x = _blockers.size()
	_store(StoreRoof.T1_O, StoreRoof.T1_SIZE)
	_store_blockers.y = _blockers.size()
	_in_shell = false
	_tag = "plaster"
	for hi in HOUSES.size():
		var h: Dictionary = HOUSES[hi]
		_house_m.append(VoxelMesher.new())
		_in_house = hi
		_house(h.origin, h.size, h.wall, h.roof, h.porch)
	_in_house = -1
	for t in TREES:
		_tag = "tree"
		if LaneMap.dist_to_lanes(Vector3(t.x, 0, t.y) * S) > 2.2 and not _on_lot(Vector2(t.x, t.y) * S, 1.5) and _entrance_clear(t) and not _on_plaza(t):
			_tree(t)
	_tag = "rock"
	for r in ROCKS:
		if LaneMap.dist_to_lanes(Vector3(r.x, 0, r.y) * S) > 2.4 and not _on_lot(Vector2(r.x, r.y) * S, 1.0) and _entrance_clear(r) and not _on_plaza(r):
			_rock(r)
	_fence()
	_shed()
	# The ring around the store stays clear so players can circle it (no fences, crates or pots there).
	_tag = "wood"
	_crates(Vector3i(58, 0, 40))
	_tag = "cloth"
	_sacks(Vector3i(-60, 0, 40))
	_tag = "clay"
	_pot(Vector3i(-70, 0, 30))
	_tag = "cloth"
	_in_props = true
	_laundry(LAUNDRY_ORIGIN, LAUNDRY_LENGTH)
	_tag = "plants"
	_flower_bed(Vector3i(46, 0, 50), 14, 3)
	_flower_bed(Vector3i(-70, 0, 48), 12, 3)
	_in_props = false
	_carve_lanes()
	_build_pads()
	_ground()
	var t1 := Time.get_ticks_msec()
	var i := 0
	var flat := 0
	for mesh in _m.build_chunks(S, 32):
		var mi := MeshInstance3D.new()
		mi.name = "TownChunk_%d" % i
		mi.mesh = mesh
		# A chunk that is only flat ground (nothing standing on it) casts no shadow worth drawing.
		if mesh.get_aabb().end.y <= 0.3:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flat += 1
		root.add_child(mi)
		i += 1
	var pi := 0
	for mesh in _props_m.build_chunks(S, 32):
		var pm := MeshInstance3D.new()
		pm.name = "TownProps_%d" % pi
		pm.mesh = mesh
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pm)
		pi += 1
	for hi in _house_m.size():
		var hn := Node3D.new()
		hn.name = "House_%d" % hi
		hn.set_meta("voxels", _house_m[hi].voxels())
		root.add_child(hn)
		var hk := 0
		_house_m[hi].flashes = true   # HouseHurt flashes a house when a creature hits it
		for mesh in _house_m[hi].build_chunks(S, 32):
			var mi := MeshInstance3D.new()
			mi.name = "HouseChunk_%d" % hk
			mi.mesh = mesh
			hn.add_child(mi)
			hk += 1
		house_nodes.append(hn)
	store_shell = Node3D.new()
	store_shell.name = "StoreShell"
	root.add_child(store_shell)
	var k := 0
	for mesh in _shell_m.build_chunks(S, 32):
		var mi := MeshInstance3D.new()
		mi.name = "StoreChunk_%d" % k
		mi.mesh = mesh
		store_shell.add_child(mi)
		k += 1
	_sign(store_shell)
	_colliders(root)
	print("Town: %d voxels, %d chunks (%d without shadow) + %d prop chunks, voxels %d ms, mesh %d ms" % [_m.count(), i, flat, pi, t1 - t0, Time.get_ticks_msec() - t1])


func _put(c: Vector3i, color: Color, jitter := 0.05) -> void:
	if _m.has(c) or _shell_m.has(c) or _props_m.has(c):
		return
	for hm in _house_m:
		if hm.has(c):
			return
	var k := 1.0 + _rng.randf_range(-jitter, jitter)
	var into := _house_m[_in_house] if _in_house >= 0 else (_props_m if _in_props else _shell_m if _in_shell else _m)
	into.add(c, Color(color.r * k, color.g * k, color.b * k))


func _replace(c: Vector3i, color: Color, jitter := 0.04) -> void:
	_m.remove(c)
	_shell_m.remove(c)
	_props_m.remove(c)
	for hm in _house_m:
		hm.remove(c)
	_put(c, color, jitter)


var _lot_pads := PackedVector3Array()


func _near_lot_pad(p: Vector3) -> bool:
	if _lot_pads.is_empty():
		_lot_pads = StoreLayout.lot_pads()
	for q in _lot_pads:
		if Vector2(q.x - p.x, q.z - p.z).length() < 1.0:
			return true
	return false


## On the lot the store grows into (StoreLayout.MAX_RECT grown by `pad` meters).
static func _on_lot(p: Vector2, pad: float) -> bool:
	return StoreLayout.MAX_RECT.grow(pad).has_point(p)


## Road center z (meters) at world x (meters): the same curve _path_dist carves, so fence gaps line up with it.
static func road_z(x: float) -> float:
	return (12.0 + 6.0 * sin(x / S * 0.04)) * S


## The fence as thin rectangles in meters. Each side runs along the whole town edge, minus an opening of
## GATE_GAP centered on every lane entry point on that side and on the road where it crosses the east and west edges.
static func fence_runs() -> Array[Rect2]:
	var edge := HALF * S - FENCE_INSET   # 25.5
	var runs: Array[Rect2] = []
	for side in 4:
		var horizontal := side < 2   # north and south run along x
		var sign_ := -1.0 if side % 2 == 0 else 1.0
		var gaps: Array[float] = []
		for lane in LaneMap.LANES:
			var e: Vector3 = LaneMap.LANES[lane][0]
			if horizontal and absf(e.z) > edge and signf(e.z) == sign_:
				gaps.append(e.x)
			elif not horizontal and absf(e.x) > edge and signf(e.x) == sign_:
				gaps.append(e.z)
		if not horizontal:
			gaps.append(road_z(sign_ * edge))
		gaps.sort()
		var line := edge - FENCE_THICK if sign_ > 0.0 else -edge
		var a := -edge
		gaps.append(edge + GATE_GAP)   # sentinel so the last stretch is closed
		for g in gaps:
			var b := minf(g - GATE_GAP * 0.5, edge)
			if b - a > 0.4:
				runs.append(Rect2(a, line, b - a, FENCE_THICK) if horizontal else Rect2(line, a, FENCE_THICK, b - a))
			a = maxf(a, g + GATE_GAP * 0.5)
	return runs


## Builds the fence voxels from fence_runs(): posts every FENCE_POST_STEP voxels (and one closing each run) with
## two rails. Visual only: no colliders, so nothing about the fence can block a lane or trap a player.
func _fence() -> void:
	_in_props = true
	for r in fence_runs():
		var x0 := roundi(r.position.x / S)
		var z0 := roundi(r.position.y / S)
		var x1 := roundi(r.end.x / S)
		var z1 := roundi(r.end.y / S)
		var along_x := x1 - x0 > z1 - z0
		var count := (x1 - x0) if along_x else (z1 - z0)
		for i in count:
			var post := i % FENCE_POST_STEP == 0 or i == count - 1
			for x in range(x0, x1) if not along_x else [x0 + i]:
				for z in range(z0, z1) if along_x else [z0 + i]:
					for y in FENCE_HEIGHT:
						if post:
							_put(Vector3i(x, y, z), BAMBOO_POST, 0.08)
						elif y == 1 or y == 3:
							_put(Vector3i(x, y, z), _pick(BAMBOO), 0.06)
	_in_props = false


## The waiting shed: concrete bench against a back plank wall, four wooden posts and a faded corrugated roof that
## slopes down toward the road (north, -z), so people wait out the rain beside the road.
func _shed() -> void:
	var o := SHED_ORIGIN
	for x in SHED_SIZE.x:
		for z in SHED_SIZE.z:
			_no_grass[Vector2i(o.x + x, o.z + z)] = true
	_tag = "wood"
	for post in [Vector2i(1, 1), Vector2i(8, 1), Vector2i(1, 4), Vector2i(8, 4)]:
		var h := 10 if post.y == 1 else 11
		for y in h:
			_put(o + Vector3i(post.x, y, post.y), DARK_WOOD.lightened(0.12), 0.05)
		_block(o + Vector3i(post.x, 0, post.y), Vector3i(1, h, 1))
	for x in range(2, 8):
		for y in range(2, 6):
			_put(o + Vector3i(x, y, 5), WOOD, 0.05)
	_tag = "rock"
	for x in range(2, 8):
		for z in range(3, 5):
			for y in 2:
				_put(o + Vector3i(x, y, z), Color("b4b0a6"), 0.05)
	_block(o + Vector3i(2, 0, 3), Vector3i(6, 2, 2))
	for x in 10:
		for z in 6:
			var y := 10 if z < 3 else 11
			_put(o + Vector3i(x, y, z), Color("8fa59f") if z % 2 == 0 else Color("7d948e"), 0.04)
			if x % 2 == 0:
				_put(o + Vector3i(x, y + 1, z), Color("a0b4ae"), 0.04)


## The shed footprint in meters.
static func shed_rect() -> Rect2:
	return Rect2(SHED_ORIGIN.x * S, SHED_ORIGIN.z * S, SHED_SIZE.x * S, SHED_SIZE.z * S)


## True when voxel `p` is on or within 1 m of the paved plaza in front of a grown store.
static func _on_plaza(p: Vector2i) -> bool:
	return StoreLayout.PLAZA.grow(1.0).has_point(Vector2(p.x, p.y) * S)


## True when a prop at voxel `p` leaves every lane's entry point and approach trail open for the creatures.
static func _entrance_clear(p: Vector2i) -> bool:
	var m := Vector3(p.x, 0, p.y) * S
	if LaneMap.dist_to_trails(m) < TRAIL_CLEAR:
		return false
	for lane in LaneMap.LANES:
		var e: Vector3 = LaneMap.LANES[lane][0]
		if Vector2(e.x - m.x, e.z - m.z).length() < ENTRY_CLEAR:
			return false
	return true


func _box(o: Vector3i, size: Vector3i, color: Color, jitter := 0.05) -> void:
	for x in size.x:
		for y in size.y:
			for z in size.z:
				_put(o + Vector3i(x, y, z), color, jitter)


func _block(min_c: Vector3i, size: Vector3i) -> void:
	_blockers.append(AABB(Vector3(min_c) * S, Vector3(size) * S))
	_tags.append(_tag)
	for x in size.x:
		for z in size.z:
			_no_grass[Vector2i(min_c.x + x, min_c.z + z)] = true


func _pick(arr: Array) -> Color:
	return arr[_rng.randi() % arr.size()]


# ---------------------------------------------------------------- ground

func _path_dist(x: int, z: int) -> float:
	var road := absf(z - (12 + 6.0 * sin(x * 0.04)))
	var spur := 999.0 if (z < -16 or z > 12) else absf(x)
	return minf(road, spur)


func _ground() -> void:
	for x in range(-HALF, HALF):
		for z in range(-HALF, HALF):
			var d := _path_dist(x, z)
			var c: Color
			var is_grass := false
			# A creature path is not dug into the ground: its dirt is LanePaths' (it rises the night the path
			# opens). The ground under it is what is around it, without grass tufts that would poke through.
			var on_lane := _lane_cells.has(Vector2i(x, z))
			if d < 4.0:
				# Cobbles: 3x3 stones with darker grout lines, each stone its own shade.
				var gx := posmod(x + (1 if posmod(floori(z / 3.0), 2) == 0 else 0), 3)
				var gz := posmod(z, 3)
				if gx == 0 or gz == 0:
					c = GROUT
				else:
					var h := hash(Vector2i(floori((x + 1) / 3.0), floori(z / 3.0)))
					c = COBBLE[h % COBBLE.size()]
			elif d < 5.5:
				c = _pick(DIRT)
			else:
				c = TerrainRules.grass_color(x * S, z * S)   # the one mainland palette (same noise as before)
				is_grass = not on_lane
			_put(Vector3i(x, -1, z), c, 0.04)
			if is_grass and not _no_grass.has(Vector2i(x, z)) and not _m.has(Vector3i(x, 0, z)) and not _props_m.has(Vector3i(x, 0, z)):
				if _rng.randf() < 0.75:
					var gp := Vector3((x + 0.5) * S, 0.0, (z + 0.5) * S)
					if _on_lot(Vector2(gp.x, gp.z), LOT_PAD) or StoreLayout.PLAZA.has_point(Vector2(gp.x, gp.z)):
						if not _near_lot_pad(gp):
							lot_grass_points.append(gp)
							lot_grass_colors.append(c)
					else:
						grass_points.append(gp)
						grass_colors.append(c)
			elif not on_lane and d >= 4.0 and d < 6.0 and _rng.randf() < 0.05 and not StoreLayout.PLAZA.has_point(Vector2((x + 0.5) * S, (z + 0.5) * S)):
				_in_props = true
				_put(Vector3i(x, 0, z), COBBLE[_rng.randi() % 4].darkened(0.1), 0.06)  # pebbles at the road edge
				_in_props = false
			# Diorama cliff: layered soil under the edge of the map.
			var edge := mini(mini(x + HALF, HALF - 1 - x), mini(z + HALF, HALF - 1 - z))
			if edge == 0:
				for y in range(-10, -1):
					var band: Color = SOIL[posmod(y + int(_noise2.get_noise_2d(x, z) * 3.0), SOIL.size())]
					_put(Vector3i(x, y, z), band, 0.05)


# ---------------------------------------------------------------- buildings

func _plank_wall(o: Vector3i, size: Vector3i, wall: Color, hole: Callable) -> void:
	for y in range(size.y):
		for x in range(size.x):
			for z in range(size.z):
				var edge_x := x == 0 or x == size.x - 1
				var edge_z := z == 0 or z == size.z - 1
				if not (edge_x or edge_z):
					continue
				if hole.call(x, y, z):
					continue
				var c := wall
				if edge_x and edge_z:
					c = DARK_WOOD
				elif y == 0:
					c = Color("6d6a64")  # stone footing
				elif y % 3 == 0:
					c = wall.darkened(0.12)  # plank seam
				_put(o + Vector3i(x, y, z), c, 0.035)


## A hip roof over a box; `flat_rise` > 0 stops it that many layers up, leaving a flat top.
func _roof(o: Vector3i, size: Vector3i, roof: Color, overhang := 2, flat_rise := -1) -> void:
	var rise := mini(size.x, size.z) / 2 + overhang
	if flat_rise > 0:
		rise = mini(rise, flat_rise)
	_occluders.append(AABB(Vector3(o.x - overhang, size.y, o.z - overhang) * S, Vector3(size.x + overhang * 2, rise, size.z + overhang * 2) * S))
	var y := size.y
	var x0 := -overhang
	var x1 := size.x - 1 + overhang
	var z0 := -overhang
	var z1 := size.z - 1 + overhang
	while x0 <= x1 and z0 <= z1 and y < size.y + rise:
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var rim := x == x0 or x == x1 or z == z0 or z == z1
				var c := roof.darkened(0.14) if posmod(x, 2) == 0 else roof
				if rim:
					c = roof.darkened(0.3)
				_put(o + Vector3i(x, y, z), c, 0.03)
		x0 += 1
		x1 -= 1
		z0 += 1
		z1 -= 1
		y += 1
	if x0 > x1 or z0 > z1:   # a ridge only on a roof that closed to a point
		for x in range(x0 - 1, x1 + 2):
			_replace(o + Vector3i(x, y - 1, (z0 + z1) / 2), roof.darkened(0.35), 0.02)


## Walk-in sari-sari store, 10 x 8 m (voxels x -20..19, z -48..-17). Front window faces the road (+z).
## StoreInterior places the live products; keep its coordinates in sync with this layout.
func _store(o: Vector3i, size: Vector3i) -> void:
	var fz := size.z - 1
	var wz := o.z + fz
	var hole := func(x: int, y: int, z: int) -> bool:
		if z == fz and x >= 14 and x <= 25 and y >= 4 and y <= 8:
			return true  # serving window
		if x == size.x - 1 and z >= 24 and z <= 27 and y >= 0 and y <= 8:
			return true  # side door (east, near the front)
		if x == 0 and z >= 24 and z <= 28 and y >= 0 and y <= 8:
			return true  # west wing doorway (StoreInterior closes it with a wall panel until Dale)
		return false
	_plank_wall(o, size, Color("6fb3a8"), hole)
	# Checkered linoleum floor (classic tindahan), laid before the ground so grass never grows inside.
	for x in range(o.x + 1, o.x + size.x - 1):
		for z in range(o.z + 1, wz):
			var c := Color("efe6d0") if posmod(x / 2 + z / 2, 2) == 0 else Color("3f8f86")
			_put(Vector3i(x, -1, z), c, 0.03)
			_no_grass[Vector2i(x, z)] = true
	# Window grille with a wide serving gap; outside ledge with jars.
	for x in range(o.x + 14, o.x + 26):
		if posmod(x, 3) == 0 and absi(x) > 3:
			for y in range(4, 9):
				_put(Vector3i(x, y, wz), Color("2e2e33"), 0.0)
	_box(Vector3i(o.x + 13, 3, wz + 1), Vector3i(14, 1, 2), WOOD_LIGHT)
	_box(Vector3i(o.x + 14, 1, wz + 1), Vector3i(12, 2, 1), WOOD)
	for x in [o.x + 15, o.x + 17, o.x + 24]:
		_put(Vector3i(x, 4, wz + 1), Color("bfe3ef"), 0.0)
		_put(Vector3i(x, 5, wz + 1), _pick(PRODUCTS), 0.0)
	# Counter under the window (inside), top at 1.0 m.
	_box(Vector3i(o.x + 12, 0, wz - 2), Vector3i(16, 3, 2), WOOD)
	_box(Vector3i(o.x + 12, 3, wz - 2), Vector3i(16, 1, 2), WOOD_LIGHT)
	# Wall shelving: left wall (x -19..-18) and back wall (z -47..-46).
	_shelf_unit(Vector3i(o.x + 1, 0, o.z + 4), Vector3i(2, 10, 20), false)
	_shelf_unit(Vector3i(o.x + 3, 0, o.z + 1), Vector3i(15, 10, 2), true)
	# Center gondola (double-sided), x -5..-1, z -40..-27, boards at 0.75 m and 1.5 m.
	_gondola(Vector3i(o.x + 15, 0, o.z + 8), 14)
	# Softdrinks refrigerator shell on the back wall (door is a live node), x 0..6, z -47..-44.
	_fridge(Vector3i(o.x + 20, 0, o.z + 1))
	# Glass cabinet (estante) on the right wall, x 16..18, z -36..-27.
	_cabinet(Vector3i(o.x + 36, 0, o.z + 12))
	# Bodega room in the back-right corner behind a partition with a curtained doorway.
	for x in range(o.x + 29, o.x + size.x - 1):
		for y in range(0, 10):
			var doorway := x >= o.x + 32 and x <= o.x + 34 and y <= 7
			if not doorway:
				_put(Vector3i(x, y, o.z + 10), WOOD.darkened(0.15), 0.04)
			elif y >= 5:
				_put(Vector3i(x, y, o.z + 10), Color("c7362f") if posmod(x, 2) == 0 else Color("f2c14e"), 0.02)  # curtain
	_box(Vector3i(o.x + 29, -1, o.z + 1), Vector3i(10, 1, 9), DARK_WOOD.lightened(0.15))
	# Posters / calendar on the walls.
	_box(Vector3i(o.x + 6, 5, wz - 1), Vector3i(4, 4, 1), Color("f4efe4"))
	_box(Vector3i(o.x + 7, 6, wz - 1), Vector3i(2, 2, 1), Color("d8352f"))
	_box(Vector3i(o.x + 30, 5, wz - 1), Vector3i(3, 3, 1), Color("ffd166"))
	# Sign board above the window (outside).
	_box(Vector3i(o.x + 2, size.y - 4, wz + 1), Vector3i(size.x - 4, 3, 1), Color("c7362f"), 0.02)
	_roof(o, size, Color("b8562e"), StoreRoof.T1_OVERHANG, StoreRoof.T1_RISE)   # a flat top to fight from (StoreRoof)
	# Solid walls (door gap), counter, shelving, gondola, fridge, cabinet, partition.
	_solid(o, Vector3i(size.x, size.y, 1))
	_solid(Vector3i(o.x, 0, wz), Vector3i(size.x, size.y, 1))
	_solid(Vector3i(o.x + 13, 0, wz + 1), Vector3i(14, 4, 2))
	_solid(o, Vector3i(1, size.y, 24))                                   # west wall (doorway at z 24..28)
	_solid(Vector3i(o.x, 0, o.z + 29), Vector3i(1, size.y, size.z - 29))
	_solid(Vector3i(o.x, 9, o.z + 24), Vector3i(1, size.y - 9, 5))
	_solid(Vector3i(o.x + size.x - 1, 0, o.z), Vector3i(1, size.y, 24))
	_solid(Vector3i(o.x + size.x - 1, 0, o.z + 28), Vector3i(1, size.y, size.z - 28))
	_solid(Vector3i(o.x + size.x - 1, 9, o.z + 24), Vector3i(1, size.y - 9, 4))
	_solid(Vector3i(o.x + 12, 0, wz - 2), Vector3i(16, 4, 2))
	_solid(Vector3i(o.x + 1, 0, o.z + 4), Vector3i(2, 10, 20))
	_solid(Vector3i(o.x + 3, 0, o.z + 1), Vector3i(15, 10, 2))
	_solid(Vector3i(o.x + 15, 0, o.z + 8), Vector3i(5, 8, 14))
	_solid(Vector3i(o.x + 20, 0, o.z + 1), Vector3i(7, 10, 4))
	_solid(Vector3i(o.x + 36, 0, o.z + 12), Vector3i(3, 6, 10))
	_solid(Vector3i(o.x + 29, 0, o.z + 10), Vector3i(3, 10, 1))
	_solid(Vector3i(o.x + 35, 0, o.z + 10), Vector3i(4, 10, 1))
	for x in range(o.x - 2, o.x + size.x + 2):
		for z in range(o.z - 2, wz + 4):
			_no_grass[Vector2i(x, z)] = true
	# The west wing's footprint (it opens at Dale): paving stones, never grass.
	for x in range(o.x - 18, o.x):
		for z in range(o.z, wz + 1):
			_no_grass[Vector2i(x, z)] = true
			_put(Vector3i(x, -1, z), Color("b8b2a6") if posmod(x + z, 3) else Color("a9a397"), 0.03)


## Double-sided aisle shelf: spine down the middle, boards on both faces.
func _gondola(o: Vector3i, length: int) -> void:
	for z in range(length):
		for y in range(0, 8):
			_put(Vector3i(o.x + 2, y, o.z + z), WOOD.darkened(0.2), 0.03)
		for x in range(5):
			_put(Vector3i(o.x + x, 0, o.z + z), DARK_WOOD.lightened(0.1))
			for by in [2, 5]:
				_put(Vector3i(o.x + x, by, o.z + z), WOOD_LIGHT, 0.04)
	for z in [0, length - 1]:
		for x in range(5):
			for y in range(0, 8):
				_put(Vector3i(o.x + x, y, o.z + z), DARK_WOOD.lightened(0.1))
	for x in range(5):
		_put(Vector3i(o.x + x, 8, o.z + length / 2), Color("ffd166"))  # aisle tag


## Refrigerator body: white shell, red header, two inner shelves, open front (the door is live).
func _fridge(o: Vector3i) -> void:
	for x in range(7):
		for y in range(10):
			for z in range(4):
				var shell := x == 0 or x == 6 or y == 0 or y == 9 or z == 0
				if shell:
					_put(Vector3i(o.x + x, y, o.z + z), Color("f3f4f6") if y < 8 else Color("d8352f"), 0.02)
		for z in range(1, 4):
			_put(Vector3i(o.x + x, 2, o.z + z), Color("cfd6de"), 0.0)
			_put(Vector3i(o.x + x, 5, o.z + z), Color("cfd6de"), 0.0)


## Glass-front cabinet with candies (decor), against the right wall.
func _cabinet(o: Vector3i) -> void:
	for z in range(10):
		for y in range(6):
			for x in range(3):
				var frame := y == 0 or y == 5 or z == 0 or z == 9 or x == 2
				if frame:
					_put(Vector3i(o.x + x, y, o.z + z), WOOD, 0.04)
		for x in range(2):
			if posmod(z, 2) == 1:
				_put(Vector3i(o.x + x, 1, o.z + z), [Color("ff7aa8"), Color("ffd166"), Color("7ee081"), Color("9fc3ff")][posmod(z, 4)], 0.05)
				_put(Vector3i(o.x + x, 3, o.z + z), [Color("f29b20"), Color("e85d75"), Color("f4efe4")][posmod(z, 3)], 0.05)
		_put(Vector3i(o.x, 2, o.z + z), WOOD_LIGHT)


## Mark every ground cell within half the lane width of a lane segment (enemy path: no grass, no props).
func _carve_lanes() -> void:
	var half := LaneMap.WIDTH * 0.5
	for lane in LaneMap.LANES:
		var p: Array = LaneMap.LANES[lane]
		for i in range(1, p.size()):
			var a := Vector2(p[i - 1].x, p[i - 1].z)
			var b := Vector2(p[i].x, p[i].z)
			var lo := Vector2i(floori((minf(a.x, b.x) - half) / S), floori((minf(a.y, b.y) - half) / S))
			var hi := Vector2i(ceili((maxf(a.x, b.x) + half) / S), ceili((maxf(a.y, b.y) + half) / S))
			for x in range(lo.x, hi.x + 1):
				for z in range(lo.y, hi.y + 1):
					var c := Vector2((x + 0.5) * S, (z + 0.5) * S)
					if LaneMap.seg_dist(c, a, b) <= half:
						_lane_cells[Vector2i(x, z)] = true
						_no_grass[Vector2i(x, z)] = true


## Stone tower pads beside the lanes, away from buildings, trees and each other.
func _build_pads() -> void:
	var store := AABB(Vector3(-10.0, -1, -12.8), Vector3(15.8, 6, 9.6))   # the store and its west wing
	for cand in LaneMap.pad_candidates():
		if absf(cand.x) > 24.3 or absf(cand.z) > 24.3:
			continue
		if LaneMap.dist_to_lanes(cand) < 1.6 or store.has_point(cand + Vector3(0, 0.5, 0)) or _on_lot(Vector2(cand.x, cand.z), 1.6):
			continue
		var blocked := false
		for a in _blockers:
			if a.grow(0.9).has_point(Vector3(cand.x, 0.3, cand.z)):
				blocked = true
				break
		for q in pads:
			if Vector2(q.x, q.z).distance_to(Vector2(cand.x, cand.z)) < 2.4:
				blocked = true
		if blocked:
			continue
		var cx := floori(cand.x / S)
		var cz := floori(cand.z / S)
		# The pad itself is a steel trapdoor (PadHatch, drawn by the TowerManager): its towers live underground by
		# day. Here the ground only keeps clear of grass tufts and props.
		for x in range(-3, 4):
			for z in range(-3, 4):
				if Vector2(x, z).length() <= 3.2:
					_no_grass[Vector2i(cx + x, cz + z)] = true
		pads.append(Vector3((cx + 0.5) * S, 0.25, (cz + 0.5) * S))


## Wooden shelf frame: side posts and three boards (tops at 0.75 m, 1.5 m, 2.25 m).
func _shelf_unit(o: Vector3i, size: Vector3i, along_x: bool) -> void:
	for y in range(size.y):
		for k in [0, (size.x if along_x else size.z) - 1, (size.x if along_x else size.z) / 2]:
			var p := Vector3i(o.x + k, y, o.z) if along_x else Vector3i(o.x, y, o.z + k)
			for d in range(size.z if along_x else size.x):
				_put(p + (Vector3i(0, 0, d) if along_x else Vector3i(d, 0, 0)), DARK_WOOD.lightened(0.1))
	for board_y in [2, 5, 8]:
		for a in range(size.x):
			for b in range(size.z):
				_put(Vector3i(o.x + a, board_y, o.z + b), WOOD_LIGHT, 0.04)
	# Back panel against the wall.
	for y in range(size.y):
		for k in range(size.x if along_x else size.z):
			_put(Vector3i(o.x + k, y, o.z) if along_x else Vector3i(o.x, y, o.z + k), WOOD.darkened(0.2), 0.03)


func _solid(min_c: Vector3i, size: Vector3i) -> void:
	_blockers.append(AABB(Vector3(min_c) * S, Vector3(size) * S))
	_tags.append(_tag)


func _house(o: Vector3i, size: Vector3i, wall: Color, roof: Color, porch: bool) -> void:
	var fz := size.z - 1
	var mid := size.x / 2
	var windows := [Vector2i(2, 5), Vector2i(size.x - 6, 5)]
	var hole := func(x: int, y: int, z: int) -> bool:
		if z != fz:
			return false
		if x >= mid - 1 and x <= mid + 1 and y >= 1 and y <= 6:
			return true
		for w in windows:
			if x >= w.x and x <= w.x + 3 and y >= w.y - 1 and y <= w.y + 1:
				return true
		return false
	_plank_wall(o, size, wall, hole)
	var wz := o.z + fz
	for w in windows:
		for x in range(-1, 5):
			for y in range(-2, 3):
				var p := Vector3i(o.x + w.x + x, w.y + y, wz)
				var frame := x == -1 or x == 4 or y == -2 or y == 2
				if frame:
					_replace(p, Color("f3ead8"), 0.02)
				else:
					_put(p, Color("8ec9df") if (x + y) % 3 != 0 else Color("b6e0ee"), 0.02)
	_box(Vector3i(o.x + mid - 1, 1, wz - 1), Vector3i(3, 6, 1), DARK_WOOD.lightened(0.1))  # door
	if porch:
		_box(Vector3i(o.x + mid - 3, 0, wz + 1), Vector3i(7, 1, 3), WOOD_LIGHT)
	_roof(o, size, roof)
	_block(o, size)


# ---------------------------------------------------------------- nature & props

func _tree(p: Vector2i) -> void:
	var h := _rng.randi_range(12, 18)
	for y in range(h):
		for dx in 2:
			for dz in 2:
				_put(Vector3i(p.x + dx, y, p.y + dz), WOOD.darkened(0.1 if (y + dx) % 4 == 0 else 0.0), 0.05)
	for b in 2:
		var dir := Vector2i(1 if _rng.randf() < 0.5 else -1, 1 if _rng.randf() < 0.5 else -1)
		for k in 4:
			_put(Vector3i(p.x + dir.x * (k + 1), h - 6 + k + b * 2, p.y + dir.y * (k + 1)), WOOD, 0.05)
	var r := _rng.randf_range(6.0, 8.0)
	var ri := int(ceil(r))
	var cy := h + 2
	for x in range(-ri, ri + 1):
		for y in range(-ri, ri + 1):
			for z in range(-ri, ri + 1):
				var d := Vector3(x, y * 1.25, z).length() + _noise2.get_noise_3d(p.x * 3 + x, y, p.y * 3 + z) * 3.0
				if d > r:
					continue
				var t := clampf((float(y) / ri + 1.0) * 0.5, 0.0, 1.0)  # 0 = underside, 1 = sunlit top
				var shade := clampi(int(t * (LEAF.size() - 0.01) + _rng.randf_range(-0.6, 0.6)), 0, LEAF.size() - 1)
				_put(Vector3i(p.x + x, cy + y, p.y + z), LEAF[shade], 0.06)
	_block(Vector3i(p.x - 1, 0, p.y - 1), Vector3i(4, h, 4))
	_occluders.append(AABB(Vector3(p.x - r, cy - r, p.y - r) * S, Vector3(r * 2 + 1, r * 2 + 1, r * 2 + 1) * S))


func _rock(p: Vector2i) -> void:
	var r := _rng.randf_range(4.0, 6.0)
	var ri := int(ceil(r))
	for x in range(-ri, ri + 1):
		for y in range(0, ri + 1):
			for z in range(-ri, ri + 1):
				var d := Vector3(x, y * 1.4, z).length() + _noise2.get_noise_3d(p.x + x, y * 2, p.y + z) * 2.0
				if d <= r:
					var top := Vector3(x, (y + 1) * 1.4, z).length() + _noise2.get_noise_3d(p.x + x, (y + 1) * 2, p.y + z) * 2.0 > r
					var c: Color = Color("6f8a3e") if (top and _rng.randf() < 0.6) else COBBLE[_rng.randi() % 4].darkened(_rng.randf_range(0.0, 0.18))
					_put(Vector3i(p.x + x, y, p.y + z), c, 0.03)
	_block(Vector3i(p.x - ri + 1, 0, p.y - ri + 1), Vector3i(ri * 2 - 1, ri, ri * 2 - 1))


func _fence_line(a: Vector2i, b: Vector2i) -> void:
	for x in range(a.x, b.x + 1):
		if posmod(x, 6) == 0:
			for y in range(5):
				_put(Vector3i(x, y, a.y), DARK_WOOD.lightened(0.15))
			_put(Vector3i(x, 5, a.y), DARK_WOOD)
		_put(Vector3i(x, 2, a.y), WOOD_LIGHT)
		_put(Vector3i(x, 4, a.y), WOOD_LIGHT)
	_block(Vector3i(a.x, 0, a.y), Vector3i(b.x - a.x + 1, 5, 1))


func _crates(o: Vector3i) -> void:
	for c in [Vector3i(0, 0, 0), Vector3i(4, 0, 1), Vector3i(1, 4, 0)]:
		for x in 4:
			for y in 4:
				for z in 4:
					var edge := int(x == 0 or x == 3) + int(y == 0 or y == 3) + int(z == 0 or z == 3) >= 2
					_put(o + c + Vector3i(x, y, z), DARK_WOOD if edge else WOOD_LIGHT, 0.05)
	_block(o, Vector3i(8, 8, 5))


func _sacks(o: Vector3i) -> void:
	for s in [Vector3i(0, 0, 0), Vector3i(3, 0, 0), Vector3i(1, 3, 0)]:
		for x in 3:
			for y in 3:
				for z in 3:
					if Vector3(x - 1, y - 1, z - 1).length() < 1.5:
						_put(o + s + Vector3i(x, y, z), Color("d8c59a"), 0.07)
	_block(o, Vector3i(6, 5, 3))


func _pot(o: Vector3i) -> void:
	_box(o, Vector3i(2, 2, 2), Color("b5562f"))
	for i in 7:
		_put(o + Vector3i(_rng.randi_range(-1, 2), _rng.randi_range(2, 4), _rng.randi_range(-1, 2)), _pick(LEAF), 0.08)
	_put(o + Vector3i(0, 3, 0), Color("ff6f91"), 0.0)


func _laundry(o: Vector3i, length: int) -> void:
	for y in 9:
		_put(o + Vector3i(0, y, 0), DARK_WOOD)
		_put(o + Vector3i(length, y, 0), DARK_WOOD)
	for x in range(1, length):
		_put(o + Vector3i(x, 8, 0), Color("dcd6c8"), 0.0)
	var clothes := [Color("e85d75"), Color("4a90d9"), Color("f5d76e"), Color("f7f2ea")]
	var x := 2
	while x < length - 3:
		var col: Color = clothes[_rng.randi() % clothes.size()]
		var w := _rng.randi_range(2, 3)
		_box(o + Vector3i(x, 5, 0), Vector3i(w, 3, 1), col, 0.04)
		x += w + 1
	_block(o, Vector3i(length + 1, 9, 1))


func _flower_bed(o: Vector3i, w: int, d: int) -> void:
	for x in range(-1, w + 1):
		for z in range(-1, d + 1):
			if x == -1 or x == w or z == -1 or z == d:
				_put(o + Vector3i(x, 0, z), Color("a59c8c"), 0.05)
			else:
				_put(o + Vector3i(x, 0, z), SOIL[0], 0.05)
				if _rng.randf() < 0.7:
					_put(o + Vector3i(x, 1, z), _pick(LEAF), 0.08)
					if _rng.randf() < 0.6:
						_put(o + Vector3i(x, 2, z), [Color("ff7aa8"), Color("ffd166"), Color("ff9b54"), Color("c792ea")][_rng.randi() % 4], 0.03)
	_block(o - Vector3i(1, 0, 1), Vector3i(w + 2, 2, d + 2))


# ---------------------------------------------------------------- sign & colliders

func _sign(root: Node3D) -> void:
	var sign := Label3D.new()
	sign.name = "StoreSign"
	sign.text = "SARI-SARI STORE"
	sign.font_size = 64
	sign.outline_size = 12
	sign.pixel_size = 0.0075
	sign.modulate = Color("fff4d6")
	sign.position = Vector3(0.0, 2.88, -3.72)
	root.add_child(sign)


## Layer 8 = "occluder": not solid, not hit by bullets; raycast only to know if a player is hidden.
const OCCLUDER_LAYER := 128


func _colliders(root: Node3D) -> void:
	shape_tags = ["ground", "edge", "edge", "edge", "edge"]
	shape_tags.append_array(_tags)
	var occ := StaticBody3D.new()
	occ.name = "Occluders"
	occ.collision_layer = OCCLUDER_LAYER
	occ.collision_mask = 0
	root.add_child(occ)
	for a in _occluders:
		var oc := CollisionShape3D.new()
		var ob := BoxShape3D.new()
		ob.size = a.size
		oc.shape = ob
		oc.position = a.get_center()
		occ.add_child(oc)
	var body := StaticBody3D.new()
	body.name = "Blockers"
	body.collision_layer = 1
	root.add_child(body)
	var ground := CollisionShape3D.new()
	var gs := BoxShape3D.new()
	gs.size = Vector3(HALF * 2 * S, 1.0, HALF * 2 * S)
	ground.shape = gs
	ground.position = Vector3(0, -0.5, 0)
	body.add_child(ground)
	var edge := TerrainRules.OUTER  # walls at the far edge of the outskirts
	for e in [Vector3(edge + 0.5, 2, 0), Vector3(-edge - 0.5, 2, 0), Vector3(0, 2, edge + 0.5), Vector3(0, 2, -edge - 0.5)]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(1, 4, edge * 2 + 2) if absf(e.x) > 0.1 else Vector3(edge * 2 + 2, 4, 1)
		cs.shape = bs
		cs.position = e
		body.add_child(cs)
	for bi in _blockers.size():
		var a: AABB = _blockers[bi]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = a.size
		cs.shape = bs
		cs.position = a.get_center()
		body.add_child(cs)
		if bi >= _store_blockers.x and bi < _store_blockers.y:
			store_shapes.append(cs)
