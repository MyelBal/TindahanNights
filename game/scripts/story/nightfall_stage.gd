class_name NightfallStage
extends TitleScene
## First nightfall (7 s): the store at night from the title's diorama. Warm on the two on the bench, then the string
## lights die one by one and the red eyes in the trees come nearer, then back on the two of them, looking at each other.
## Cutscene drives it through scene_time; the title's own camera drift is switched off.

const DIM_AT := 2.6          # the lights start to die
const DIM_SPAN := 1.3        # all 26 bulbs
const EYES_COME := 3.0       # metres the eyes move toward the store

var _st := 0.0               # the cutscene's clock
var _eye_home: Array[Vector3] = []


## The shot cameras of the scene's three beats.
func scene_time(t: float, _delta: float) -> void:
	_st = t
	if cam == null:
		return
	var from: Vector3
	var look: Vector3
	if t < 2.6:
		var k := smoothstep(0.0, 2.6, t)
		from = Vector3(3.4, 1.7, 8.0).lerp(Vector3(3.4, 1.7, 8.0) + (Vector3(-0.3, 1.2, 2.2) - Vector3(3.4, 1.7, 8.0)).normalized() * 0.6, k)
		look = Vector3(-0.3, 1.2, 2.2)
	elif t < 3.9:
		# low under the eaves: the string lights die along the row, the sign and the window go dark
		from = Vector3(-0.2, 1.0, 7.0).lerp(Vector3(-0.2, 1.1, 6.4), (t - 2.6) / 1.3)
		look = Vector3(-0.2, 3.0, 2.4)
	elif t < 4.8:
		# past the store's left corner, out at the tree line: the eyes come nearer
		from = Vector3(-5.8, 1.5, 6.0).lerp(Vector3(-5.8, 1.5, 5.4), (t - 3.9) / 0.9)
		look = Vector3(-8.5, 1.9, -9.0)
	else:
		var k3 := smoothstep(4.8, 7.0, t)
		from = Vector3(0.4, 1.4, 6.9).lerp(Vector3(0.3, 1.4, 6.4), k3)   # wide enough for both faces and the title between the bars
		look = Vector3(-0.3, 1.75, 2.2)
	cam.global_transform = Transform3D(Basis.looking_at(look - from, Vector3.UP), from)


## Not the title's drift: scene_time places the camera.
func _place_camera(_t: float) -> void:
	pass


## The title animates the bulbs, the window and the eyes every frame; the scene's changes go on top.
func _animate(delta: float) -> void:
	super(delta)
	if _eye_home.is_empty():
		for e in _eyes:
			_eye_home.append((e.a as Node3D).position)
			_eye_home.append((e.b as Node3D).position)
	for i in _bulbs.size():
		if _st >= DIM_AT + DIM_SPAN * float(i) / float(maxi(1, _bulbs.size() - 1)):
			var mat := _bulbs[i].material_override as StandardMaterial3D
			if mat.emission_energy_multiplier > 0.0:   # once: the title re-lights them every frame
				mat.albedo_color = mat.albedo_color.darkened(0.8)
			mat.emission_energy_multiplier = 0.0
	_window_light.light_energy *= lerpf(1.0, 0.25, smoothstep(DIM_AT, DIM_AT + 1.6, _st))
	var near := smoothstep(DIM_AT, 4.8, _st)
	for i in _eyes.size():
		var e: Dictionary = _eyes[i]
		var a := e.a as Node3D
		var b := e.b as Node3D
		a.visible = _st >= DIM_AT
		b.visible = a.visible
		a.scale = Vector3.ONE * 2.6   # far away and small: bigger than the title's, to read at this distance
		b.scale = a.scale
		e.next = 99.0   # the title's random blinking stays out of the scene
		var toward := (Vector3(0, a.position.y, 2.0) - _eye_home[i * 2]).normalized() * EYES_COME * near
		a.position = _eye_home[i * 2] + toward
		b.position = _eye_home[i * 2 + 1] + toward
	if _st >= 4.8:   # the two of them look at each other
		Cine.head_toward(her, Cine.head_point(him), 0.8)
		Cine.head_toward(him, Cine.head_point(her), 0.8)
