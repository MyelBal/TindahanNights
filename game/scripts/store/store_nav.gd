class_name StoreNav
extends RefCounted
## Walkways inside the store for the staff (and pets): a small hand-placed graph along the aisles, through
## the bodega door and behind the counter, so nobody walks through a shelf or a wall. The town navmesh is
## too coarse for the store's narrow aisles. Store floor coordinates (meters), y = 0.

const NODES := {
	"counter": Vector3(1.9, 0, -5.4),        # the tindera's spot
	"window": Vector3(0.35, 0, -5.25),
	"front_mid": Vector3(-0.8, 0, -5.6),
	"front_left": Vector3(-3.3, 0, -5.6),
	"left_mid": Vector3(-3.3, 0, -7.6),
	"left_back": Vector3(-3.3, 0, -10.3),
	"back_mid": Vector3(-1.7, 0, -10.62),       # between the gondola's back end and the back wall shelf
	"gondola_back": Vector3(0.45, 0, -10.35),
	"gondola_front": Vector3(-0.6, 0, -6.1),   # just in front of the centre gondola (x -1.25..0, z -10..-6.5)
	"right_mid": Vector3(1.6, 0, -7.6),
	"fridge_front": Vector3(0.9, 0, -9.9),
	"restocker": Vector3(1.6, 0, -8.8),      # the restocker's spot
	"bodega_door": Vector3(3.25, 0, -9.0),
	"bodega": Vector3(3.4, 0, -10.6),
	# The west wing (open from Dale): through its doorway at the front-left of the west wall.
	"wing_door_in": Vector3(-4.3, 0, -5.4),
	"wing_door_out": Vector3(-5.8, 0, -5.4),
	"wing_hub": Vector3(-7.75, 0, -5.8),
	"wing_front_w": Vector3(-8.3, 0, -5.3),
	"wing_aisle_mid": Vector3(-7.75, 0, -8.6),
	"wing_aisle_back": Vector3(-7.75, 0, -10.6),
}
## The store's solid shelf footprints on the floor (town_builder._store): left wall shelf, back wall shelf,
## centre gondola, fridge, glass cabinet, counter, and the bodega partition beside its door.
const SOLIDS := [Rect2(-4.75, -11.0, 0.5, 5.0), Rect2(-4.25, -11.75, 3.75, 0.5), Rect2(-1.25, -10.0, 1.25, 3.5),
	Rect2(0.0, -11.75, 1.75, 1.0), Rect2(4.0, -9.0, 0.75, 2.5), Rect2(-2.0, -4.75, 4.0, 0.5),
	Rect2(2.25, -9.6, 0.75, 0.2), Rect2(3.75, -9.6, 1.0, 0.2)]


static func inside_solid(p: Vector3) -> bool:
	if active():
		return StoreLayout.blocked(layout, p)
	for r in SOLIDS:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false


## Half the width of a pet: a spot is free for a pet when its whole body clears every solid.
const PET_R := 0.35


## The sari-sari store's shop floor (behind the counter, inside the walls and wall shelves).
const FLOOR := Rect2(-4.2, -11.2, 8.15, 5.9)
## Anything this close around the store counts as "in the store" (a drop there must land on its floor).
const STORE_ZONE := Rect2(-5.0, -12.0, 10.0, 8.6)


## Is a point on the store floor (the shop floor, or the west wing when `wing`)?
static func on_floor(q: Vector3, wing: bool) -> bool:
	if active():
		return true
	return q.x < -5.0 if wing else FLOOR.has_point(Vector2(q.x, q.z))


## Is a body of radius `r` standing at `p` clear of every shelf, counter and partition?
static func clear_at(p: Vector3, r: float) -> bool:
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r),
			Vector2(r, r) * 0.7, Vector2(-r, r) * 0.7, Vector2(r, -r) * 0.7, Vector2(-r, -r) * 0.7]:
		if inside_solid(p + Vector3(o.x, 0, o.y)):
			return false
	return true


## Inside the old store's plank walls (town_builder._store: voxels x -20..19, z -48..-17), and its two openings in
## the side walls as [x the wall stands at, z from, z to]: the east door and the west wing's doorway.
const INSIDE := Rect2(-4.75, -11.75, 9.5, 7.5)
const OPENINGS := [[4.875, -5.95, -5.3], [-4.875, -5.95, -5.05]]
const STEP_R := 0.22


## Can something walking on the floor go from `a` to the next spot `b`? Not into a shelf, the counter or a
## partition (STEP_R clear round it), and not through the store's walls, only its doorways (a grown store's
## walls are in its layout's solids). A step out of a solid is always allowed, so nothing stays stuck in one.
static func step_ok(a: Vector3, b: Vector3) -> bool:
	if not clear_at(b, STEP_R) and clear_at(a, STEP_R):
		return false
	if active() or INSIDE.has_point(Vector2(a.x, a.z)) == INSIDE.has_point(Vector2(b.x, b.z)):
		return true
	for o: Array in OPENINGS:
		if absf(b.x - float(o[0])) < 0.6 and b.z > float(o[1]) and b.z < float(o[2]):
			return true
	return false


## The nearest floor spot to `p` where a body of radius `r` fits (rings of 0.2 m out to 2.4 m, preferring
## the side toward `toward`); the nearest walkway node if nothing fits. y = 0.
static func free_floor(p: Vector3, r: float, toward := Vector3.INF) -> Vector3:
	var base := Vector3(p.x, 0, p.z)
	var wing := base.x < -5.0
	var indoors := active() or wing or STORE_ZONE.has_point(Vector2(base.x, base.z))
	if clear_at(base, r) and (not indoors or on_floor(base, wing)):
		return base
	var best := Vector3.INF
	var bd := INF
	for ring in range(1, 13):
		var rad := ring * 0.2
		for k in 16:
			var a := TAU * k / 16.0
			var q := base + Vector3(cos(a), 0, sin(a)) * rad
			if not clear_at(q, r) or (indoors and not on_floor(q, wing)):
				continue
			var score := rad + (0.0 if toward == Vector3.INF else 0.15 * Vector2(q.x - toward.x, q.z - toward.z).length())
			if score < bd:
				bd = score
				best = q
		if best != Vector3.INF:
			return best
	var n: Vector3 = (layout.nodes[nearest(p)] if active() else NODES[nearest(p)])
	return Vector3(n.x, 0, n.z)


## Does the straight walk from a to b stay clear of every solid (sampled every 0.15 m)?
static func clear_line(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var steps := maxi(1, int(ceil(d / 0.15)))
	for i in steps + 1:
		if inside_solid(a.lerp(b, float(i) / steps)):
			return false
	return true


## Walkway spots pets wander to (never inside a shelf): the shop floor, and the wing's once it is open.
const PET_SPOTS := ["counter", "front_mid", "front_left", "left_mid", "left_back", "back_mid", "gondola_front",
	"right_mid", "fridge_front", "restocker"]
const WING_PET_SPOTS := ["wing_hub", "wing_front_w", "wing_aisle_mid", "wing_aisle_back", "wing_door_out"]
const EDGES := [["counter", "window"], ["window", "front_mid"], ["front_mid", "front_left"], ["front_left", "left_mid"],
	["left_mid", "left_back"], ["left_back", "back_mid"], ["back_mid", "gondola_back"], ["gondola_back", "fridge_front"], ["fridge_front", "restocker"],
	["restocker", "right_mid"], ["right_mid", "counter"], ["front_mid", "gondola_front"], ["right_mid", "bodega_door"], ["restocker", "bodega_door"], ["bodega_door", "bodega"],
	["front_left", "wing_door_in"], ["wing_door_in", "wing_door_out"], ["wing_door_out", "wing_hub"], ["wing_hub", "wing_front_w"],
	["wing_hub", "wing_aisle_mid"], ["wing_aisle_mid", "wing_aisle_back"]]

static var _astar: AStar3D
static var _ids := {}
## A grown store's layout (StoreLayout.build) while one stands; {} for the sari-sari store.
static var layout: Dictionary = {}
static var _lay_astar: AStar3D
static var _lay_ids := {}


static func use_layout(L: Dictionary) -> void:
	layout = L
	_lay_astar = null
	_lay_ids = {}
	if L.is_empty():
		return
	_lay_astar = AStar3D.new()
	var i := 0
	for k in L.nodes:
		_lay_astar.add_point(i, L.nodes[k])
		_lay_ids[k] = i
		i += 1
	for e in L.edges:
		_lay_astar.connect_points(_lay_ids[e[0]], _lay_ids[e[1]])


static func active() -> bool:
	return not layout.is_empty()


## A named spot in whichever store stands (the sari-sari names, mapped onto a grown store's layout).
static func spot(name: String) -> Vector3:
	if not active():
		if name == "scratch":
			return NODES.left_mid + Vector3(-0.35, 0, 0)
		if name == "manager":
			return Vector3(-1.9, 0, -6.4)
		if name == "restocker2":
			return NODES.restocker + Vector3(0, 0, 0.8)
		return NODES.get(name, NODES.counter)
	var n: Dictionary = layout.nodes
	match name:
		"window":
			return n["w0"]
		"counter":
			return n["w0"] + Vector3(1.0, 0, -0.35)
		"restocker":
			return layout.home.restocker
		"restocker2":
			return n["b0"]
		"manager":
			return layout.home.manager
		"bodega":
			return n["bo%d" % (layout.doors.size() - 1)]
		"scratch":
			var f: Dictionary = layout.faces[0]
			return StoreLayout.stand(f, 0.5) + Vector3(-0.3, 0, 0)
	return n["f0"]


## Walkway spots pets wander to and the manager checks on.
static func wander_spots(with_wing: bool) -> Array:
	var out: Array = []
	if active():
		for k in layout.nodes:
			var ks := str(k)
			if ks.begins_with("f") or ks.begins_with("a") or (ks.begins_with("b") and not ks.begins_with("bo")):
				out.append(layout.nodes[k])
		return out
	for k in PET_SPOTS:
		out.append(NODES[k])
	if with_wing:
		for k in WING_PET_SPOTS:
			out.append(NODES[k])
	return out


static func _graph() -> AStar3D:
	if _astar == null:
		_astar = AStar3D.new()
		var i := 0
		for k in NODES:
			_astar.add_point(i, NODES[k])
			_ids[k] = i
			i += 1
		for e in EDGES:
			_astar.connect_points(_ids[e[0]], _ids[e[1]])
	return _astar


## The walkway node nearest to a point (wing nodes only for points inside the wing, x < -5).
static func nearest(p: Vector3) -> String:
	var best := ""
	var bd := INF
	if active():
		for k in layout.nodes:
			var q: Vector3 = layout.nodes[k]
			var dq := Vector2(p.x - q.x, p.z - q.z).length()
			if dq < bd:
				bd = dq
				best = k
		return best
	var in_wing := p.x < -5.0
	for k in NODES:
		if str(k).begins_with("wing_") and str(k) != "wing_door_in" and not in_wing:
			continue
		if in_wing and not str(k).begins_with("wing_"):
			continue
		var d := Vector2(p.x - NODES[k].x, p.z - NODES[k].z).length()
		if d < bd:
			bd = d
			best = k
	return best


## The nearest walkway node reachable in a straight line from `p` without crossing a shelf (the nearest
## node if none is).
static func nearest_clear(p: Vector3) -> String:
	var best := nearest(p)
	var bd := INF
	var nodes: Dictionary = layout.nodes if active() else NODES
	var in_wing := p.x < -5.0
	for k in nodes:
		if not active():
			if str(k).begins_with("wing_") and str(k) != "wing_door_in" and not in_wing:
				continue
			if in_wing and not str(k).begins_with("wing_"):
				continue
		var q: Vector3 = nodes[k]
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < bd and clear_line(p, q):
			bd = d
			best = k
	return best


## A walking route from `from` to `to`: onto the nearest walkway, along it, then off to the target.
static func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var g := _lay_astar if active() else _graph()
	var ids: Dictionary = _lay_ids if active() else _ids
	var a: int = ids[nearest_clear(from)]
	var b: int = ids[nearest_clear(to)]
	var out := PackedVector3Array()
	for p in g.get_point_path(a, b):
		out.append(Vector3(p.x, 0, p.z))
	out.append(Vector3(to.x, 0, to.z))
	return out
