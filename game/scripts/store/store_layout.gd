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
const COUNTER := 1.0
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
## Building size per tier (outer meters, width along x, depth along z). Tier 1 is the sari-sari store.
const SIZE := {2: Vector2(12, 11), 3: Vector2(14, 13), 4: Vector2(16, 14.5), 5: Vector2(18, 16)}
const WINDOWS := {1: 1, 2: 1, 3: 2, 4: 3, 5: 4}
const RESTOCKERS := {1: 1, 2: 1, 3: 1, 4: 2, 5: 2}
## Shelf categories, in the order they fill the shelf faces (wall shelves first, then gondola sides).
const CATEGORIES := ["Canned goods", "Noodles", "Coffee and drinks", "Bakery", "Eggs and dairy", "Household",
	"Rice and grains", "Snacks", "Personal care", "Condiments", "Frozen", "Sweets"]


static func windows(tier: int) -> int:
	return int(WINDOWS.get(clampi(tier, 1, 5), 1))


static func restockers(tier: int) -> int:
	return int(RESTOCKERS.get(clampi(tier, 1, 5), 1))


## The layout for `tier` (2..5), or {} for the sari-sari store.
static func build(tier: int) -> Dictionary:
	if not SIZE.has(tier):
		return {}
	var size: Vector2 = SIZE[tier]
	var w := size.x
	var d := size.y
	var x0 := -w * 0.5 + WALL                       # inner left
	var x1 := w * 0.5 - WALL                        # inner right
	var back := FRONT_Z - d                         # outer back wall line
	var counter_back := FRONT_Z - COUNTER
	var g_front := counter_back - FRONT_AISLE       # front ends of the gondolas
	var part_z := back + WALL + BODEGA + PARTITION  # store-side face of the partition
	var g_back := part_z + BACK_AISLE               # back ends of the gondolas
	var glen := g_front - g_back
	var inner := (x1 - x0) - 2.0 * WALL_SHELF
	var n := int(floor((inner - AISLE_MIN) / (GONDOLA_W + AISLE_MIN)))
	var aisle := (inner - n * GONDOLA_W) / float(n + 1)
	var L := {"tier": tier, "size": size, "rect": Rect2(-w * 0.5, back, w, d), "aisle": aisle, "gondola_len": glen,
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
		wins.append(-w * 0.5 + w * (k + 0.5) / float(nw))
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
