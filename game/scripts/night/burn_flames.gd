class_name BurnFlames
extends RefCounted
## Little flames licking up a burning creature's body: the night's creatures (Zombie) and the armory's
## stand-ins (DemoCreature) wear the same ones.

const COUNT := 5
static var _mesh: BoxMesh   # one mesh and material for every flame in the game


static func build(parent: Node3D) -> Array[MeshInstance3D]:
	if _mesh == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("ff9a3c")
		mat.emission_enabled = true
		mat.emission = Color("ff6a1a")
		mat.emission_energy_multiplier = 3.0
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(0.16, 0.26, 0.16)
		_mesh.material = mat
	var out: Array[MeshInstance3D] = []
	for i in COUNT:
		var f := MeshInstance3D.new()
		f.mesh = _mesh
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(f)
		out.append(f)
	return out


## Each flame rises and shrinks, then starts again low, circling the body (`sc` = the body's scale).
static func pose(flames: Array[MeshInstance3D], t: float, sc: float, on: bool) -> void:
	for i in flames.size():
		var f := flames[i]
		f.visible = on
		if not on:
			continue
		var ph := fmod(t * 2.4 + i * 0.37, 1.0)
		var a := i * TAU / flames.size() + t * 1.3
		f.position = Vector3(cos(a) * 0.28 * sc, (0.5 + ph * 1.0) * sc, sin(a) * 0.28 * sc)
		f.scale = Vector3.ONE * sc * (1.0 - ph * 0.8) * (0.8 + 0.4 * sin(t * 17.0 + i))
