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
	"back_mid": Vector3(-1.7, 0, -10.45),
	"gondola_front": Vector3(-0.6, 0, -7.9),
	"right_mid": Vector3(1.6, 0, -7.6),
	"fridge_front": Vector3(0.9, 0, -9.9),
	"restocker": Vector3(1.6, 0, -8.8),      # the restocker's spot
	"bodega_door": Vector3(3.25, 0, -9.0),
	"bodega": Vector3(3.4, 0, -10.6),
}
const EDGES := [["counter", "window"], ["window", "front_mid"], ["front_mid", "front_left"], ["front_left", "left_mid"],
	["left_mid", "left_back"], ["left_back", "back_mid"], ["back_mid", "fridge_front"], ["fridge_front", "restocker"],
	["restocker", "right_mid"], ["right_mid", "counter"], ["front_mid", "gondola_front"], ["gondola_front", "left_mid"],
	["gondola_front", "right_mid"], ["right_mid", "bodega_door"], ["restocker", "bodega_door"], ["bodega_door", "bodega"]]

static var _astar: AStar3D
static var _ids := {}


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


## The walkway node nearest to a point.
static func nearest(p: Vector3) -> String:
	var best := ""
	var bd := INF
	for k in NODES:
		var d := Vector2(p.x - NODES[k].x, p.z - NODES[k].z).length()
		if d < bd:
			bd = d
			best = k
	return best


## A walking route from `from` to `to`: onto the nearest walkway, along it, then off to the target.
static func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var g := _graph()
	var a: int = _ids[nearest(from)]
	var b: int = _ids[nearest(to)]
	var out := PackedVector3Array()
	for p in g.get_point_path(a, b):
		out.append(Vector3(p.x, 0, p.z))
	out.append(Vector3(to.x, 0, to.z))
	return out
