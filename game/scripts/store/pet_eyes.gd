class_name PetEyes
## Eyelids for the voxel pets: a thin fur-colored plate over an eye, with a dark lash line along its
## bottom, hidden until the pet blinks or sleeps.


## A lid on `parent` (the head mesh node, in model voxel coordinates): `front` is the center of the
## eye's front face, `size` its width, height and thickness, all in voxels of `vs` meters.
static func lid(parent: Node3D, front: Vector3, size: Vector3, vs: float, fur: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Lid"
	root.position = (front + Vector3(0, 0, size.z * 0.5)) * vs
	root.visible = false
	parent.add_child(root)
	var plate := _box(Vector3(size.x, size.y, size.z) * vs, fur.lightened(0.04))
	root.add_child(plate)
	var lash := _box(Vector3(size.x + 0.3, maxf(0.45, size.y * 0.2), size.z + 0.15) * vs, Color("1c1411"))
	lash.position = Vector3(0, -size.y * 0.32 * vs, 0.06 * vs)
	root.add_child(lash)
	return root


static func _box(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = 0.9
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
