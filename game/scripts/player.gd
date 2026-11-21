class_name Player
extends CharacterBody3D
## A player avatar. Node name = peer id. The owning peer moves it; position/aim are synced to the other peer.
## Shots are requested from the host, which spawns bullets and applies damage.

const SPEED := 6.0
const SHOOT_COOLDOWN := 0.15
const GRAVITY := 20.0
const REMOTE_SMOOTH := 18.0  # how fast the partner's avatar catches up to its synced position
const SNAP_DIST := 4.0
const MODEL_SCALE := 1.25

@export var net_pos := Vector3.ZERO
@export var aim_yaw := 0.0
@export var moving := false
## "him" or "her". Set by the owning peer from its menu choice; synced so both see the same look.
@export var look_id := "":
	set(v):
		if v == look_id:
			return
		look_id = v
		if is_inside_tree():
			_rebuild_model.call_deferred()

var bot := false  # automated input for tests
var _cooldown := 0.0
var _aim := Vector3(0, 0, 1)
var _model: Node3D
var _t := 0.0
var _phase := 0.0
var _walk := 0.0  # 0 idle .. 1 full walk, eased
var _recoil := 0.0


func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	net_pos = position
	collision_layer = 2
	collision_mask = 1 | 4
	if is_multiplayer_authority():
		look_id = get_tree().root.get_node("Game").my_look
	if _model == null:
		_rebuild_model()
	var tag := Label3D.new()
	tag.text = "You" if is_multiplayer_authority() else "Partner"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 40
	tag.outline_size = 10
	tag.pixel_size = 0.01
	tag.position = Vector3(0, 2.75, 0)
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
	_animate(delta)


func _local_control(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if bot:
		input = Vector2(cos(_t * 0.8), sin(_t * 0.8)) * 0.7
	else:
		input = _rig().to_world(input)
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


func _rig() -> CameraRig:
	return get_tree().current_scene.rig()


## Called on every peer when a bullet from this player appears.
func recoil() -> void:
	_recoil = 1.0


func _rebuild_model() -> void:
	if _model:
		_model.queue_free()
	_model = CharacterBuilder.build(look_id if look_id != "" else "him")
	_model.scale = Vector3.ONE * MODEL_SCALE
	add_child(_model)
	_model.rotation.y = aim_yaw


## Procedural animation: walk cycle, idle breathing, aiming arm with recoil.
func _animate(delta: float) -> void:
	if _model == null or not is_instance_valid(_model):
		return
	_walk = move_toward(_walk, 1.0 if moving else 0.0, delta * 6.0)
	_phase += delta * 11.0 * _walk
	_recoil = move_toward(_recoil, 0.0, delta * 9.0)
	var s := sin(_phase)
	_model.rotation.y = lerp_angle(_model.rotation.y, aim_yaw, 1.0 - exp(-20.0 * delta))
	_model.position.y = absf(s) * 0.06 * _walk
	var torso := _model.get_node("Torso") as Node3D
	torso.rotation.x = 0.1 * _walk - 0.06 * _recoil
	torso.rotation.z = s * 0.04 * _walk
	torso.scale.y = 1.0 + sin(_t * 2.2) * 0.015 * (1.0 - _walk)
	(_model.get_node("LegL") as Node3D).rotation.x = s * 0.65 * _walk
	(_model.get_node("LegR") as Node3D).rotation.x = -s * 0.65 * _walk
	var arm_l := torso.get_node("ArmL") as Node3D
	arm_l.rotation.x = -s * 0.55 * _walk + sin(_t * 2.2) * 0.04
	arm_l.rotation.z = -0.08
	var arm_r := torso.get_node("ArmR") as Node3D
	arm_r.rotation.x = -PI * 0.5 - 0.35 * _recoil
	arm_r.position.z = -0.06 * _recoil
	var head := torso.get_node("Head") as Node3D
	head.rotation.z = -s * 0.05 * _walk
	head.rotation.x = -0.05 * _walk


func _update_aim() -> void:
	if bot:
		var dummy := get_tree().current_scene.get_node_or_null("Dummy") as Node3D
		if dummy:
			_aim = PlayerMotion.aim_direction(global_position, dummy.global_position, _aim)
		return
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick.length() > 0.3:
		var w := _rig().to_world(stick)
		_aim = Vector3(w.x, 0, w.y).normalized()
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
