class_name CineDeclutter
extends RefCounted
## Keeps a cutscene camera's picture clean: no world labels, nothing against the lens and no scenery between it and
## what it looks at. A thing is hidden by moving it to the render layer the camera does not draw (HpBar3D.LAYER), so
## its `visible` stays the game's own and the gameplay camera is never affected once restored.
## Merged terrain and town chunks are too big to hide this way; the camera's path has to stay clear of those.

const NEAR := 1.5        # metres from the lens
const REACH := 24.0      # nothing farther than this is tested for blocking the view
const BIG := 9.0         # a mesh wider than this is a chunk of the world, not a thing in the way

var _world: Node
var _keep: Node                  # the entrance's own nodes
var _things: Array = []
var _hidden := {}                # node -> the layers it had
var _forced := {}                # hidden by hide_all: the per-frame check leaves these alone
var _cast: Node                  # the creatures
var _cast_hidden := false


func _init(world: Node, keep: Node) -> void:
	_world = world
	_keep = keep
	_cast = world.get_node_or_null("Enemies")
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		_add(n)
	world.get_tree().node_added.connect(_add)


func _add(n: Node) -> void:
	if not n is GeometryInstance3D or not _world.is_ancestor_of(n) or _keep.is_ancestor_of(n) or n.has_meta("cine_keep") 			or n.get_viewport() != _world.get_viewport():   # the HUD's little 3D previews are not in this picture
		return
	if n is Label3D:
		hide(n)
		return
	if _cast_hidden and _cast.is_ancestor_of(n):
		_forced[n] = true
		hide(n)
	var box := (n as GeometryInstance3D).get_aabb()
	if maxf(box.size.x, box.size.z) < BIG and box.size.y < BIG * 2.0:
		_things.append(n)


## `lens` where the camera is, `subject` what it must see.
func update(lens: Vector3, subject: Vector3) -> void:
	var far := REACH * REACH
	var near_end := lens.move_toward(subject, REACH)
	for n in _things:
		if not is_instance_valid(n) or not (n as Node3D).is_inside_tree():
			continue
		var thing := n as GeometryInstance3D
		var blocks := false
		if thing.global_position.distance_squared_to(lens) < far:
			var box := thing.global_transform * thing.get_aabb()
			# flat things (ground decals, rings) never block a view
			blocks = box.size.y > 0.3 and (box.grow(NEAR).has_point(lens) or box.intersects_segment(lens, near_end) != null)
		if blocks:
			hide(thing)
		elif not _forced.has(thing):
			show(thing)


func hide(n: VisualInstance3D) -> void:
	if not _hidden.has(n):
		_hidden[n] = n.layers
		n.layers = HpBar3D.LAYER


func show(n: VisualInstance3D) -> void:
	if _hidden.has(n):
		n.layers = _hidden[n]
		_hidden.erase(n)


## Take every creature out of the picture (a showcase is its boss's double alone), newcomers too, or bring them back.
func hide_cast(on: bool) -> void:
	_cast_hidden = on and _cast != null
	if _cast != null:
		hide_all(_cast, on)


## Hide or give back every mesh under `root`, whatever it blocks.
func hide_all(root: Node, on: bool) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		if on:
			_forced[n] = true
			hide(n)
		else:
			_forced.erase(n)
			show(n)


func restore() -> void:
	if is_instance_valid(_world) and _world.is_inside_tree() and _world.get_tree().node_added.is_connected(_add):
		_world.get_tree().node_added.disconnect(_add)
	for n in _hidden.keys():
		if is_instance_valid(n):
			(n as VisualInstance3D).layers = _hidden[n]
	_hidden.clear()
