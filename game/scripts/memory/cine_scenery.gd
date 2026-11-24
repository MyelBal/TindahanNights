class_name CineScenery
extends Node3D
## The world around a memory set, so no set floats in a void: ground to the horizon, a street with cars
## driving both ways, rows of trees, buildings and houses further out, and clouds drifting overhead.
## Built once from a few options; cars and clouds move while the set is shown.
##
## Options (all optional):
##   ground: Color          the ground color (grass by default)
##   road: {"axis": "x"|"z", "at": float, "len": float}   a street (center offset across its axis)
##   cars: int              cars on the street (both lanes)
##   clear: Array[Rect2]    areas (x, z relative to the origin) to keep empty: the set itself
##   trees: int, blocks: int, radius: float (how far out things go), clouds: int
##   night: bool            lit windows and headlights
##   seed: int

var _cars: Array[Dictionary] = []
var _clouds: Array[Node3D] = []
var _road := {}


static func make(origin: Vector3, opts: Dictionary) -> CineScenery:
	var s := CineScenery.new()
	s.name = "Scenery"
	s.position = origin
	s._build(opts)
	return s


func _build(o: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.get("seed", 7))
	var night := bool(o.get("night", false))
	var radius := float(o.get("radius", 60.0))
	var clear: Array = (o.get("clear", []) as Array).duplicate()
	# Ground out to the horizon (the set's own floor sits on top of it).
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 4.0, radius * 4.0)
	pm.material = _mat(o.get("ground", Color("7fae5a")))
	g.mesh = pm
	g.position.y = -0.04
	add_child(g)
	if o.has("road"):
		_road = o.road
		_build_road(rng, int(o.get("cars", 6)), night)
		clear.append(_road_rect())
	for i in int(o.get("trees", 30)):
		var p := _spot(rng, clear, radius * 0.25, radius)
		if p != Vector3.INF:
			_tree(p, rng)
	for i in int(o.get("blocks", 14)):
		var p := _spot(rng, clear, radius * 0.45, radius * 1.1)
		if p != Vector3.INF:
			_building(p, rng, night)
	for i in int(o.get("clouds", 9)):
		var c := _cloud(rng, night)
		c.position = Vector3(rng.randf_range(-radius, radius), rng.randf_range(26.0, 42.0), rng.randf_range(-radius, radius))
		c.set_meta("v", rng.randf_range(0.5, 1.3))
		add_child(c)
		_clouds.append(c)


## A free spot between `r0` and `r1` from the origin, outside every `clear` rect (or INF).
func _spot(rng: RandomNumberGenerator, clear: Array, r0: float, r1: float) -> Vector3:
	for k in 12:
		var a := rng.randf() * TAU
		var r := rng.randf_range(r0, r1)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var ok := true
		for c: Rect2 in clear:
			if c.grow(2.5).has_point(Vector2(p.x, p.z)):
				ok = false
				break
		if ok:
			return p
	return Vector3.INF


func _road_rect() -> Rect2:
	var at := float(_road.get("at", 0.0))
	var l := float(_road.get("len", 160.0))
	return Rect2(at - 5.5, -l * 0.5, 11.0, l) if _road.get("axis", "z") == "z" else Rect2(-l * 0.5, at - 5.5, l, 11.0)


func _build_road(rng: RandomNumberGenerator, n: int, night: bool) -> void:
	var r := _road_rect()
	var along_z: bool = _road.get("axis", "z") == "z"
	_box(Vector3(r.get_center().x, -0.02, r.get_center().y), Vector3(r.size.x, 0.04, r.size.y), Color("4b4e56"))
	var at := float(_road.get("at", 0.0))
	for side in [-1, 1]:   # sidewalks
		var off: float = at + side * 4.75
		_box(Vector3(off, 0.05, 0) if along_z else Vector3(0, 0.05, off), Vector3(1.5, 0.14, r.size.y) if along_z else Vector3(r.size.x, 0.14, 1.5), Color("c9c2b2"))
	var l := float(_road.get("len", 160.0))
	var k := -l * 0.5
	while k < l * 0.5:   # dashed center line
		_box(Vector3(at, 0.005, k) if along_z else Vector3(k, 0.005, at), Vector3(0.15, 0.02, 1.6) if along_z else Vector3(1.6, 0.02, 0.15), Color("e9e2c8"))
		k += 4.0
	var colors := [Color("d94a3a"), Color("f2f2ee"), Color("3a6fd8"), Color("f4c542"), Color("4a4a52"), Color("3fa36a"), Color("e98a3a")]
	for i in n:
		var lane: int = -1 if i % 2 == 0 else 1
		var car := _car(colors[rng.randi() % colors.size()], i % 5 == 4, night)
		add_child(car)
		_cars.append({"node": car, "lane": lane, "s": rng.randf_range(-l * 0.5, l * 0.5), "v": rng.randf_range(6.0, 10.0)})


## A car (or, for `jeep`, a long jeepney-style ride) facing +Z.
func _car(c: Color, jeep: bool, night: bool) -> Node3D:
	var n := Node3D.new()
	var length := 4.6 if jeep else 3.6
	_box(Vector3(0, 0.55, 0), Vector3(1.7, 0.55, length), c, n)
	_box(Vector3(0, 1.05, -0.2 if not jeep else 0.0), Vector3(1.55, 0.5, length * (0.5 if not jeep else 0.85)), c.lightened(0.15) if jeep else Color("2a3140"), n)
	if jeep:
		_box(Vector3(0, 1.33, 0), Vector3(1.75, 0.08, length * 0.9), Color("e9e2c8"), n)
	for x in [-0.8, 0.8]:
		for z in [-length * 0.32, length * 0.32]:
			_box(Vector3(x, 0.3, z), Vector3(0.25, 0.6, 0.6), Color("1c1c20"), n)
	for x in [-0.55, 0.55]:
		_box(Vector3(x, 0.62, length * 0.5), Vector3(0.3, 0.16, 0.05), Color("fff6d0"), n, 3.0 if night else 0.6)
		_box(Vector3(x, 0.62, -length * 0.5), Vector3(0.3, 0.14, 0.05), Color("ff4030"), n, 2.0 if night else 0.4)
	return n


func _tree(p: Vector3, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(2.2, 4.0)
	_box(p + Vector3(0, h * 0.5, 0), Vector3(0.45, h, 0.45), Color("6b4a2f"))
	var greens := [Color("3f7a3a"), Color("4f8f45"), Color("5a9a4a")]
	var r := rng.randf_range(1.4, 2.4)
	for i in 4:
		var o := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.6, 0.6)) * r
		_box(p + Vector3(0, h + r * 0.4, 0) + o, Vector3.ONE * r * rng.randf_range(0.9, 1.3), greens[rng.randi() % greens.size()])


func _building(p: Vector3, rng: RandomNumberGenerator, night: bool) -> void:
	var w := rng.randf_range(6.0, 12.0)
	var d := rng.randf_range(6.0, 10.0)
	var h := rng.randf_range(4.0, 16.0)
	var walls := [Color("e9dcc0"), Color("cfe3d6"), Color("f3d0c0"), Color("d8e2ef"), Color("efe4cc"), Color("c9c4bb")]
	var wall: Color = walls[rng.randi() % walls.size()]
	var b := Node3D.new()
	b.position = p
	b.rotation.y = atan2(-p.x, -p.z)   # facing the set
	add_child(b)
	_box(Vector3(0, h * 0.5, 0), Vector3(w, h, d), wall, b)
	_box(Vector3(0, h + 0.15, 0), Vector3(w + 0.4, 0.3, d + 0.4), wall.darkened(0.3), b)
	var lit := Color("ffd98a") if night else Color("8fb3cf")
	var y := 1.6
	while y < h - 0.8:
		var x := -w * 0.5 + 1.2
		while x < w * 0.5 - 0.8:
			if rng.randf() < 0.8:
				_box(Vector3(x, y, d * 0.5 + 0.02), Vector3(0.9, 1.0, 0.05), lit, b, 1.6 if night and rng.randf() < 0.6 else 0.0)
			x += 1.8
		y += 2.6


func _cloud(rng: RandomNumberGenerator, night: bool) -> Node3D:
	var c := Node3D.new()
	var col := Color("fff6ee") if not night else Color("4a5274")
	for i in rng.randi_range(4, 7):
		var s := Vector3(rng.randf_range(4.0, 9.0), rng.randf_range(1.5, 3.0), rng.randf_range(3.0, 6.0))
		var m := _box(Vector3(rng.randf_range(-6, 6), rng.randf_range(-0.6, 0.8), rng.randf_range(-3, 3)), s, col, c)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var l := float(_road.get("len", 160.0))
	var at := float(_road.get("at", 0.0))
	var along_z: bool = _road.get("axis", "z") == "z"
	for c in _cars:
		c.s = float(c.s) + float(c.v) * delta * float(c.lane)
		if float(c.s) > l * 0.5:
			c.s = -l * 0.5
		elif float(c.s) < -l * 0.5:
			c.s = l * 0.5
		var n: Node3D = c.node
		var lane_off := at + float(c.lane) * 1.9
		n.position = Vector3(lane_off, 0, c.s) if along_z else Vector3(c.s, 0, lane_off)
		n.rotation.y = (0.0 if c.lane > 0 else PI) + (0.0 if along_z else PI * 0.5)
	for cl in _clouds:
		cl.position.x += float(cl.get_meta("v")) * delta
		if cl.position.x > 90.0:
			cl.position.x = -90.0


func _box(pos: Vector3, size: Vector3, c: Color, parent: Node3D = null, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = _mat(c, glow)
	mi.mesh = bm
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


static var _mats := {}


static func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(), glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m
