class_name FxKit
extends RefCounted
## The combat effects' looks, shared by the towers, the players' skills, the guns and the final boss. Every
## effect of a kind uses the same mesh and material; what differs (colour, progress, kind) goes in per-instance
## shader parameters, so a busy night makes no new materials. Looks only: nothing here decides a hit.
## Colours and brightness stay under the caps the user asked for (no white blobs on towers).

## fx_ground.gdshader kinds. GAZE, BLIGHT and UNMAKING run t 0..1 through the warning and 1..2 as they land.
const GROUND := {"shock": 0, "gaze": 1, "blight": 2, "unmaking": 3, "heal": 4, "whirl": 5, "kidlat": 6, "scorch": 7}
## fx_orb.gdshader kinds.
const ORB := {"magic": 0, "fire": 1, "flash": 2, "fireball": 3, "ember": 4, "flame": 5}
const SHADERS := {
	"ground": preload("res://shaders/fx_ground.gdshader"),
	"orb": preload("res://shaders/fx_orb.gdshader"),
	"bolt": preload("res://shaders/fx_bolt.gdshader"),
	"column": preload("res://shaders/fx_column.gdshader"),
	"bits": preload("res://shaders/fx_bits.gdshader"),
	"pit": preload("res://shaders/fx_pit.gdshader"),
}
const BIT_SETS := 4   # how many different cube bursts of each size are built (one is picked each time)

static var _mats := {}
static var _meshes := {}
static var _bits := {}


## The one material of a shader.
static func material(name: String) -> ShaderMaterial:
	if not _mats.has(name):
		var m := ShaderMaterial.new()
		m.shader = SHADERS[name]
		if name == "ground":
			m.render_priority = -1   # under the orbs and bolts
		_mats[name] = m
	return _mats[name]


static func _node(mesh: Mesh, mat: String, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("tint", c)
	mi.set_instance_shader_parameter("t", 0.0)
	return mi


## Set how far along an effect is.
static func at(mi: GeometryInstance3D, t: float) -> void:
	mi.set_instance_shader_parameter("t", t)


## Run `mi` from t = 0 to 1 over `life` seconds, then free it.
static func play(mi: GeometryInstance3D, life: float) -> void:
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void: at(mi, k), 0.0, 1.0, life)
	tw.tween_callback(mi.queue_free)


## A ground effect (GROUND kind) whose edge is exactly `radius` from its middle; not yet in the scene.
static func ground(kind: String, c: Color, radius: float) -> MeshInstance3D:
	if not _meshes.has("ground"):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		_meshes["ground"] = pm
	var mi := _node(_meshes["ground"], "ground", c)
	mi.set_instance_shader_parameter("kind", float(GROUND[kind]))
	mi.set_instance_shader_parameter("seed", randf() * 50.0)
	mi.scale = Vector3(radius, 1.0, radius)
	return mi


## A round effect (ORB kind) that faces the camera; not yet in the scene.
static func orb(kind: String, c: Color, radius: float) -> MeshInstance3D:
	if not _meshes.has("orb"):
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		q.custom_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3, 3, 3))   # it turns in the shader
		_meshes["orb"] = q
	var mi := _node(_meshes["orb"], "orb", c)
	mi.set_instance_shader_parameter("kind", float(ORB[kind]))
	mi.set_instance_shader_parameter("seed", randf() * 50.0)
	mi.scale = Vector3.ONE * radius
	return mi


## A column of smoke 12 m high round its origin (Sitan's blink); not yet in the scene.
static func column(c: Color) -> MeshInstance3D:
	if not _meshes.has("column"):
		var cm := CylinderMesh.new()
		cm.top_radius = 1.6
		cm.bottom_radius = 2.2
		cm.height = 12.0
		cm.radial_segments = 24
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		_meshes["column"] = cm
	var mi := _node(_meshes["column"], "column", c)
	mi.set_instance_shader_parameter("seed", randf() * 50.0)
	return mi


## A pit into the underworld, drawn on a flat disc of `radius` (its depth is in the shader); t 0..1 opens it.
static func pit(c: Color, radius: float) -> MeshInstance3D:
	if not _meshes.has("pit"):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		_meshes["pit"] = pm
	var mi := _node(_meshes["pit"], "pit", c)
	mi.scale = Vector3(radius, 1.0, radius)
	return mi


## Polylines as crossed ribbons `w` wide (thinning along the way), UV.x metres along and UV.y across.
static func ribbons(lines: Array, w: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	for pts in lines:
		var n: int = pts.size()
		if n < 2:
			continue
		# One frame for the whole line: neighboring pieces share their joint's edge, so no seam shows there.
		var d: Vector3 = (pts[n - 1] - pts[0]).normalized()
		var side := d.cross(Vector3.UP)
		if side.length() < 0.1:
			side = d.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(d).normalized()
		var along := 0.0
		for i in n - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var span := a.distance_to(b)
			for v: Vector3 in [side, up]:
				_quad(verts, uvs, a, b, v * w * 0.5 * _width(i, n), v * w * 0.5 * _width(i + 1, n), along, along + span)
			along += span
	return _ribbon_mesh(verts, uvs)


## How wide point `i` of `n` is (1 = full): narrow where the line starts, thinning to a tip.
static func _width(i: int, n: int) -> float:
	return 0.5 if i == 0 else 1.0 - 0.75 * float(i) / float(n - 1)


static func _quad(verts: PackedVector3Array, uvs: PackedVector2Array, a: Vector3, b: Vector3, va: Vector3, vb: Vector3, ua: float, ub: float) -> void:
	for k in [[a - va, ua, 0.0], [a + va, ua, 1.0], [b + vb, ub, 1.0], [a - va, ua, 0.0], [b + vb, ub, 1.0], [b - vb, ub, 0.0]]:
		verts.append(k[0])
		uvs.append(Vector2(k[1], k[2]))


static func _ribbon_mesh(verts: PackedVector3Array, uvs: PackedVector2Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## Lightning along these polylines (scene coordinates: keep the node at the origin); not yet in the scene.
static func bolt(lines: Array, c: Color, w: float) -> MeshInstance3D:
	return _node(ribbons(lines, w), "bolt", c)


## A tracer ribbon `w` wide and `length` long on Z, fading out toward +Z (a round looks down -Z); not yet in
## the scene. Each size's mesh is built once.
static func tracer(c: Color, w: float, length: float) -> MeshInstance3D:
	var key := "tracer_%.3f_%.3f" % [w, length]
	if not _meshes.has(key):
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var tail := Vector3(0, 0, length * 0.5)
		for v: Vector3 in [Vector3(w * 0.5, 0, 0), Vector3(0, w * 0.5, 0)]:
			_quad(verts, uvs, tail, -tail, v, v, 0.0, 1.0)
		_meshes[key] = _ribbon_mesh(verts, uvs)
	var mi := _node(_meshes[key], "bolt", c)
	mi.set_instance_shader_parameter("kind", 1.0)
	return mi


## A burst of `n` little cubes (one draw); not yet in the scene.
static func bits(c: Color, n: int) -> MultiMeshInstance3D:
	var key := "%d_%d" % [n, randi() % BIT_SETS]
	if not _bits.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = BoxMesh.new()   # 1 m, scaled by each instance
		mm.instance_count = n
		for i in n:
			var dir := Vector3(randf_range(-1, 1), randf_range(0.3, 1.4), randf_range(-1, 1)).normalized() * randf_range(0.6, 1.6)
			var size := randf_range(0.06, 0.14)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
			mm.set_instance_custom_data(i, Color(dir.x / size, dir.y / size, dir.z / size))   # in the cube's own units
		_bits[key] = mm
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _bits[key]
	mi.material_override = material("bits")
	mi.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))   # they fly out in the shader
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter("tint", c)
	mi.set_instance_shader_parameter("t", 0.0)
	return mi


## One of each shader, for ShaderWarmup.
static func sample(name: String) -> GeometryInstance3D:
	match name:
		"ground":
			return ground("shock", Color.WHITE, 1.0)
		"orb":
			return orb("magic", Color.WHITE, 1.0)
		"bolt":
			return tracer(Color.WHITE, 0.2, 1.0)
		"column":
			return column(Color.WHITE)
		"bits":
			return bits(Color.WHITE, 8)
		"pit":
			return pit(Color.WHITE, 1.0)
	return null
