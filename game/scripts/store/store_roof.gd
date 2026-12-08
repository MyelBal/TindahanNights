class_name StoreRoof
extends Node3D
## The store's roof as a place to fight from at night (user: "go on the rooftop of the store from there i can
## shoot freely"). A ladder leans on the store's right side near the back corner; F at its foot climbs to the
## roof, F at its head climbs down. The sari-sari store's hip roof has a flat top for this (TownBuilder stops
## the roof's layers at T1_RISE), the grown stores have flat roofs behind a parapet already. Up there a rail
## keeps you from walking off, and ground creatures leave you alone: you stand inside the store's footprint,
## which they never chase a player into.
##
## The floor and rail are only for players: they are not under the town's Blockers (the creatures' navmesh
## never sees them) and the rail is on its own layer that bullets pass through, so a shot aimed down over it
## is not eaten by an invisible wall.

const T1_O := Vector3i(-20, 0, -48)     # the sari-sari store's voxel shell (TownBuilder._store)
const T1_SIZE := Vector3i(40, 14, 32)
const T1_OVERHANG := 2
const T1_RISE := 4                      # roof layers before the flat top (each one voxel up and in)
const VOXEL := 0.25                     # TownBuilder.S
const RAIL_LAYER := 1024                # players collide with it (Player's mask), bullets do not (512 is the tower pick bodies)
const RAIL_H := 1.0
const REACH := 1.6                      # how close to the ladder's foot or head F works
const LADDER_BACK := 1.2                # the ladder's least distance from the store's back wall
const PAD_GAP := 1.8                    # its head keeps this far from a rooftop tower pad

var tier := -1                          # the tier built; -1 = none yet
var me: Node3D                          # the local player (World sets it)
var _hint: Label3D
var _body: StaticBody3D
var _l: Dictionary = {}
var _mats := {}                         # one material per colour


## The flat walkable top at `tier`: {rect: Rect2 (x, z), y: its height}.
static func deck(t: int) -> Dictionary:
	if t <= 1:
		var inset := T1_RISE - 1 - T1_OVERHANG   # the top layer, in voxels from the walls
		var x0 := float(T1_O.x + inset) * VOXEL
		var z0 := float(T1_O.z + inset) * VOXEL
		var w := float(T1_SIZE.x - inset * 2) * VOXEL
		var d := float(T1_SIZE.z - inset * 2) * VOXEL
		return {"rect": Rect2(x0, z0, w, d), "y": float(T1_SIZE.y + T1_RISE) * VOXEL}
	var r := StoreLayout.footprint(t).grow(-0.16)   # inside the parapet
	return {"rect": r, "y": StoreLayout.ROOF_Y - 0.25}   # the roof's top (a pad stands 0.25 on it)


## The ladder at `t`: {foot: on the ground beside the right wall, head: on the roof, lean_top: where it rests}.
static func ladder(t: int) -> Dictionary:
	var dk := deck(t)
	var r: Rect2 = dk.rect
	var y: float = dk.y
	var wall_x: float
	var back_z: float
	var rest_y: float
	if t <= 1:
		wall_x = float(T1_O.x + T1_SIZE.x + T1_OVERHANG) * VOXEL   # the eave's edge
		back_z = float(T1_O.z) * VOXEL
		rest_y = float(T1_SIZE.y) * VOXEL
	else:
		wall_x = StoreLayout.footprint(t).end.x
		back_z = StoreLayout.footprint(t).position.y
		rest_y = y + 0.55 + 0.2   # over the parapet
	# From the back corner forward along the right wall to the first spot clear of the open rooftop pads.
	var z := back_z + LADDER_BACK
	var pads := StoreLayout.roof_pads()
	var clear := false
	while not clear and z < r.end.y - 1.0:
		clear = true
		for i in pads.size():
			if StoreLayout.roof_open(i, t) and Vector2(r.end.x - 0.8 - pads[i].x, z - pads[i].z).length() < PAD_GAP:
				clear = false
		if not clear:
			z += 0.2
	return {"foot": Vector3(wall_x + 0.9, 0.0, z), "lean_top": Vector3(wall_x + 0.05, rest_y, z),
		"head": Vector3(r.end.x - 0.8, y, z)}


## What F does for a player at `p` at `t`: "up" at the ladder's foot, "down" at its head, else "".
static func action_at(p: Vector3, t: int) -> String:
	var l := ladder(t)
	if Vector2(p.x - l.foot.x, p.z - l.foot.z).length() < REACH and p.y < 1.5:
		return "up"
	if Vector2(p.x - l.head.x, p.z - l.head.z).length() < REACH and absf(p.y - float(l.head.y)) < 1.2:
		return "down"
	return ""


## Is `p` standing on the roof at `t`?
static func on_roof(p: Vector3, t: int) -> bool:
	var dk := deck(t)
	return (dk.rect as Rect2).has_point(Vector2(p.x, p.z)) and p.y > float(dk.y) - 0.6


## Where a climb lands: up = the ladder's head, a step in from the edge; down = its foot.
static func climb_to(action: String, t: int) -> Vector3:
	var l := ladder(t)
	return (l.head as Vector3) + Vector3(-0.4, 0.1, 0) if action == "up" else (l.foot as Vector3) + Vector3(0.5, 0.1, 0)


func _ready() -> void:
	_hint = Label3D.new()
	_hint.font_size = 44
	_hint.outline_size = 10
	_hint.pixel_size = 0.006
	_hint.modulate = Color("fff1c8")
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.no_depth_test = true
	_hint.offset = Vector2(0, 260)   # on screen above the "You" tag, from any camera angle
	_hint.visible = false
	add_child(_hint)


func _process(_delta: float) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	var t := int(gs.s.get("store_tier", 1))
	if t != tier:
		build(t)
	var act := ""
	if is_instance_valid(me) and str(gs.s.phase) == "night":
		act = action_at(me.global_position, t)
	_hint.visible = act != ""
	if act == "":
		return
	var touch := get_node_or_null("/root/Touch")
	var key := "USE" if touch != null and touch.active else "F"   # a 3D sign: the phone's relabel pass misses it
	_hint.text = "%s  %s" % [key, "climb to the roof" if act == "up" else "climb down"]
	_hint.global_position = ((_l.foot if act == "up" else _l.head) as Vector3) + Vector3(0, 2.0, 0)
	if Input.is_action_just_pressed("interact"):
		climb(act)


## Climb up or down the ladder (the local player only; their position reaches the others with the usual sync).
func climb(act: String) -> void:
	if not is_instance_valid(me) or act == "":
		return
	var to := climb_to(act, tier)
	if me.has_method("teleport"):
		me.teleport(to)   # also resets its synced position and interpolation, so it does not slide there
	else:
		me.global_position = to


## Rebuild the deck's floor, rail and ladder for tier `t` (the store grew).
func build(t: int) -> void:
	tier = t
	for c in get_children():
		if c != _hint:
			c.queue_free()
	_l = ladder(t)
	var dk := deck(t)
	var r: Rect2 = dk.rect
	var y: float = dk.y
	_body = StaticBody3D.new()
	_body.name = "RoofDeck"
	_body.collision_layer = 1   # bullets hit the roof itself
	_body.collision_mask = 0
	add_child(_body)
	_box_shape(_body, Vector3(r.get_center().x, y - 0.1, r.get_center().y), Vector3(r.size.x, 0.2, r.size.y))
	var rail := StaticBody3D.new()
	rail.name = "RoofRail"
	rail.collision_layer = RAIL_LAYER
	rail.collision_mask = 0
	add_child(rail)
	var cy := y + RAIL_H * 0.5
	_box_shape(rail, Vector3(r.get_center().x, cy, r.position.y), Vector3(r.size.x, RAIL_H, 0.1))
	_box_shape(rail, Vector3(r.get_center().x, cy, r.end.y), Vector3(r.size.x, RAIL_H, 0.1))
	_box_shape(rail, Vector3(r.position.x, cy, r.get_center().y), Vector3(0.1, RAIL_H, r.size.y))
	_box_shape(rail, Vector3(r.end.x, cy, r.get_center().y), Vector3(0.1, RAIL_H, r.size.y))
	if t <= 1:
		_wood_rail(r, y)   # the grown stores' parapet is the rail they show
	_ladder_mesh(_l)


func _box_shape(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)


## A bamboo rail round the sari-sari store's flat top: posts every metre or so and two rails.
func _wood_rail(r: Rect2, y: float) -> void:
	var post := Color("8a6a3a")
	var bar := Color("b08a4e")
	var corners := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var n := maxi(1, int(a.distance_to(b) / 1.2))
		for k in n:
			var p := a.lerp(b, float(k) / n)
			_mesh_box(Vector3(p.x, y + 0.45, p.y), Vector3(0.09, 0.9, 0.09), post)
		var mid := (a + b) * 0.5
		var span := a.distance_to(b)
		var along_x := absf(a.y - b.y) < 0.01
		for h in [0.45, 0.88]:
			_mesh_box(Vector3(mid.x, y + h, mid.y), Vector3(span, 0.06, 0.06) if along_x else Vector3(0.06, 0.06, span), bar)


## Two bamboo side poles and rungs, leaning from the foot to the eave (or over the parapet).
func _ladder_mesh(l: Dictionary) -> void:
	var foot: Vector3 = l.foot
	var top: Vector3 = l.lean_top
	var c := Color("c9a25e")
	var holder := Node3D.new()
	holder.name = "Ladder"
	add_child(holder)
	var along := top - foot
	var length := along.length()
	holder.position = (foot + top) * 0.5
	var yv := along.normalized()                               # the poles run foot to top
	var xv := Vector3(along.z, 0, -along.x).normalized()       # the rungs run level, along the wall
	holder.basis = Basis(xv, yv, xv.cross(yv))
	for sx in [-0.25, 0.25]:
		_mesh_box(Vector3(sx, 0, 0), Vector3(0.07, length + 0.3, 0.07), c, holder)
	var rungs := int(length / 0.32)
	for k in rungs:
		_mesh_box(Vector3(0, -length * 0.5 + 0.25 + k * 0.32, 0), Vector3(0.5, 0.05, 0.05), c.darkened(0.15), holder)


func _mesh_box(pos: Vector3, size: Vector3, c: Color, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		_mats[c] = m
	bm.material = _mats[c]
	mi.mesh = bm
	mi.position = pos
	(parent if parent else self).add_child(mi)
