class_name PetAccModels
extends RefCounted
## The pet accessories' little models, each centered on where it sits (the top of the head; the neck for the
## bandana, the eyes for the sunglasses). PetActor puts one on the pet; the pet panel pictures them (ModelThumb).


static func build(acc: String) -> Node3D:
	var n := Node3D.new()
	match acc:
		"bow":
			_acc_box(n, Vector3(-0.07, 0.03, 0), Vector3(0.1, 0.08, 0.05), Color("ff8fb8"))
			_acc_box(n, Vector3(0.07, 0.03, 0), Vector3(0.1, 0.08, 0.05), Color("ff8fb8"))
			_acc_box(n, Vector3(0, 0.03, 0), Vector3(0.04, 0.05, 0.06), Color("e85d8f"))
		"bandana":
			_acc_box(n, Vector3.ZERO, Vector3(0.34, 0.06, 0.18), Color("d8352f"))
			_acc_box(n, Vector3(0, -0.06, 0.08), Vector3(0.14, 0.08, 0.04), Color("d8352f"))
			_acc_box(n, Vector3(0.05, 0.0, 0.092), Vector3(0.02, 0.02, 0.01), Color("fff4d6"))
		"sunnies":
			_acc_box(n, Vector3(-0.07, 0, 0), Vector3(0.1, 0.06, 0.02), Color("1a1a20"))
			_acc_box(n, Vector3(0.07, 0, 0), Vector3(0.1, 0.06, 0.02), Color("1a1a20"))
			_acc_box(n, Vector3(0, 0.015, 0), Vector3(0.05, 0.015, 0.02), Color("1a1a20"))
			for gx in [-0.095, 0.045]:   # a white glint on each lens (they vanish against Queenie's black fur)
				_acc_box(n, Vector3(gx, 0.014, 0.012), Vector3(0.025, 0.018, 0.005), Color("f4f8ff"))
		"party_hat":
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.08
			cm.height = 0.2
			cone.mesh = cm
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("4f7fd0")
			cone.material_override = mat
			cone.position = Vector3(0, 0.1, 0)
			n.add_child(cone)
			_acc_box(n, Vector3(0, 0.215, 0), Vector3(0.04, 0.04, 0.04), Color("ffd166"))
		"crown":
			_acc_box(n, Vector3(0, 0.02, 0), Vector3(0.18, 0.04, 0.12), Color("f2c94c"))
			for px in [-0.07, 0.0, 0.07]:
				_acc_box(n, Vector3(px, 0.065, 0), Vector3(0.03, 0.05, 0.03), Color("f2c94c"))
			_acc_box(n, Vector3(0, 0.03, 0.062), Vector3(0.03, 0.03, 0.01), Color("e8433d"))
	return n


static func _acc_box(parent: Node3D, pos: Vector3, size: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
