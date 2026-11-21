class_name Player
extends CharacterBody3D
## A player avatar. Node name = peer id. The owning peer moves it; position/aim are synced to the other peer.
## Shots are requested from the host, which spawns bullets and applies damage.

const SPEED := 6.0
const SHOOT_COOLDOWN := 0.15
const GRAVITY := 20.0
const REMOTE_SMOOTH := 18.0  # how fast the partner's avatar catches up to its synced position
const SNAP_DIST := 4.0

## Placeholder looks until real character art: peer 1 (host) and everyone else.
const LOOKS := {
	"host": {"shirt": Color("2f7fb8"), "pants": Color("2d2f3a"), "hair": Color("1d1712"), "long_hair": false},
	"guest": {"shirt": Color("ff7aa8"), "pants": Color("f3e6d8"), "hair": Color("2a1b14"), "long_hair": true},
}
const SKIN := Color("e0ab83")

@export var net_pos := Vector3.ZERO
@export var aim_yaw := 0.0
@export var moving := false

var bot := false  # automated input for tests
var _cooldown := 0.0
var _aim := Vector3(0, 0, 1)
var _model: Node3D
var _t := 0.0


func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	net_pos = position
	collision_layer = 2
	collision_mask = 1 | 4
	_model = _build_model(LOOKS["host"] if name.to_int() == 1 else LOOKS["guest"])
	add_child(_model)
	var tag := Label3D.new()
	tag.text = "You" if is_multiplayer_authority() else "Partner"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	tag.outline_size = 10
	tag.pixel_size = 0.01
	tag.position = Vector3(0, 2.4, 0)
	tag.modulate = Color("fff4d6")
	add_child(tag)


func _physics_process(delta: float) -> void:
	_t += delta
	if is_multiplayer_authority():
		_local_control(delta)
		net_pos = global_position
	elif global_position.distance_to(net_pos) > SNAP_DIST:
		global_position = net_pos
		reset_physics_interpolation()
	else:
		global_position = global_position.lerp(net_pos, 1.0 - exp(-REMOTE_SMOOTH * delta))
	_model.rotation.y = lerp_angle(_model.rotation.y, aim_yaw, clampf(delta * 18.0, 0, 1))
	_model.position.y = absf(sin(_t * 12.0)) * 0.12 if moving else lerpf(_model.position.y, 0.0, delta * 10.0)


func _local_control(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if bot:
		input = Vector2(cos(_t * 0.8), sin(_t * 0.8)) * 0.7
	var v := PlayerMotion.compute_velocity(input, SPEED)
	velocity.x = v.x
	velocity.z = v.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()
	moving = input.length() > 0.1
	_update_aim()
	aim_yaw = atan2(_aim.x, _aim.z)
	_cooldown -= delta
	var wants_shoot := Input.is_action_pressed("shoot") or bot
	if wants_shoot and _cooldown <= 0.0:
		_cooldown = SHOOT_COOLDOWN
		var origin := global_position + Vector3(0, 1.0, 0) + _aim * 0.7
		var world := get_tree().current_scene
		world.request_shoot.rpc_id(1, origin, _aim)


func _update_aim() -> void:
	if bot:
		var dummy := get_tree().current_scene.get_node_or_null("Dummy") as Node3D
		if dummy:
			_aim = PlayerMotion.aim_direction(global_position, dummy.global_position, _aim)
		return
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.3:
		_aim = Vector3(stick.x, 0, stick.y).normalized()
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var mp := get_viewport().get_mouse_position()
	var hit = Plane(Vector3.UP, 1.0).intersects_ray(cam.project_ray_origin(mp), cam.project_ray_normal(mp))
	if hit != null:
		_aim = PlayerMotion.aim_direction(global_position, hit, _aim)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


## Blocky character facing +Z. Placeholder until MagicaVoxel models.
static func _build_model(look: Dictionary) -> Node3D:
	var m := Node3D.new()
	m.name = "Model"
	_box(m, Vector3(0.22, 0.5, 0.25), Vector3(-0.15, 0.25, 0), look.pants)
	_box(m, Vector3(0.22, 0.5, 0.25), Vector3(0.15, 0.25, 0), look.pants)
	_box(m, Vector3(0.6, 0.6, 0.34), Vector3(0, 0.8, 0), look.shirt)
	_box(m, Vector3(0.18, 0.5, 0.2), Vector3(-0.4, 0.82, 0), look.shirt)
	_box(m, Vector3(0.18, 0.5, 0.2), Vector3(0.4, 0.82, 0.12), look.shirt)
	_box(m, Vector3(0.5, 0.46, 0.46), Vector3(0, 1.36, 0), SKIN)
	_box(m, Vector3(0.54, 0.16, 0.5), Vector3(0, 1.62, -0.02), look.hair)
	_box(m, Vector3(0.54, 0.3, 0.12), Vector3(0, 1.46, -0.22), look.hair)
	if look.long_hair:
		_box(m, Vector3(0.5, 0.5, 0.14), Vector3(0, 1.2, -0.26), look.hair)
		_box(m, Vector3(0.22, 0.14, 0.1), Vector3(0.2, 1.68, -0.1), Color("ff3d7f"))
	_box(m, Vector3(0.07, 0.08, 0.02), Vector3(-0.11, 1.38, 0.235), Color("1b1b1b"))
	_box(m, Vector3(0.07, 0.08, 0.02), Vector3(0.11, 1.38, 0.235), Color("1b1b1b"))
	_box(m, Vector3(0.12, 0.14, 0.6), Vector3(0.4, 0.82, 0.42), Color("3b3b44"))
	return m
