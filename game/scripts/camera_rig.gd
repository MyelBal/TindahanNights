class_name CameraRig
extends Node3D
## Tilt-shift follow camera. With no target it slowly orbits the town (menu backdrop).

const PITCH_DEG := -52.0
var DISTANCE := 23.0
const FOLLOW_SPEED := 6.0

var target: Node3D
var camera: Camera3D
var _orbit := 0.0


func _ready() -> void:
	# Moved every rendered frame, so it must not be physics-interpolated itself.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.fov = 32.0
	camera.near = 1.0
	camera.far = 120.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = DISTANCE - 7.0
	attrs.dof_blur_near_transition = 5.0
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = DISTANCE + 4.0
	attrs.dof_blur_far_transition = 10.0
	attrs.dof_blur_amount = 0.14
	camera.attributes = attrs
	camera.rotation_degrees = Vector3(PITCH_DEG, 0, 0)
	var p := deg_to_rad(-PITCH_DEG)
	camera.position = Vector3(0, sin(p) * DISTANCE, cos(p) * DISTANCE)
	add_child(camera)
	camera.make_current()


func _process(delta: float) -> void:
	if is_instance_valid(target):
		rotation.y = lerp_angle(rotation.y, 0.0, clampf(delta * 2.0, 0, 1))
		var goal := target.get_global_transform_interpolated().origin
		global_position = global_position.lerp(goal, 1.0 - exp(-FOLLOW_SPEED * delta))
	else:
		_orbit += delta * 0.05
		rotation.y = _orbit
		global_position = global_position.lerp(Vector3(0, 0, -2), clampf(delta, 0, 1))
