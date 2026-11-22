class_name MemoryStage
extends Node3D
## The sets and puppets for memory chapter 1, far outside the town: a Philippine classroom and the
## meetup plaza with a bike. Every peer builds it and poses it from GameState.s.memory each frame.

const ROOM := Vector3(300, 0, 0)
const PLAZA := Vector3(300, 0, 40)
const HER_DESK := Vector3(303.1, 0, 0.0)
const HIM_DESK := Vector3(301.0, 0, 2.6)
const V := 0.25

var cam: Camera3D
var her: Node3D
var him: Node3D
var _pen: Node3D
var _bike: Node3D
var _hearts: Array[Label3D] = []
var _t := 0.0
var _cam_goal := Transform3D()


func _ready() -> void:
	name = "MemoryStage"
	visible = false
	# Posed every rendered frame (not in physics), so no physics interpolation here.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_classroom()
	_build_plaza()
	her = _puppet("her")
	him = _puppet("him")
	_pen = Node3D.new()
	var pm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 0.02, 0.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("2a5bd5")
	bm.material = mat
	pm.mesh = bm
	_pen.add_child(pm)
	(her.get_node("Torso/ArmR") as Node3D).add_child(_pen)
	_pen.position = Vector3(0, -0.5, 0.05)
	_bike = _bike_model()
	add_child(_bike)
	for i in 8:
		var h := Label3D.new()
		h.text = "♥"
		h.font_size = 64
		h.modulate = Color("ff7aa8")
		h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		h.visible = false
		add_child(h)
		_hearts.append(h)
	cam = Camera3D.new()
	cam.fov = 45.0
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 9.0
	attrs.dof_blur_far_transition = 8.0
	attrs.dof_blur_amount = 0.08
	cam.attributes = attrs
	add_child(cam)


func activate(on: bool) -> void:
	visible = on
	if on:
		cam.make_current()


# ------------------------------------------------------------------ posing (every frame, every peer)

func pose(m: Dictionary, delta: float) -> void:
	_t += delta
	var step: String = m.get("step", "title")
	var classroom := step in ["title", "classroom", "pen", "gaze", "approach", "talk"]
	her.rotation.y = PI * 0.5 if classroom else 0.0
	_bike.visible = not classroom
	_pen.visible = classroom
	# Pen spins faster as she lands more beats.
	_pen.rotation.y += delta * (6.0 + float(m.get("pen", 0)) * 4.0)
	_walk(her, 0.0)
	_walk(him, 0.0)
	for h in _hearts:
		h.visible = false
	match step:
		"title":
			her.position = HER_DESK
			him.position = HIM_DESK
			_shot(ROOM + Vector3(-3.5, 2.6, 4.5), ROOM + Vector3(1.5, 1.0, -0.5))
		"classroom", "pen":
			her.position = HER_DESK
			him.position = HIM_DESK
			var t := float(m.get("t", 0.0))
			_shot(HER_DESK + Vector3(1.0 + sin(t * 0.2) * 0.15, 1.65, 2.1), HER_DESK + Vector3(0.1, 1.2, 0))
		"gaze":
			her.position = HER_DESK
			him.position = HIM_DESK
			him.rotation.y = atan2(HER_DESK.x - HIM_DESK.x, HER_DESK.z - HIM_DESK.z)
			_shot(HIM_DESK + Vector3(-0.9, 1.9, 1.7), HER_DESK + Vector3(0, 1.2, 0))
			_show_hearts(HIM_DESK + Vector3(0, 2.4, 0), float(m.get("gaze", 0.0)))
		"approach":
			her.position = HER_DESK
			var a := float(m.get("approach", 0.0))
			var goal := HER_DESK + Vector3(-0.9, 0, 0.6)
			him.position = HIM_DESK.lerp(goal, a)
			him.rotation.y = atan2(goal.x - HIM_DESK.x, goal.z - HIM_DESK.z)
			_walk(him, 1.0 if a < 1.0 and a > 0.0 else 0.0)
			_shot(him.position + Vector3(-2.2, 2.2, 2.6), him.position.lerp(HER_DESK, 0.5) + Vector3(0, 1.2, 0))
		"talk":
			her.position = HER_DESK
			her.rotation.y = -PI * 0.75
			him.position = HER_DESK + Vector3(-0.9, 0, 0.6)
			him.rotation.y = atan2(0.9, -0.6)
			_shot(HER_DESK + Vector3(-0.4, 1.55, 2.9), HER_DESK + Vector3(-0.45, 1.2, 0.3))
		"montage":
			var t := float(m.get("t", 0.0))
			her.position = PLAZA + Vector3(2.5, 0, 6)
			him.position = PLAZA + Vector3(3.3, 0, 6.4)
			_shot(PLAZA + Vector3(-6 + t * 0.4, 4.0, 2.0 + t * 0.3), PLAZA + Vector3(2, 1, 8))
		"bike_intro":
			_bike.position = PLAZA
			her.position = PLAZA + Vector3(-0.8, 0, -0.4)
			him.position = PLAZA + Vector3(0.9, 0, -0.2)
			her.rotation.y = 0.4
			him.rotation.y = -0.6
			_shot(PLAZA + Vector3(-2.8, 1.9, -3.2), PLAZA + Vector3(0, 1.0, 0))
		"bike":
			var z := float(m.get("bike", 0.0))
			var wob := float(m.get("wobble", 0.0))
			_bike.position = PLAZA + Vector3(0, 0, z)
			_bike.rotation.z = -wob * 0.45
			her.position = _bike.position + Vector3(0, 0.35, -0.05)
			her.rotation.z = -wob * 0.45
			him.position = _bike.position + Vector3(0.8 if m.get("steady", false) else 1.6, 0, -0.3)
			_walk(him, 1.0)
			_pedal(her, z)
			_shot(_bike.position + Vector3(-3.6, 2.4, -3.0), _bike.position + Vector3(0, 1.0, 1.5))
		"ending", "done":
			var t := float(m.get("t", 0.0))
			_bike.position = PLAZA + Vector3(1.6, 0, 22.5)
			her.position = PLAZA + Vector3(-0.35, 0, 22)
			him.position = PLAZA + Vector3(0.35, 0, 22)
			her.rotation.y = PI * 0.85
			him.rotation.y = -PI * 0.85
			her.rotation.z = 0.0
			_shot(PLAZA + Vector3(0, 1.5 + t * 0.35, 25.5 + t * 0.25), PLAZA + Vector3(0, 1.3, 22))
			_show_hearts(PLAZA + Vector3(0, 2.6, 22), minf(1.0, t / 3.0))
	cam.global_transform = cam.global_transform.interpolate_with(_cam_goal, 1.0 - exp(-3.0 * delta))


func _shot(from: Vector3, at: Vector3) -> void:
	_cam_goal = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)


func _show_hearts(at: Vector3, amount: float) -> void:
	var n := int(round(amount * _hearts.size()))
	for i in n:
		var h := _hearts[i]
		h.visible = true
		var ph := _t * 0.8 + i * 0.7
		h.global_position = at + Vector3(sin(ph * 2.0 + i) * 0.5, fmod(ph, 1.6), cos(ph + i) * 0.3)
		h.modulate.a = 1.0 - fmod(ph, 1.6) / 1.6


func _walk(p: Node3D, amt: float) -> void:
	var s := sin(_t * 9.0) * 0.6 * amt
	(p.get_node("LegL") as Node3D).rotation.x = s
	(p.get_node("LegR") as Node3D).rotation.x = -s
	(p.get_node("Torso/ArmL") as Node3D).rotation.x = -s * 0.8
	(p.get_node("Torso/ArmR") as Node3D).rotation.x = s * 0.8 if p != her or not _pen.visible else -0.9


func _pedal(p: Node3D, z: float) -> void:
	(p.get_node("LegL") as Node3D).rotation.x = -1.2 + sin(z * 3.0) * 0.5
	(p.get_node("LegR") as Node3D).rotation.x = -1.2 - sin(z * 3.0) * 0.5
	(p.get_node("Torso/ArmL") as Node3D).rotation.x = -1.2
	(p.get_node("Torso/ArmR") as Node3D).rotation.x = -1.2


# ------------------------------------------------------------------ building

func _puppet(look: String) -> Node3D:
	var m := CharacterBuilder.build(look)
	m.scale = Vector3.ONE  # younger selves: a bit smaller than in the store
	var gun := m.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	add_child(m)
	return m


func _vox(m: VoxelMesher, origin: Vector3) -> void:
	for mesh in m.build_chunks(V, 64):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = origin
		add_child(mi)


static func _fill(m: VoxelMesher, a: Vector3i, b: Vector3i, c: Color) -> void:
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				m.add(Vector3i(x, y, z), c)


func _build_classroom() -> void:
	var m := VoxelMesher.new()
	var wall := Color("d9e7c8")       # pale green classroom wall
	var trim := Color("b9c9a6")
	# floor (grey-and-cream tiles), walls x -24..19, z -16..15 (voxels), height 13
	for x in range(-24, 20):
		for z in range(-16, 16):
			m.add(Vector3i(x, -1, z), Color("cfc8b8") if posmod(x / 2 + z / 2, 2) == 0 else Color("e6e0d2"))
	for y in range(0, 13):
		var c := trim if y < 4 else wall
		for x in range(-24, 20):
			m.add(Vector3i(x, y, -16), c)
		for z in range(-16, 16):
			m.add(Vector3i(-24, y, z), c)
			# Window wall (+x): openings with jalousie slats
			var opening := y >= 4 and y <= 10 and posmod(z, 8) >= 2 and posmod(z, 8) <= 6
			if not opening:
				m.add(Vector3i(19, y, z), c)
			elif posmod(y, 2) == 0:
				m.add(Vector3i(19, y, z), Color("e9f0f5"))
	# chalkboard on the back wall
	_fill(m, Vector3i(-14, 4, -15), Vector3i(8, 10, -15), Color("2f5d43"))
	_fill(m, Vector3i(-15, 3, -15), Vector3i(9, 3, -14), Color("8a5a3a"))
	# teacher's table
	_fill(m, Vector3i(-6, 0, -11), Vector3i(3, 3, -9), Color("7a5134"))
	# armchairs (seat + writing arm), 3 rows x 5
	for row in 3:
		for col in 5:
			var ox := -18 + col * 7
			var oz := -4 + row * 6
			_fill(m, Vector3i(ox, 1, oz), Vector3i(ox + 2, 1, oz + 2), Color("9a6a43"))
			_fill(m, Vector3i(ox, 2, oz + 2), Vector3i(ox + 2, 4, oz + 2), Color("9a6a43"))
			_fill(m, Vector3i(ox + 2, 2, oz - 1), Vector3i(ox + 3, 2, oz + 1), Color("b07a46"))
			_fill(m, Vector3i(ox, 0, oz), Vector3i(ox, 0, oz), Color("3a3f4b"))
			_fill(m, Vector3i(ox + 2, 0, oz + 2), Vector3i(ox + 2, 0, oz + 2), Color("3a3f4b"))
	# wall fan
	_fill(m, Vector3i(-23, 9, 4), Vector3i(-23, 11, 6), Color("f4f4f4"))
	_vox(m, ROOM)
	for z in [0.5, 2.5, -1.5]:
		var glow := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(0.05, 1.6, 1.2)
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission = Color("eaf6ff")
		mat.emission_energy_multiplier = 2.5
		mat.albedo_color = Color("eaf6ff")
		q.material = mat
		glow.mesh = q
		glow.position = ROOM + Vector3(4.95, 1.9, z)
		add_child(glow)
	var sun := OmniLight3D.new()
	sun.position = ROOM + Vector3(3.5, 2.4, 0.5)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 2.0
	sun.omni_range = 9.0
	sun.shadow_enabled = true
	add_child(sun)
	var board := Label3D.new()
	board.text = "Group Project:\nSong Cover Video"
	board.font_size = 48
	board.modulate = Color("f4f4f4")
	board.position = ROOM + Vector3(-1.5, 1.85, -3.72)
	add_child(board)


func _build_plaza() -> void:
	var m := VoxelMesher.new()
	for x in range(-24, 25):
		for z in range(-12, 110):
			var path := absi(x) <= 4
			m.add(Vector3i(x, -1, z), Color("b9a58a") if path else Color("5b8a3a"))
	for z in range(0, 100, 12):
		for side in [-14, 14]:
			_fill(m, Vector3i(side, 0, z), Vector3i(side, 7, z), Color("7a5134"))
			for x in range(-3, 4):
				for y in range(-2, 3):
					for zz in range(-3, 4):
						if Vector3(x, y, zz).length() < 3.2:
							m.add(Vector3i(side + x, 9 + y, z + zz), Color("4f8c3a") if (x + y + zz) % 3 else Color("3c7a33"))
	_fill(m, Vector3i(-12, 0, 30), Vector3i(-7, 1, 31), Color("9a6a43"))  # bench
	_fill(m, Vector3i(-12, 2, 31), Vector3i(-7, 3, 31), Color("9a6a43"))
	_vox(m, PLAZA)
	var sign := Label3D.new()
	sign.text = "MEETUP SPOT"
	sign.font_size = 56
	sign.modulate = Color("ffd166")
	sign.outline_size = 10
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = PLAZA + Vector3(-2.5, 2.6, 7)
	add_child(sign)


func _bike_model() -> Node3D:
	var root := Node3D.new()
	var m := VoxelMesher.new()
	for wz in [-6, 6]:
		for a in 16:
			var ang := TAU * a / 16.0
			m.add(Vector3i(0, int(round(4 + sin(ang) * 4)), wz + int(round(cos(ang) * 4))), Color("1f1f24"))
	_fill(m, Vector3i(0, 4, -6), Vector3i(0, 4, 6), Color("d8352f"))
	_fill(m, Vector3i(0, 5, -1), Vector3i(0, 8, -1), Color("d8352f"))
	_fill(m, Vector3i(0, 9, -2), Vector3i(0, 9, 0), Color("2b2b30"))      # seat
	_fill(m, Vector3i(0, 5, 5), Vector3i(0, 10, 5), Color("d8352f"))
	_fill(m, Vector3i(-2, 10, 5), Vector3i(2, 10, 5), Color("3a3f4b"))     # handlebar
	for mesh in m.build_chunks(0.0625, 4096):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		root.add_child(mi)
	return root
