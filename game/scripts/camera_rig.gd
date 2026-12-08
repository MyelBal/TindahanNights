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
const LOOK_LIFT := 1.4   # the camera frames a point this high over the player
const FOV := 32.0
const PUNCH_SECONDS := 0.15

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
var _punch := 0.0   # degrees the fov is pulled in
var _punch_rate := 0.0
## The "Screen shake" setting (Game sets it).
static var shake_on := true


func _ready() -> void:
	# Moved every rendered frame, so it must not be physics-interpolated itself.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.name = "RigCam"   # (VIEW log lines name the camera)
	camera.fov = FOV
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
	if not shake_on:
		return
	_shake = clampf(_shake + amount, 0.0, 1.2)


## A quick zoom pulled in by `deg` and eased back: the answer to a kill of yours.
func punch(deg: float) -> void:
	if deg > _punch:
		_punch = deg
		_punch_rate = deg / PUNCH_SECONDS


## Rotates a screen-space 2D input (x right, y down) into world XZ using the camera yaw.
func to_world(input: Vector2) -> Vector2:
	return input.rotated(-deg_to_rad(yaw))


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not is_instance_valid(target):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = event.pressed  # hold the middle button and drag: rotate and tilt (the right one locks on)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist_goal = clampf(_dist_goal - 1.5, DIST_MIN, DIST_MAX)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist_goal = clampf(_dist_goal + 1.5, DIST_MIN, DIST_MAX)
	elif event is InputEventMouseMotion and _dragging:
		orbit(event.relative)


## Turn and tilt the view by a drag of `rel` pixels (the middle mouse button; a finger on a phone).
func orbit(rel: Vector2) -> void:
	if not input_enabled:
		return
	_yaw_goal -= rel.x * 0.3
	_pitch_goal = clampf(_pitch_goal + rel.y * 0.2, PITCH_MIN, PITCH_MAX)


## Zoom by `factor` (a pinch: above 1 the fingers spread, so the view comes closer).
func zoom(factor: float) -> void:
	if not input_enabled or factor <= 0.0:
		return
	_dist_goal = clampf(_dist_goal / factor, DIST_MIN, DIST_MAX)


func _process(delta: float) -> void:
	_punch = move_toward(_punch, 0.0, _punch_rate * delta)
	if is_instance_valid(target):
		if input_enabled:
			_yaw_goal -= Input.get_axis("cam_left", "cam_right") * 110.0 * delta
		var k := 1.0 - exp(-10.0 * delta)
		yaw = lerpf(yaw, _yaw_goal, k)
		pitch = lerpf(pitch, _pitch_goal, k)
		distance = lerpf(distance, _dist_goal, k)
		var goal := target.get_global_transform_interpolated().origin + Vector3(0, LOOK_LIFT, 0)
		global_position = global_position.lerp(goal, 1.0 - exp(-FOLLOW_SPEED * delta))
	else:
		yaw += delta * 3.0
		_yaw_goal = yaw
		global_position = global_position.lerp(Vector3(0, 0, -2), clampf(delta, 0, 1))
	_apply()


func _apply() -> void:
	rotation_degrees.y = yaw
	var p := deg_to_rad(pitch)
	camera.rotation_degrees = Vector3(-pitch, 0, 0)
	camera.fov = FOV - _punch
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
