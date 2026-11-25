class_name StoreLayout
extends RefCounted
## The floor plan of a grown store (Dale, tier 2, and up), as pure data: the building's footprint, the
## counter with its serving windows, gondola shelves in rows with aisles wide enough for two people to pass,
## shelves along the side walls, a back aisle, a partition with doors and the bodega strip behind it, plus
## the walkway graph the staff and pets use and the solid footprints they must never walk through.
## The sari-sari store (tier 1) keeps its hand-made layout (StoreInterior.SLOTS, StoreNav).
##
## Plan, front (z = FRONT_Z, facing the street, +z) to back (-z):
##   wall | counter (COUNTER) | front aisle (FRONT_AISLE) | gondolas and aisles (gondola length L)
##   | back aisle (BACK_AISLE) | partition (doors) | bodega (BODEGA, crate racks on the back wall) | wall

const FRONT_Z := -4.5          # the front wall (the counter sits right behind it)
const WALL := 0.2
const COUNTER := 0.8
const FRONT_AISLE := 2.0
const BACK_AISLE := 1.9
const PARTITION := 0.2
const BODEGA := 2.6
const GONDOLA_W := 0.9         # a double-sided gondola shelf
const WALL_SHELF := 0.5
const RACK := 0.6              # crate racks along the bodega's back wall
const DOOR := 1.3              # partition door width
const WINDOW_W := 1.6
## Two characters (0.72 m each at the staff's 1.2 scale) side by side, with room to spare.
const AISLE_MIN := 1.9
const CLEAR := 0.25            # walkways keep this far from any solid
## Building per tier: [left x, right x, depth] (outer meters; the front wall stays at FRONT_Z). It grows
## west and back: the north-east lane runs at x 7.8 and the north-west one at x -10.6, and the neighbors'
## houses stand beyond them. Tier 1 is the sari-sari store (x -5..5, depth 7.5).
const SIZE := {2: [-7.0, 5.5, 11.0], 3: [-8.0, 5.8, 13.0], 4: [-9.0, 6.0, 14.5], 5: [-9.3, 6.2, 16.0]}
## The paved plaza in front of a grown store, from the front wall to just short of the road (the town's
## grass and pebbles there hide once the store grows; StoreInterior paves the part its tier uses).
const PLAZA := Rect2(-10.0, -4.5, 17.0, 4.9)
## The biggest footprint any tier reaches (kept clear of trees and rocks from the start).
const MAX_RECT := Rect2(-9.3, -20.5, 15.5, 16.0)
## Serving windows per tier: the sari-sari store 1, Dale 2, Osev 4, PureG 6, SN Save No 8.
const WINDOWS := {1: 1, 2: 2, 3: 4, 4: 6, 5: 8}
const RESTOCKERS := {1: 1, 2: 1, 3: 1, 4: 2, 5: 2}
## Shelf categories, in the order they fill the shelf faces (wall shelves first, then gondola sides).
const CATEGORIES := ["Canned goods", "Noodles", "Coffee and drinks", "Bakery", "Eggs and dairy", "Household",
	"Rice and grains", "Snacks", "Personal care", "Condiments", "Frozen", "Sweets"]


static func windows(tier: int) -> int:
	return int(WINDOWS.get(clampi(tier, 1, 5), 1))


## A window's opening: WINDOW_W, narrower when many windows share the front (always a post between them).
static func window_w(tier: int) -> float:
	if not SIZE.has(tier):
		return WINDOW_W
	var w := float(SIZE[tier][1]) - float(SIZE[tier][0])
	return minf(WINDOW_W, w / float(windows(tier)) - 0.4)


static func restockers(tier: int) -> int:
	return int(RESTOCKERS.get(clampi(tier, 1, 5), 1))


## The layout for `tier` (2..5), or {} for the sari-sari store.
static func build(tier: int) -> Dictionary:
	if not SIZE.has(tier):
		return {}
	var spec: Array = SIZE[tier]
	var xl := float(spec[0])
	var xr := float(spec[1])
	var w := xr - xl
	var d := float(spec[2])
	var size := Vector2(w, d)
	var x0 := xl + WALL                             # inner left
	var x1 := xr - WALL                             # inner right
	var back := FRONT_Z - d                         # outer back wall line
	var counter_back := FRONT_Z - COUNTER
	var g_front := counter_back - FRONT_AISLE       # front ends of the gondolas
	var part_z := back + WALL + BODEGA + PARTITION  # store-side face of the partition
	var g_back := part_z + BACK_AISLE               # back ends of the gondolas
	var glen := g_front - g_back
	var inner := (x1 - x0) - 2.0 * WALL_SHELF
	var n := int(floor((inner - AISLE_MIN) / (GONDOLA_W + AISLE_MIN)))
	var aisle := (inner - n * GONDOLA_W) / float(n + 1)
	var L := {"tier": tier, "size": size, "rect": Rect2(xl, back, w, d), "aisle": aisle, "gondola_len": glen,
		"counter_back": counter_back, "partition_z": part_z, "back": back}
	var solids: Array = []
	var faces: Array = []   # shelf faces: {"rect": Rect2 of the shelf, "normal": Vector3 toward the aisle, "len": m}
	# Counter (staff side up to counter_back), split where the windows are? No: the counter is solid; the
	# windows are openings in the front wall above it.
	solids.append(Rect2(x0, counter_back, x1 - x0, COUNTER))
	# Side wall shelves.
	var left := Rect2(x0, g_back, WALL_SHELF, glen)
	var right := Rect2(x1 - WALL_SHELF, g_back, WALL_SHELF, glen)
	solids.append_array([left, right])
	faces.append({"rect": left, "normal": Vector3(1, 0, 0)})
	# Gondolas, and the aisle centers between them.
	var aisles_x: Array = []
	var gx := x0 + WALL_SHELF
	for i in n + 1:
		aisles_x.append(gx + aisle * 0.5)
		gx += aisle
		if i < n:
			var g := Rect2(gx, g_back, GONDOLA_W, glen)
			solids.append(g)
			faces.append({"rect": g, "normal": Vector3(-1, 0, 0)})
			faces.append({"rect": g, "normal": Vector3(1, 0, 0)})
			gx += GONDOLA_W
	faces.append({"rect": right, "normal": Vector3(-1, 0, 0)})
	L.gondolas = n
	L.aisles_x = aisles_x
	for f in faces:
		f.len = (f.rect as Rect2).size.y
	# Partition with doors at every other aisle (always the first and last).
	var doors: Array = []
	for i in range(0, n + 1, 2):
		doors.append(aisles_x[i])
	if not doors.has(aisles_x[n]):
		doors.append(aisles_x[n])
	L.doors = doors
	var px := x0
	for dx in doors:
		var a := float(dx) - DOOR * 0.5
		if a > px + 0.01:
			solids.append(Rect2(px, part_z - PARTITION, a - px, PARTITION))
		px = float(dx) + DOOR * 0.5
	if x1 > px + 0.01:
		solids.append(Rect2(px, part_z - PARTITION, x1 - px, PARTITION))
	# Bodega: crate racks along its back wall.
	var rack := Rect2(x0, back + WALL, x1 - x0, RACK)
	solids.append(rack)
	L.rack = rack
	L.solids = solids
	L.faces = faces
	# Serving windows, evenly along the front.
	var nw := windows(tier)
	var wins: Array = []
	for k in nw:
		wins.append(xl + w * (k + 0.5) / float(nw))
	wins.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))   # w0 = the most central window
	L.windows = wins
	# Walkway graph.
	var nodes := {}
	var edges: Array = []
	var zf := counter_back - FRONT_AISLE * 0.5
	var zb := part_z + BACK_AISLE * 0.5
	var mids := maxi(0, int(ceil(glen / 2.5)) - 1)
	for i in aisles_x.size():
		var ax: float = aisles_x[i]
		nodes["f%d" % i] = Vector3(ax, 0, zf)
		nodes["b%d" % i] = Vector3(ax, 0, zb)
		var prev := "f%d" % i
		for j in mids:
			var k := "a%d_%d" % [i, j]
			nodes[k] = Vector3(ax, 0, lerpf(g_front, g_back, float(j + 1) / float(mids + 1)))
			edges.append([prev, k])
			prev = k
		edges.append([prev, "b%d" % i])
		if i > 0:
			edges.append(["f%d" % (i - 1), "f%d" % i])
			edges.append(["b%d" % (i - 1), "b%d" % i])
	# Windows: a stand right behind each, on the front aisle.
	for k in wins.size():
		var name := "w%d" % k
		nodes[name] = Vector3(float(wins[k]), 0, counter_back - 0.5)
		edges.append([name, _nearest_of(nodes, nodes[name], "f")])
	# Bodega doors and its walkway.
	var zbo := part_z - PARTITION - (BODEGA - RACK) * 0.5
	for k in doors.size():
		var dx: float = doors[k]
		nodes["bo%d" % k] = Vector3(dx, 0, zbo)
		edges.append(["bo%d" % k, _nearest_of(nodes, Vector3(dx, 0, zb), "b")])
		if k > 0:
			edges.append(["bo%d" % (k - 1), "bo%d" % k])
	# The bodega walkway also runs to both ends (crates at the corners are reachable).
	nodes["bo_l"] = Vector3(x0 + 0.6, 0, zbo)
	nodes["bo_r"] = Vector3(x1 - 0.6, 0, zbo)
	edges.append(["bo_l", "bo0"])
	edges.append(["bo%d" % (doors.size() - 1), "bo_r"])
	L.nodes = nodes
	L.edges = edges
	L.home = {"tindera": nodes["w0"], "restocker": nodes["b%d" % n], "manager": nodes["f%d" % (n / 2)]}
	return L


static func _nearest_of(nodes: Dictionary, p: Vector3, prefix: String) -> String:
	var best := ""
	var bd := INF
	for k in nodes:
		var ks := str(k)
		if not ks.begins_with(prefix) or not ks.substr(prefix.length()).is_valid_int():
			continue
		var dd: float = (nodes[k] as Vector3).distance_to(p)
		if dd < bd:
			bd = dd
			best = ks
	return best


## True when point `p` (ground) is inside any solid of the layout, grown by `pad`.
static func blocked(L: Dictionary, p: Vector3, pad := 0.0) -> bool:
	for r: Rect2 in L.get("solids", []):
		if r.grow(pad).has_point(Vector2(p.x, p.z)):
			return true
	return false


## A shelf face's stand point: in the aisle, `t` (0..1) of the way along it, a step out from the shelf.
static func stand(face: Dictionary, t: float) -> Vector3:
	var r: Rect2 = face.rect
	var nrm: Vector3 = face.normal
	var x := r.position.x + (r.size.x if nrm.x > 0 else 0.0) + nrm.x * 0.55
	var z := lerpf(r.end.y, r.position.y, clampf(t, 0.0, 1.0))
	return Vector3(x, 0, z)


## Which shelf category each product sits in.
const PRODUCT_CAT := {"sardinas": "Canned goods", "canton": "Noodles", "kape": "Coffee and drinks",
	"softdrinks": "Coffee and drinks", "pandesal": "Bakery", "itlog": "Eggs and dairy", "sabon": "Household",
	"bigas": "Rice and grains", "corned": "Canned goods", "gatas": "Eggs and dairy", "chicharon": "Snacks",
	"mami": "Noodles", "tinapay": "Bakery", "juice": "Coffee and drinks", "shampoo": "Personal care",
	"toyo": "Condiments", "suka": "Condiments", "toothpaste": "Personal care", "biskwit": "Snacks", "patis": "Condiments"}
## Shelf length one product takes (four across, 0.34 m apart).
const SEG := 1.55


## Where each product sits (`order`: product ids; `cats`: id -> category): on the first shelf face of its
## category, one SEG stretch each from the front end back. Each slot: pos (first unit, on the 0.75 m
## board), dir (along the shelf), face (yaw the goods face), stand (where staff stand to reach it), tag_pos,
## target_center/size (the click box), rows (offsets of the 2nd and 3rd group of four), face_i, seg.
static func product_slots(L: Dictionary, cats: Dictionary, order: Array) -> Dictionary:
	var faces: Array = L.faces
	var used := {}
	var out := {}
	for pid in order:
		var cat: String = cats.get(pid, "")
		var fi := -1
		for i in faces.size():
			if CATEGORIES[i % CATEGORIES.size()] == cat:
				fi = i
				break
		if fi < 0:
			fi = order.find(pid) % faces.size()
		var k := int(used.get(fi, 0))
		used[fi] = k + 1
		var f: Dictionary = faces[fi]
		var rr: Rect2 = f.rect
		var nrm: Vector3 = f.normal
		var face_x := rr.position.x + (rr.size.x if nrm.x > 0.0 else 0.0)
		var z0 := rr.end.y - 0.2 - k * SEG
		out[pid] = {"pos": Vector3(face_x - nrm.x * 0.2, 0.75, z0), "dir": Vector3(0, 0, -1), "face": atan2(nrm.x, nrm.z),
			"stand": Vector3(face_x + nrm.x * 0.6, 0, z0 - 0.62),
			"tag_pos": Vector3(face_x + nrm.x * 0.14, 0.62, z0 - 0.62),
			"target_center": Vector3(face_x + nrm.x * 0.05, 1.15, z0 - 0.62), "target_size": Vector3(0.5, 0.95, 1.4),
			"rows": [Vector3.ZERO, Vector3(-nrm.x * 0.13, 0, 0), Vector3(0, 0.75, 0)], "face_i": fi, "seg": k}
	return out


## The sari-sari store's footprint (the town's voxel building).
const SARI_RECT := Rect2(-5.0, -12.25, 10.0, 8.0)
const PAD_STEP := 3.0
const PAD_REACH := 6.5   # lot pads sit within a tower's reach of a creature lane (strategic spots only)
const PAD_CLEAR := 1.2   # a pad keeps this far from the building


## Tower pads on the lot the store grows into (a fixed list: tower ids stay stable). A pad is open while
## the building that stands does not cover it (pad_open): the sari-sari store leaves the whole plot behind
## it for towers guarding the north lanes; every tier covers more of it.
static func lot_pads() -> PackedVector3Array:
	var out := PackedVector3Array()
	var area := MAX_RECT.grow(-0.8)   # 2.4 m clear of the town's own pads (kept 1.6 m off the lot)
	var z := area.position.y + 0.5
	while z <= area.end.y - 0.5:
		var x := area.position.x + 0.5
		while x <= area.end.x - 0.5:
			var p := Vector3(x, 0.25, z)
			var lane := LaneMap.dist_to_lanes(p)
			if lane >= 1.6 and lane <= PAD_REACH and not SARI_RECT.grow(PAD_CLEAR).has_point(Vector2(x, z)):
				out.append(p)
			x += PAD_STEP
		z += PAD_STEP
	return out


## Tower pads on a grown store's flat roof: from tier 4 the building covers the whole lot, so the roof
## takes over. [from tier, x, z], each inside the footprint of the tier it opens at (a pad never moves).
const ROOF_PADS := [[2, -5.95, -7.4], [2, 4.1, -7.4], [4, -6.3, -15.4], [4, 4.1, -15.4], [5, -7.6, -19.0], [5, 4.6, -19.0]]
const ROOF_Y := 4.05   # the roof's top (StoreInterior.GROWN_H + 0.2) plus a pad's 0.25


static func roof_pads() -> PackedVector3Array:
	var out := PackedVector3Array()
	for r in ROOF_PADS:
		out.append(Vector3(float(r[1]), ROOF_Y, float(r[2])))
	return out


## Is roof pad `i` up yet at `tier`?
static func roof_open(i: int, tier: int) -> bool:
	return i >= 0 and i < ROOF_PADS.size() and tier >= int(ROOF_PADS[i][0])


## The building's footprint at `tier`.
static func footprint(tier: int) -> Rect2:
	var L := build(tier)
	return L.rect if not L.is_empty() else SARI_RECT


## Is this lot spot free of the building at `tier` (with PAD_CLEAR around it)?
static func pad_open(p: Vector3, tier: int) -> bool:
	return not footprint(tier).grow(PAD_CLEAR).has_point(Vector2(p.x, p.z))
