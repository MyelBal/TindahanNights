class_name CameraRig
extends Node3D
## Third-person tilt-shift camera the player can orbit (Q/E, middle-drag, LB/RB), tilt (middle-drag)
## and zoom (wheel). Movement uses `yaw` so controls stay camera-relative.
## With no target it slowly orbits the town (menu backdrop).

const FOLLOW_SPEED := 6.0
const PITCH_MIN := 30.0
const PITCH_MAX := 75.0
const DIST_MIN := 12.0
const DIST_MAX := 46.0   # zoom far out to see the whole fight
## Locked on (Ctrl), the camera closes in but never drops below this pitch, and it frames a point this high over
## the player: low and close, the towers stood between the camera and the fight (user: "highten the character
## view so it can see above the towers").
const LOCK_PITCH := 62.0
const LOOK_LIFT := 1.4
const LOCK_ZOOM := 0.7   # share of the chosen distance kept while locked on

var target: Node3D
var camera: Camera3D
var input_enabled := true
## Degrees / meters, smoothed toward the *_goal values.
var yaw := 0.0
var pitch := 56.0
var distance := 23.0
var _yaw_goal := 0.0
var _pitch_goal := 56.0
var _dist_goal := 23.0
var _dragging := false
var _shake := 0.0
## Set by the world while the local player is locked on: zoom in and frame the target.
var focus: Node3D
var _zoom_k := 0.0


func _ready() -> void:
	# Moved every rendered frame, so it must not be physics-interpolated itself.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.fov = 32.0
	camera.near = 0.5
	camera.far = 140.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_amount = 0.14
	camera.attributes = attrs
	add_child(camera)
	camera.make_current()
	_apply()


## Instantly set the view (test flags, cutscenes).
func set_view(new_yaw: float, new_pitch: float, new_distance: float) -> void:
	_yaw_goal = new_yaw
	_pitch_goal = clampf(new_pitch, PITCH_MIN, PITCH_MAX)
	_dist_goal = clampf(new_distance, DIST_MIN, DIST_MAX)
	yaw = _yaw_goal
	pitch = _pitch_goal
	distance = _dist_goal
	_apply()


## Add camera shake (0.1 small bump .. 1.0 huge). Decays quickly.
func shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.2)


## Rotates a screen-space 2D input (x right, y down) into world XZ using the camera yaw.
func to_world(input: Vector2) -> Vector2:
	return input.rotated(-deg_to_rad(yaw))


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not is_instance_valid(target):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed  # hold right (or middle) and drag: rotate and tilt
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist_goal = clampf(_dist_goal - 1.5, DIST_MIN, DIST_MAX)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_goal = clampf(_dist_goal + 1.5, DIST_MIN, DIST_MAX)
	elif event is InputEventMouseMotion and _dragging:
		_yaw_goal -= event.relative.x * 0.3
		_pitch_goal = clampf(_pitch_goal + event.relative.y * 0.2, PITCH_MIN, PITCH_MAX)


func _process(delta: float) -> void:
	if is_instance_valid(target):
		if input_enabled:
			_yaw_goal -= Input.get_axis("cam_left", "cam_right") * 110.0 * delta
		var k := 1.0 - exp(-10.0 * delta)
		yaw = lerpf(yaw, _yaw_goal, k)
		pitch = lerpf(pitch, _pitch_goal, k)
		var aim_on := is_instance_valid(focus)
		_zoom_k = move_toward(_zoom_k, 1.0 if aim_on else 0.0, delta * 3.0)
		distance = lerpf(distance, lerpf(_dist_goal, maxf(DIST_MIN * 0.85, _dist_goal * LOCK_ZOOM), _zoom_k), k)
		var goal := target.get_global_transform_interpolated().origin + Vector3(0, LOOK_LIFT, 0)
		if aim_on:
			goal = goal.lerp(focus.global_position, 0.18 * _zoom_k)
		global_position = global_position.lerp(goal, 1.0 - exp(-FOLLOW_SPEED * delta))
	else:
		yaw += delta * 3.0
		_yaw_goal = yaw
		global_position = global_position.lerp(Vector3(0, 0, -2), clampf(delta, 0, 1))
	_apply()


## The pitch the camera shows: the chosen one, raised toward LOCK_PITCH as the lock-on zoom (`zoom_k` 0..1)
## comes in.
static func view_pitch(chosen: float, zoom_k: float) -> float:
	return lerpf(chosen, maxf(chosen, LOCK_PITCH), clampf(zoom_k, 0.0, 1.0))


func _apply() -> void:
	rotation_degrees.y = yaw
	var shown := view_pitch(pitch, _zoom_k)
	var p := deg_to_rad(shown)
	camera.rotation_degrees = Vector3(-shown, 0, 0)
	camera.position = Vector3(0, sin(p) * distance, cos(p) * distance)
	var s := distance / 23.0
	var attrs := camera.attributes as CameraAttributesPractical
	if attrs:  # null when DOF is off (--no-dof)
		attrs.dof_blur_near_distance = distance - 7.0 * s
		attrs.dof_blur_near_transition = 5.0 * s
		attrs.dof_blur_far_distance = distance + 4.0 * s
		attrs.dof_blur_far_transition = 10.0 * s
	if _shake > 0.0:
		var t := Time.get_ticks_msec() * 0.05
		camera.position += Vector3(sin(t * 1.7), sin(t * 2.3), cos(t * 1.3)) * _shake * 0.35
		_shake = maxf(0.0, _shake - get_process_delta_time() * 2.5)
