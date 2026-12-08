class_name PlushToy
extends Node3D
## One plush friend: its model, feet on y = 0, facing +Z. The model is one mesh (PlushModels), so a toy is one draw call.

const SILHOUETTE_COLOR := Color("1a1020")

static var _dark: StandardMaterial3D
static var _gold: StandardMaterial3D
static var _glint: QuadMesh

var id := ""
var golden := false
var _body: Node3D
var _height := 0.3
var _tween: Tween
var _rest_y := NAN


## A toy `height` metres tall; `silhouette` draws it all dark (a friend not found yet), `shiny` gold with a slow sparkle.
static func make(friend: String, height := 0.3, silhouette := false, shiny := false) -> PlushToy:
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
	if shiny and not silhouette:
		t.golden = true
		mi.material_overlay = _gold_material()
		body.add_child(_sparkle())
	return t


## Put `cam` where a toy `height` m tall (standing on y = 0 of its own space, turning on the spot) fits whole in a view
## `aspect` wide per tall, with `margin` to spare. `min_radius` keeps a stand or a floor disc inside the picture too.
## `dir` is the way the camera looks from, towards the toy's middle.
static func frame(cam: Camera3D, friend: String, height: float, aspect := 1.0, margin := 1.14, dir := Vector3(0, 0.2, 1), min_radius := 0.0) -> void:
	var box := PlushModels.bounds(friend)
	var half_h := box.size.y * 0.5 * height
	var reach := maxf(min_radius, Vector2(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))).length() * height)
	var v := deg_to_rad(cam.fov * 0.5)
	var h := atan(tan(v) * clampf(aspect, 0.25, 1.0))   # an unlaid-out view (0 wide) must not divide by zero; the narrower side of the view decides
	var dist := maxf(half_h / tan(v), reach / tan(h)) * margin + reach   # the toy's near side is closer than its middle
	var mid := Vector3(0, half_h, 0)
	var eye := mid + dir.normalized() * dist
	cam.transform = Transform3D(Basis.looking_at(mid - eye, Vector3.UP), eye)


static func _dark_material() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dark.albedo_color = SILHOUETTE_COLOR
	return _dark


## A see-through warm gold over the toy's own colours.
static func _gold_material() -> StandardMaterial3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		_gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_gold.albedo_color = Color(0.85, 0.52, 0.0, 0.36)   # deeper than gold: pale friends washed out to white
		_gold.roughness = 0.6
	return _gold


## Turn a figure built of meshes (the walking Flan) gold, or back. A see-through part (its drawn face) stays as it is:
## the gold would show the whole patch it is drawn on.
static func gild(root: Node3D, on: bool) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.get_active_material(0) as BaseMaterial3D
		if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			mi.material_overlay = _gold_material() if on else null


## Six slow glints around a 1 m toy (it scales with the body). CPU particles: cheap on the phone.
static func _sparkle() -> CPUParticles3D:
	if _glint == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.albedo_color = Color("fff0a8")
		_glint = QuadMesh.new()
		_glint.size = Vector2(0.07, 0.07)
		_glint.material = m
	var p := CPUParticles3D.new()
	p.name = "Sparkle"
	p.mesh = _glint
	p.amount = 6
	p.lifetime = 1.8
	p.preprocess = 1.8
	p.local_coords = true
	p.position.y = 0.55
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 0.6
	p.gravity = Vector3(0, 0.08, 0)
	p.angle_min = 45.0
	p.angle_max = 45.0   # squares on their corner read as glints
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.0))
	swell.add_point(Vector2(0.5, 1.0))
	swell.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = swell
	return p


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
