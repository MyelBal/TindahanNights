class_name KeepsakeShelf
extends Node
## Hangs the save's keepsakes (s.story_keepsakes) from the top of the main serving window, on short strings:
## the wall above it is out of sight of a player standing at the window, the opening is what they look at all
## day. They hang to either side of the middle so a customer's face stays clear. Rebuilt when the keepsakes or the window's place change (a new
## store tier moves it). Cheap: one mesh per keepsake, checked twice a second.

const SLOTS := ["lantern", "radio", "slipper", "caps"]
const SLOT_X := [-1.0, -0.62, 0.62, 1.0]
const HANG := 0.36              # from the top of the opening to a keepsake's middle
const INSIDE := 0.18            # the tindera stands on the -Z side of the window wall
const SIZE := 0.75              # an arm's length from the eyes: full size they crowd the view
const CHECK_EVERY := 0.5

var world: Node3D
var _node: Node3D
var _sig := ""
var _wait := 0.0
var _t := 0.0
var _cord_mat := StandardMaterial3D.new()


func _ready() -> void:
	_cord_mat.albedo_color = Color("3a2a20")


func _process(delta: float) -> void:
	_t += delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var store = world.get("_store") if is_instance_valid(world) else null
	if store == null or not is_instance_valid(store):
		return
	var win: Array = (store.get("_win_open") as Dictionary).get(0, [])
	var held := NeighbourRules.keepsakes(get_node("/root/GameState").s)
	if (world.get("_args") as Dictionary).has("keepsakes"):   # test flag: --keepsakes shows all four
		held = SLOTS.duplicate()
	var sig := "%s|%s" % [str(held), str(win)]
	if sig == _sig:
		return
	_sig = sig
	if is_instance_valid(_node):
		_node.queue_free()
	_node = null
	if win.is_empty() or held.is_empty():
		return
	_node = Node3D.new()
	_node.name = "Keepsakes"
	store.add_child(_node)
	for i in SLOTS.size():
		if not held.has(SLOTS[i]):
			continue
		var m := KeepsakeModels.build(SLOTS[i])
		if m == null:
			continue
		m.position = Vector3(float(win[0]) + float(SLOT_X[i]), float(win[4]) - HANG, float(win[1]) - INSIDE)
		m.rotation.y = PI   # fronts (+Z in the model) to the tindera
		m.scale = Vector3.ONE * SIZE
		var cord := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.012, 0.34, 0.012)
		cord.mesh = cm
		cord.position = Vector3(0, 0.3, 0)
		cord.material_override = _cord_mat
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(cord)
		_node.add_child(m)
