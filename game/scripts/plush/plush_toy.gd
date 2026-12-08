class_name PlushToy
extends Node3D
## One plush friend: its model, feet on y = 0, facing +Z.

var id := ""


## A toy `height` metres tall; `silhouette` draws it all dark (a friend not found yet).
static func make(friend: String, height := 0.3, _silhouette := false) -> PlushToy:
	var t := PlushToy.new()
	t.id = friend
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = height * 0.5
	sm.height = height
	mi.mesh = sm
	mi.position.y = height * 0.5
	t.add_child(mi)
	return t


## A squish and a wobble.
func boop() -> void:
	pass


## A happy hop with a full turn.
func cheer() -> void:
	pass
