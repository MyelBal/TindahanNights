class_name PlushToy
extends Node3D
## One plush friend: its model, feet on y = 0, facing +Z. The model is one mesh (PlushModels), so a toy is one draw call.

const SILHOUETTE_COLOR := Color("1a1020")

static var _dark: StandardMaterial3D

var id := ""
var _body: Node3D
var _height := 0.3
var _tween: Tween
var _rest_y := NAN


## A toy `height` metres tall; `silhouette` draws it all dark (a friend not found yet).
static func make(friend: String, height := 0.3, silhouette := false) -> PlushToy:
	var t := PlushToy.new()
	t.id = friend
	t._height = height
	t.name = "Plush_" + friend
	var body := Node3D.new()
	body.name = "Body"
	body.scale = Vector3.ONE * height
	t.add_child(body)
	t._body = body
	var mi := MeshInstance3D.new()
	mi.mesh = PlushModels.mesh(friend)
	mi.position = PlushModels.offset(friend)
	if silhouette:
		mi.material_override = _dark_material()
	body.add_child(mi)
	return t


static func _dark_material() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dark.albedo_color = SILHOUETTE_COLOR
	return _dark


## A squish and a wobble: squashed flat in 0.07 s, then it springs back; Flan wobbles longer and further, like custard.
func boop() -> void:
	if _body == null or not is_inside_tree():
		return
	var flan := id == "flan"
	var spring := 1.0 if flan else 0.6
	var tilt := 0.18 * (1.4 if flan else 1.0) * (1.0 if randf() < 0.5 else -1.0)
	_restart()
	_body.rotation.y = 0.0
	_tween.tween_property(_body, "scale", Vector3(1.25, 0.7, 1.25) * _height, 0.07)
	_tween.tween_property(_body, "rotation:z", tilt, 0.07)
	_tween.tween_property(_body, "scale", Vector3.ONE * _height, spring).set_delay(0.07).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_body, "rotation:z", 0.0, spring).set_delay(0.07).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## A happy hop of half its height with a full turn in 0.55 s, then a boop.
func cheer() -> void:
	if _body == null or not is_inside_tree():
		return
	if is_nan(_rest_y):
		_rest_y = position.y   # where it stands, kept while a hop is running so two cheers never climb
	_restart()
	_body.scale = Vector3.ONE * _height
	_body.rotation = Vector3.ZERO
	_tween.tween_property(self, "position:y", _rest_y + _height * 0.5, 0.275).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position:y", _rest_y, 0.275).set_delay(0.275).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_body, "rotation:y", TAU, 0.55)
	_tween.chain().tween_callback(func() -> void:
		position.y = _rest_y
		_rest_y = NAN
		boop())


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
