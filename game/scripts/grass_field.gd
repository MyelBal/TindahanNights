class_name GrassField
extends MultiMeshInstance3D
## Thousands of small grass blades on the ground, swaying in the wind and bending away from players.

const CELL := 0.25
const SHADER := preload("res://shaders/grass.gdshader")

const FLOWER_CHANCE := 0.012
const FLOWERS := [Color("ff8fb1"), Color("ffd166"), Color("f4efe6"), Color("c9a4f5")]

var _mat: ShaderMaterial


## `points` are top-centers of ground voxels; `colors` the ground color under each (sRGB).
func setup(points: PackedVector3Array, colors: PackedColorArray, blades_per_point := 3, rng_seed := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed + 1
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var mesh := blade_mesh()
	mesh.surface_set_material(0, _mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = points.size() * blades_per_point
	var xforms := scatter(points, blades_per_point, rng_seed)
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		var col := colors[i / blades_per_point]
		if rng.randf() < FLOWER_CHANCE:
			col = FLOWERS[rng.randi() % FLOWERS.size()]  # a few blades become tiny flowers
		var k := rng.randf_range(0.9, 1.12)
		mm.set_instance_color(i, Color(col.r * k, col.g * k * rng.randf_range(0.98, 1.06), col.b * k))
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_player_positions(PackedVector3Array())


## Blade transforms: `blades_per_point` per point, each randomly placed inside that point's 0.25 m cell.
static func scatter(points: PackedVector3Array, blades_per_point: int, rng_seed: int) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var out: Array[Transform3D] = []
	for base in points:
		for b in blades_per_point:
			var pos := base + Vector3(rng.randf_range(-0.5, 0.5) * CELL, 0.0, rng.randf_range(-0.5, 0.5) * CELL)
			var height := rng.randf_range(0.14, 0.34)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, height, 1.0))
			basis = Basis(Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU), rng.randf_range(-0.25, 0.25)) * basis
			out.append(Transform3D(basis, pos))
	return out


## Up to 4 positions; grass near them bends away.
func set_player_positions(arr: PackedVector3Array) -> void:
	if _mat == null:
		return
	var v: Array[Vector4] = []
	for k in 4:
		v.append(Vector4(arr[k].x, arr[k].y, arr[k].z, 1.0) if k < arr.size() else Vector4.ZERO)
	_mat.set_shader_parameter("players", v)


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
