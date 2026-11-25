class_name GrassField
extends Node3D
## Thousands of small grass blades on the ground, swaying in the wind and bending away from players.
## Split into CHUNK x CHUNK m multimeshes: the renderer culls each one against the camera's view on its own
## (only what is on screen is drawn) and fades it out past FADE_END (no popping when you turn or walk).
## One shared material for every grass field (town, the store's lot, the outskirts streamer), so the
## players' bending reaches all of them.

const CELL := 0.25
const CHUNK := 8.0
const FADE_END := 70.0     # past the farthest third-person zoom (46 m), so grass by the player never fades
const FADE_MARGIN := 12.0
const SHADER := preload("res://shaders/grass.gdshader")

const FLOWER_CHANCE := 0.012
const FLOWERS := [Color("ff8fb1"), Color("ffd166"), Color("f4efe6"), Color("c9a4f5")]

## Distance (m) past which chunks fade out; a lower graphics level shortens it (set_fade_end). It applies to
## chunks built afterwards, so a field that changes level rebuilds through set_density / the streamer's set_quality.
static var fade_end := FADE_END

static var _shared: ShaderMaterial
static var _mesh: ArrayMesh


static func shared_material() -> ShaderMaterial:
	if _shared == null:
		GfxGlobals.ensure()   # the grass shader reads the gfx_level global, which must exist before it compiles
		_shared = ShaderMaterial.new()
		_shared.shader = SHADER
	return _shared


## The blade mesh with the shared material (one for every field).
static func shared_mesh() -> ArrayMesh:
	if _mesh == null:
		_mesh = blade_mesh()
		_mesh.surface_set_material(0, shared_material())
	return _mesh


## Past this many meters, grass chunks built from now on fade out (default FADE_END).
static func set_fade_end(m: float) -> void:
	fade_end = m


## Whether a spot is kept at density share `d` (0..1): a fixed hash of its position against `d`, so a higher
## share only ADDS spots to a lower one (the same spots stay, nothing reshuffles) and d >= 1 keeps them all.
static func keeps_spot(p: Vector3, d: float) -> bool:
	if d >= 1.0:
		return true
	var h := absi(hash(Vector3i(roundi(p.x * 8.0), roundi(p.y * 8.0), roundi(p.z * 8.0)) + Vector3i(17, 31, 5)))
	return float(h % 10000) / 10000.0 < d


## Blades per spot at density share `d`: a thinner field also gets 2 blades instead of 3 (never more than asked).
static func blades_for(blades_per_point: int, d: float) -> int:
	return mini(blades_per_point, 2) if d < 0.6 else blades_per_point


var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _blades := 3
var _seed := 7
var _density := 1.0


## `points` are top-centers of ground voxels; `colors` the ground color under each (sRGB).
func setup(points: PackedVector3Array, colors: PackedColorArray, blades_per_point := 3, rng_seed := 7) -> void:
	_points = points
	_colors = colors
	_blades = blades_per_point
	_seed = rng_seed
	_rebuild()
	set_player_positions(PackedVector3Array())


## Rebuild this field's chunks at density share `d` (0..1) from the same points and colors: only a stable subset
## of the spots stays (see keeps_spot) and a thin field has 2 blades per spot. Call it when the graphics level changes.
func set_density(d: float) -> void:
	d = clampf(d, 0.0, 1.0)
	if is_equal_approx(d, _density):
		return
	_density = d
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var buckets := {}   # chunk -> [points, colors]; made from ALL spots so each chunk keeps its seed at any density
	for i in _points.size():
		var p := _points[i]
		var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
		if not buckets.has(key):
			buckets[key] = [PackedVector3Array(), PackedColorArray()]
		buckets[key][0].append(p)
		buckets[key][1].append(_colors[i])
	var k := 0
	for key in buckets:
		var pts := PackedVector3Array()
		var cols := PackedColorArray()
		for i in buckets[key][0].size():
			if keeps_spot(buckets[key][0][i], _density):
				pts.append(buckets[key][0][i])
				cols.append(buckets[key][1][i])
		if not pts.is_empty():
			add_child(make_instance(buffer(pts, cols, blades_for(_blades, _density), _seed + k)))
		k += 1


## A multimesh buffer (MultiMesh.buffer: 12 floats of transform + 4 of color per blade) for `points`.
## Every spot's blades come from its own seed, so a lighter patch is a subset of the full one (upgrading
## only adds blades; none jump). Pure math: safe to run on a worker thread.
static func buffer(points: PackedVector3Array, colors: PackedColorArray, blades_per_point: int, rng_seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	var out := PackedFloat32Array()
	out.resize(points.size() * blades_per_point * 16)
	var j := 0
	for i in points.size():
		var base := points[i]
		rng.seed = _spot_seed(base, rng_seed)
		for bl in blades_per_point:
			var t := _blade(rng, base)
			var col := colors[i]
			if rng.randf() < FLOWER_CHANCE:
				col = FLOWERS[rng.randi() % FLOWERS.size()]  # a few blades become tiny flowers
			var kk := rng.randf_range(0.9, 1.12)
			var c := Color(col.r * kk, col.g * kk * rng.randf_range(0.98, 1.06), col.b * kk)
			var b := t.basis
			for v in [b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z, c.r, c.g, c.b, 1.0]:
				out[j] = v
				j += 1
	return out


static func _spot_seed(base: Vector3, rng_seed: int) -> int:
	return rng_seed + hash(Vector3i(roundi(base.x * 8.0), roundi(base.y * 8.0), roundi(base.z * 8.0)))


## One blade at a spot: somewhere in its 0.25 m cell, its own height, turn and lean.
static func _blade(rng: RandomNumberGenerator, base: Vector3) -> Transform3D:
	var pos := base + Vector3(rng.randf_range(-0.5, 0.5) * CELL, 0.0, rng.randf_range(-0.5, 0.5) * CELL)
	var height := rng.randf_range(0.14, 0.34)
	var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, height, 1.0))
	basis = Basis(Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU), rng.randf_range(-0.25, 0.25)) * basis
	return Transform3D(basis, pos)


## One chunk of grass from a buffer (main thread).
static func make_instance(buf: PackedFloat32Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = shared_mesh()
	mm.instance_count = buf.size() / 16
	if mm.instance_count > 0:
		mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = fade_end
	mi.visibility_range_end_margin = FADE_MARGIN
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mi


## Blade transforms: `blades_per_point` per point, each randomly placed inside that point's 0.25 m cell
## (the same blades `buffer` makes, without colors).
static func scatter(points: PackedVector3Array, blades_per_point: int, rng_seed: int) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	var out: Array[Transform3D] = []
	for base in points:
		rng.seed = _spot_seed(base, rng_seed)
		for bl in blades_per_point:
			out.append(_blade(rng, base))
			rng.randf()   # the draws buffer spends on color, so both make the same blades
			rng.randf_range(0.9, 1.12)
			rng.randf_range(0.98, 1.06)
	return out


## Up to 4 positions; grass near them bends away (every field shares the material).
func set_player_positions(arr: PackedVector3Array) -> void:
	var v: Array[Vector4] = []
	for k in 4:
		v.append(Vector4(arr[k].x, arr[k].y, arr[k].z, 1.0) if k < arr.size() else Vector4.ZERO)
	shared_material().set_shader_parameter("players", v)


## Two crossed tapered quads, 1 unit tall (scaled per instance). UV.y = 0 at the root, 1 at the tip.
static func blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0, PI * 0.5]:
		var r := Vector3(cos(a), 0.0, sin(a))
		var bl := -r * 0.035
		var br := r * 0.035
		var tl := -r * 0.012 + Vector3.UP
		var tr := r * 0.012 + Vector3.UP
		for v in [[bl, 0.0], [tl, 1.0], [tr, 1.0], [bl, 0.0], [tr, 1.0], [br, 0.0]]:
			st.set_uv(Vector2(0.5, v[1]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	return st.commit()
