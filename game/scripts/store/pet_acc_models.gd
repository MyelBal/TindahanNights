class_name PetAccModels
extends RefCounted
## The pet accessories' little models, each centered on where it sits (the top of the head; the neck for the
## bandana, the eyes for the sunglasses). PetActor puts one on the pet; the pet panel pictures them (ModelThumb).


const VOXEL := 0.0625   # PetActor.V
## Where each accessory sits on Muning and Sisiw, in their body's voxels as PetActor._build lays them out (a
## voxel spans [i, i+1]): on top of the head between the ears, centred on the eyes just in front of the face,
## at the neck or chin; `eyes_w` widens the sunglasses to the eyes' spacing. (They were measured
## from the mesh bounds, ears included, so the glasses sat over the forehead and the bandana on the crown:
## #33 I QA with --pet-gallery.) The shih tzus' spots are their own (ACC_SPOTS_SHIHTZU).
const ACC_SPOTS := {
	# The cat's big head overhangs its body: the bandana is tied under the chin, where it shows from the front.
	"cat": {"top": Vector3(0, 11.0, 5.5), "eyes": Vector3(0, 7.0, 9.15), "neck": Vector3(0, 3.5, 7.2), "eyes_w": 1.75},
	"chick": {"top": Vector3(-0.5, 7.55, 0.4), "eyes": Vector3(-0.5, 6.5, 3.2), "neck": Vector3(-0.5, 4.2, 1.2), "eyes_w": 0.9},
}
## The shih tzus (ShihTzuModel, metres in body space): above the fluff (0.71 sank into it), just in front of
## the eye voxels (z 0.44-0.5), round the neck.
const ACC_SPOTS_SHIHTZU := {"top": Vector3(0, 0.79, 0.18), "eyes": Vector3(0, 0.555, 0.53), "neck": Vector3(0, 0.36, 0.34), "eyes_w": 1.0}


## Accessories worn on top of the head, where Queenchie's heart headband sits.
const TOP_ACCS := ["bow", "party_hat", "crown"]


## Queenchie's heart headband shows when it is on and nothing else is worn on top of her head: a bow, hat or
## crown cut through the heart (#33 I QA). Only her model has the heart; the others always build as they are.
static func headband_shown(kind: String, headband_on: bool, acc: String) -> bool:
	return kind != "queenchie" or (headband_on and acc not in TOP_ACCS)


## Body-space spot (metres) and sunglasses width for `acc` on pet `kind`.
static func spot(kind: String, acc: String) -> Dictionary:
	var key := "neck" if acc == "bandana" else ("eyes" if acc == "sunnies" else "top")
	if kind in ["dog", "queenchie"]:
		return {"at": ACC_SPOTS_SHIHTZU[key], "eyes_w": 1.0}
	var s: Dictionary = ACC_SPOTS.get(kind, ACC_SPOTS.chick)
	return {"at": (s[key] as Vector3) * VOXEL, "eyes_w": float(s.eyes_w) if acc == "sunnies" else 1.0}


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
