class_name CapsuleScene
extends Node3D
## The memory capsule in 3D, in its own world (CapsuleView renders it through a SubViewport).
##
## 1. The opening (CapsuleRules.OPENING): a rooftop at night under fairy lights, the city glowing far
##    below. She sits on the bench; he walks up, sees something glint under it, kneels and pulls out a
##    ribboned tin, sits beside her with it on his lap, unties the ribbon and lifts the lid. Light pours
##    out with hearts and sparks, and the camera falls into it (the view flashes white-gold).
## 2. The memory wall: a dreamy night where the open tin glows on a floating patch of grass with Queenchie
##    and Queenie beside it. Their photos and videos hang on strings of fairy lights left and right of the
##    letter (CapsuleView draws the letter), and blurred scenes from the chapters drift far behind (depth
##    of field). The camera breathes and leans a little toward the mouse. Cards lift when hovered; the
##    view asks `card_at` what is under the pointer.

signal flash_peak   # the moment the opening hits full white: the view swaps to the wall

const MEM := Vector3(400, 0, 0)   # the memory wall's place, far from the rooftop
const WOOD := Color("8a5a3a")
const TIN := Color("c8455a")
const GOLD := Color("ffd166")
const WARM := Color("ffc36b")
const BULBS := [Color("ffd166"), Color("ff7aa8"), Color("8fd3ff"), Color("b8ff8a"), Color("ffb38a")]

var data: Dictionary = {}
var t := 0.0               # seconds into the opening
var phase := "opening"     # "opening", then "wall"
var cam: Camera3D
var him: Node3D
var her: Node3D
var cards: Array = []      # {node, kind, file, half, base, ph, hover}
var hovered := -1

var _rng := RandomNumberGenerator.new()
var _tin: Node3D
var _lid: Node3D
var _ribbon: Array[Node3D] = []
var _glow: MeshInstance3D
var _shaft: MeshInstance3D
var _tin_light: OmniLight3D
var _sparks: CPUParticles3D
var _glint: MeshInstance3D
var _wall_tin: Node3D
var _wall_sparks: CPUParticles3D
var _bulbs: Array[MeshInstance3D] = []
var _stills: Array = []    # {node, mat, ph}
var _pets: Array = []
var _queue: Array = []     # textures to load, one per frame: [card index, path, is_video]
var _wall_t := 0.0
var _mouse := Vector2.ZERO  # -1..1 across the view, for the camera's lean
var _attrs: CameraAttributesPractical
var _flashed := false
var _heart_tex: ImageTexture


func _ready() -> void:
	_rng.seed = 1209
	_heart_tex = heart_texture()
	_environment()
	cam = Camera3D.new()
	_attrs = CameraAttributesPractical.new()
	_attrs.dof_blur_far_enabled = true
	_attrs.dof_blur_far_distance = 9.0
	_attrs.dof_blur_far_transition = 6.0
	_attrs.dof_blur_amount = 0.09
	cam.attributes = _attrs
	add_child(cam)
	_rooftop()
	_wall()
	_pose(0.0, 0.0)


## Skip the opening: jump to just before the flash.
func skip() -> void:
	if phase == "opening":
		t = maxf(t, CapsuleRules.opening_length() - 0.35)


## Straight to the wall (no opening).
func show_wall() -> void:
	t = CapsuleRules.opening_length()
	_to_wall()


## The pointer, -1..1 across the view (the wall camera leans toward it a little).
func set_mouse(v: Vector2) -> void:
	_mouse = v


## The card under a point of the view (pixels in the SubViewport), or -1.
func card_at(p: Vector2) -> int:
	if phase != "wall":
		return -1
	for i in range(cards.size() - 1, -1, -1):
		var c: Dictionary = cards[i]
		var n: Node3D = c.node
		var h: Vector2 = c.half
		var r := Rect2(cam.unproject_position(n.global_transform * Vector3(-h.x, h.y, 0)), Vector2.ZERO)
		for corner in [Vector3(h.x, h.y, 0), Vector3(-h.x, -h.y, 0), Vector3(h.x, -h.y, 0)]:
			r = r.expand(cam.unproject_position(n.global_transform * corner))
		if r.has_point(p):
			return i
	return -1


func _process(delta: float) -> void:
	if phase == "opening":
		t += delta
		_pose(t, delta)
		if t >= CapsuleRules.opening_length() and not _flashed:
			_flashed = true
			_to_wall()
			flash_peak.emit()
	else:
		_wall_t += delta
		_animate_wall(delta)
	if not _queue.is_empty():
		_load_next()
	for i in (_bulbs.size() if Engine.get_process_frames() % 3 == 0 else 0):   # a slow twinkle: every 3rd frame is plenty
		(_bulbs[i].material_override as StandardMaterial3D).emission_energy_multiplier = 2.6 + sin(Time.get_ticks_msec() * 0.002 + i * 1.7) * 1.1


func _to_wall() -> void:
	phase = "wall"
	_attrs.dof_blur_far_distance = 8.5
	_attrs.dof_blur_far_transition = 5.0
	_attrs.dof_blur_amount = 0.16
	_animate_wall(0.0)


# ------------------------------------------------------------------ the opening

## Everything in the opening at `tt` seconds: him, her, the tin, the light, the camera.
func _pose(tt: float, delta: float) -> void:
	var b := CapsuleRules.beat_at(tt)
	var beat: String = b[0]
	var k: float = b[1]
	var leg_l := him.get_node("LegL") as Node3D
	var leg_r := him.get_node("LegR") as Node3D
	var torso := him.get_node("Torso") as Node3D
	var arm_l := him.get_node("Torso/ArmL") as Node3D
	var arm_r := him.get_node("Torso/ArmR") as Node3D
	var kneel_at := Vector3(-0.9, 0, 0.82)
	var seat := Vector3(-0.78, 0.12, 0.08)   # 1.3 m from her: chibi heads never touch
	var lap := Vector3(-0.78, 0.68, 0.4)
	var under := Vector3(-0.85, 0.0, -0.08)
	var hands := kneel_at + Vector3(0, 0.36, -0.42)
	var tin_at := under
	var lid := 0.0
	var light := 0.0
	var walk := 0.0
	torso.rotation = Vector3.ZERO
	arm_l.rotation = Vector3.ZERO
	arm_r.rotation = Vector3.ZERO
	leg_l.rotation = Vector3.ZERO
	leg_r.rotation = Vector3.ZERO
	match beat:
		"wide":   # he walks up and turns toward the bench; the tin glints underneath
			var e := ease(k, -1.6)
			him.position = Vector3(-2.8, 0, 1.5).lerp(kneel_at, e)
			him.rotation.y = lerp_angle(PI * 0.5, PI, smoothstep(0.55, 1.0, k))
			walk = (1.0 - smoothstep(0.8, 1.0, k))
		"kneel":   # down on one knee, reach under, pull it out
			var d := smoothstep(0.0, 0.35, k)
			him.position = kneel_at + Vector3(0, -0.26 * d, 0)
			him.rotation.y = PI
			leg_l.rotation.x = -1.45 * d
			leg_r.rotation.x = 0.55 * d
			torso.rotation.x = 0.5 * d - 0.25 * smoothstep(0.75, 1.0, k)
			var reach := smoothstep(0.2, 0.5, k)
			arm_r.rotation.x = -1.35 * reach
			arm_l.rotation.x = -1.1 * smoothstep(0.55, 0.8, k)
			tin_at = under.lerp(hands, smoothstep(0.5, 0.85, k))
		"rise":   # up, turn around, sit beside her with it on his lap
			var up := smoothstep(0.0, 0.4, k)
			var sit := smoothstep(0.45, 1.0, k)
			var pos := (kneel_at + Vector3(0, -0.26, 0)).lerp(kneel_at, up)
			him.position = pos.lerp(seat, sit)
			him.rotation.y = lerp_angle(PI, TAU - 0.0001, smoothstep(0.25, 0.75, k))
			leg_l.rotation.x = lerpf(-1.45 * (1.0 - up), -1.45, sit)
			leg_r.rotation.x = lerpf(0.55 * (1.0 - up), -1.45, sit)
			arm_l.rotation.x = -1.0
			arm_r.rotation.x = -1.0
			tin_at = (him.position + Vector3(0, 0.62, 0) + _fwd(him) * 0.32).lerp(lap, sit)
		"ribbon", "lid", "push", "done":
			him.position = seat
			him.rotation.y = 0.0
			leg_l.rotation.x = -1.45
			leg_r.rotation.x = -1.45
			arm_l.rotation.x = -0.95
			arm_r.rotation.x = -0.95 + (sin(tt * 9.0) * 0.12 if beat == "ribbon" else 0.0)
			torso.rotation.x = 0.12
			tin_at = lap
			if beat == "lid":
				lid = smoothstep(0.0, 0.6, k)
				light = smoothstep(0.1, 0.7, k)
			elif beat in ["push", "done"]:
				lid = 1.0
				light = 1.0 + 0.6 * k
	# Walking: legs and arms swing.
	if walk > 0.0:
		var sw := sin(tt * 9.0) * 0.55 * walk
		leg_l.rotation.x = sw
		leg_r.rotation.x = -sw
		arm_l.rotation.x = -sw * 0.7
		arm_r.rotation.x = sw * 0.7
		him.position.y += absf(sin(tt * 9.0)) * 0.03 * walk
	_tin.position = tin_at
	_tin.rotation.y = 0.0 if beat in ["ribbon", "lid", "push", "done", "rise"] else 0.3
	_lid.rotation.x = -1.95 * lid
	# The ribbon comes loose: the bow shrinks, the bands slide off the sides.
	var r := 0.0
	if beat == "ribbon":
		r = smoothstep(0.25, 0.9, k)
	elif beat in ["lid", "push", "done"]:
		r = 1.0
	for i in _ribbon.size():
		var rb := _ribbon[i]
		rb.visible = r < 0.99
		rb.scale = Vector3.ONE * (1.0 - r * 0.9)
		rb.position.y = float(rb.get_meta("y")) - r * 0.25
		rb.position.x = float(rb.get_meta("x")) + r * (0.3 if i % 2 == 0 else -0.3)
	# The light from inside.
	_glow.visible = light > 0.01
	(_glow.material_override as StandardMaterial3D).emission_energy_multiplier = 1.0 + light * 5.0
	_tin_light.light_energy = light * 3.4
	_shaft.visible = light > 0.01
	_shaft.scale = Vector3(1.0, maxf(0.01, light), 1.0)
	(_shaft.material_override as StandardMaterial3D).albedo_color.a = 0.22 * minf(1.0, light)
	_sparks.emitting = light > 0.3
	# The glint under the bench in the first beats.
	_glint.visible = beat in ["wide", "kneel"] and not (beat == "kneel" and k > 0.5)
	var tw := pow(maxf(0.0, sin(tt * 5.0)), 6.0)
	_glint.scale = Vector3.ONE * (0.4 + tw * 1.2)
	# Her: watching him, then the light; blinking.
	var look_at := Cine.head_point(him) if beat in ["wide", "kneel", "rise"] else _tin.global_position + Vector3(0, 0.2, 0)
	Cine.head_toward(her, look_at, 0.8)
	Cine.head_toward(him, _tin.global_position if beat != "wide" else Cine.head_point(her), 0.7 if beat != "wide" else 0.3)
	Cine.animate_face(her, false, 0.0, delta)
	Cine.animate_face(him, false, 0.0, delta)
	_camera_opening(tt)


func _fwd(n: Node3D) -> Vector3:
	return Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))


## Camera keys: [time, position, look, fov]. Between keys it glides (smoothstep), with a faint handheld drift.
const CAM_KEYS := [
	[0.0, Vector3(3.4, 3.4, 7.0), Vector3(-0.4, 0.6, 0.4), 54.0],
	[1.8, Vector3(2.1, 1.8, 4.6), Vector3(-0.5, 0.55, 0.4), 48.0],
	[3.5, Vector3(1.6, 1.3, 3.9), Vector3(-0.6, 0.55, 0.2), 46.0],
	[5.0, Vector3(0.6, 1.45, 3.6), Vector3(-0.15, 0.9, 0.2), 44.0],
	[6.4, Vector3(0.6, 1.75, 3.5), Vector3(-0.3, 1.0, 0.3), 40.0],
	[8.0, Vector3(0.1, 2.3, 2.4), Vector3(-0.7, 0.8, 0.4), 40.0],   # rise above them, so the push comes down onto the tin
	[9.3, Vector3(-0.78, 1.75, 0.95), Vector3(-0.78, 0.74, 0.44), 30.0],   # steep, down into the open tin (his face stays above the frame)
]


func _camera_opening(tt: float) -> void:
	var a: Array = CAM_KEYS[0]
	var b: Array = CAM_KEYS[CAM_KEYS.size() - 1]
	for i in CAM_KEYS.size() - 1:
		if tt >= float(CAM_KEYS[i][0]) and tt < float(CAM_KEYS[i + 1][0]):
			a = CAM_KEYS[i]
			b = CAM_KEYS[i + 1]
			break
	if tt >= float(b[0]):
		a = b
	var span := maxf(0.001, float(b[0]) - float(a[0]))
	var k := smoothstep(0.0, 1.0, clampf((tt - float(a[0])) / span, 0.0, 1.0))
	var pos: Vector3 = (a[1] as Vector3).lerp(b[1], k)
	var look: Vector3 = (a[2] as Vector3).lerp(b[2], k)
	pos += Vector3(sin(tt * 0.7) * 0.03, sin(tt * 1.1) * 0.02, 0)
	cam.fov = lerpf(float(a[3]), float(b[3]), k)
	cam.look_at_from_position(pos, look, Vector3.UP)


func _rooftop() -> void:
	# Deck, parapet, potted plants, the bench, fairy lights, lanterns, the city far below.
	_box(Vector3(0, -0.05, 1.0), Vector3(9, 0.1, 7), WOOD)
	for x in range(-4, 5):
		_box(Vector3(x, 0.006, 1.0), Vector3(0.03, 0.01, 7), WOOD.darkened(0.25))
	_box(Vector3(0, 0.45, -2.4), Vector3(9, 0.9, 0.2), Color("cfc3ae"))
	for side in [-1.0, 1.0]:
		_box(Vector3(4.5 * side, 0.45, 1.0), Vector3(0.2, 0.9, 7), Color("cfc3ae"))
	for x in [-3.6, -2.2, 2.0, 3.5]:   # potted plants along the parapet
		_box(Vector3(x, 0.25, -1.9), Vector3(0.5, 0.5, 0.5), Color("b5653a"))
		for j in 5:
			_box(Vector3(x + _rng.randf_range(-0.2, 0.2), 0.6 + j * 0.09, -1.9 + _rng.randf_range(-0.2, 0.2)),
				Vector3(0.22, 0.2, 0.22), Color("3f7a3a").lerp(Color("6fb04a"), _rng.randf()))
		if _rng.randf() < 0.7:
			_sphere(Vector3(x + 0.1, 1.05, -1.85), 0.06, Color("ff7aa8"), 1.5)
	# the bench (seat higher than the title's, so the tin fits under it)
	var bm := VoxelMesher.new()
	for x in range(-6, 6):
		bm.add(Vector3i(x, 2, 0), WOOD.lightened(0.05))
		bm.add(Vector3i(x, 2, 1), WOOD.lightened(0.15))
		bm.add(Vector3i(x, 4, -1), WOOD)
	for x in [-6, 5]:
		for y in 2:
			bm.add(Vector3i(x, y, 0), WOOD.darkened(0.3))
			bm.add(Vector3i(x, y, 1), WOOD.darkened(0.3))
		bm.add(Vector3i(x, 3, -1), WOOD.darkened(0.3))
	var bench := Node3D.new()
	bench.position = Vector3(-0.1, 0, -0.08)
	add_child(bench)
	for mesh in bm.build_chunks(0.18, 32):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		bench.add_child(mi)
	her = _person("her", Vector3(0.52, 0.12, 0.08))
	her.set_meta("long_hair", true)
	(her.get_node("LegL") as Node3D).rotation.x = -1.45
	(her.get_node("LegR") as Node3D).rotation.x = -1.45
	(her.get_node("Torso/ArmL") as Node3D).rotation.x = -0.5
	(her.get_node("Torso/ArmR") as Node3D).rotation.x = -0.5
	him = _person("him", Vector3(-2.8, 0, 1.5))
	_tin = _make_tin(true)
	add_child(_tin)
	_glint = _sphere(Vector3(-0.8, 0.3, 0.05), 0.04, Color("fff6c8"), 9.0)
	# fairy lights zig-zagging overhead between two poles
	for side in [-1.0, 1.0]:
		_box(Vector3(3.9 * side, 1.4, -2.1), Vector3(0.08, 2.8, 0.08), Color("3a3d44"))
	_string_lights(Vector3(-3.9, 2.75, -2.1), Vector3(3.9, 2.75, -2.1), 0.45, 30)
	_string_lights(Vector3(-3.9, 2.75, -2.1), Vector3(3.9, 2.6, 3.2), 0.6, 28)
	# warm lanterns on the parapet corners
	for p in [Vector3(-4.3, 1.05, -2.2), Vector3(4.3, 1.05, -2.2)]:
		_box(p, Vector3(0.22, 0.3, 0.22), Color("ffcf7a"), 3.0)
		var l := OmniLight3D.new()
		l.light_color = Color("ffbf6a")
		l.light_energy = 1.2
		l.omni_range = 4.5
		l.position = p
		add_child(l)
	# the city far below and away: windows and street glow, blurred by the depth of field
	for i in 140:
		var p := Vector3(_rng.randf_range(-60, 60), _rng.randf_range(-14, 6), _rng.randf_range(-70, -30))
		var c: Color = [Color("ffd28a"), Color("ffe6b8"), Color("8fd3ff"), Color("ff9a7a")][i % 4]
		_box(p, Vector3(0.6, 0.6, 0.1), c, _rng.randf_range(1.5, 4.0))
	_sky_dome(Vector3.ZERO)
	# light inside the tin
	_tin_light = OmniLight3D.new()
	_tin_light.light_color = WARM
	_tin_light.omni_range = 3.2
	_tin_light.light_energy = 0.0
	_tin.add_child(_tin_light)
	_tin_light.position = Vector3(0, 0.4, 0)
	var fill := OmniLight3D.new()   # soft fill so their faces read
	fill.light_color = Color("ffd6a8")
	fill.light_energy = 0.7
	fill.omni_range = 3.5
	fill.position = Vector3(0.2, 1.8, 1.6)
	add_child(fill)
	for pk in [["queenchie", Vector3(1.4, 0, 0.9), -0.6], ["dog", Vector3(1.9, 0, 0.3), -0.9]]:
		var r: Array = PetActor._build(str(pk[0]))
		var n := Node3D.new()
		n.position = pk[1]
		n.rotation.y = float(pk[2])
		n.add_child(r[0])
		add_child(n)
		_pets.append({"node": n, "tail": r[1], "ph": _rng.randf() * TAU})


## The tin: a rose-red box with a gold band, a heart on the lid, a cream ribbon and bow, a little tag.
## `ribboned`: the opening's tin (ribbon, glow, light shaft, sparks are kept for animation).
func _make_tin(ribboned: bool) -> Node3D:
	var tin := Node3D.new()
	var w := 0.52
	var h := 0.26
	var d := 0.36
	_box_in(tin, Vector3(0, h * 0.5, 0), Vector3(w, h, d), TIN)
	_box_in(tin, Vector3(0, h * 0.62, 0), Vector3(w + 0.01, 0.03, d + 0.01), GOLD, 0.6)
	var lid := Node3D.new()
	lid.position = Vector3(0, h, -d * 0.5)   # hinged at the back (his side)
	tin.add_child(lid)
	_box_in(lid, Vector3(0, 0.025, d * 0.5), Vector3(w + 0.02, 0.05, d + 0.02), TIN.lightened(0.08))
	var heart := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	heart.mesh = q
	var hm := StandardMaterial3D.new()
	hm.albedo_texture = _heart_tex
	hm.albedo_color = GOLD
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	hm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	hm.emission_enabled = true
	hm.emission = GOLD
	hm.emission_energy_multiplier = 0.6
	heart.material_override = hm
	heart.rotation.x = -PI * 0.5
	heart.position = Vector3(0, 0.052, d * 0.5)
	lid.add_child(heart)
	var glow := MeshInstance3D.new()   # the light inside, seen when the lid lifts
	var gq := QuadMesh.new()
	gq.size = Vector2(w - 0.04, d - 0.04)
	glow.mesh = gq
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("fff0c0")
	gm.emission_enabled = true
	gm.emission = WARM
	gm.emission_energy_multiplier = 3.0
	glow.material_override = gm
	glow.rotation.x = -PI * 0.5
	glow.position = Vector3(0, h - 0.02, 0)
	tin.add_child(glow)
	var shaft := MeshInstance3D.new()   # a soft column of light rising from it
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.16
	cyl.height = 2.2
	cyl.cap_top = false
	cyl.cap_bottom = false
	shaft.mesh = cyl
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.albedo_color = Color(1.0, 0.82, 0.45, 0.22)
	shaft.material_override = sm
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shaft.position = Vector3(0, h + 1.1, 0)
	tin.add_child(shaft)
	var sparks := _heart_sparks()
	sparks.position = Vector3(0, h, 0)
	tin.add_child(sparks)
	if ribboned:
		_lid = lid
		_glow = glow
		_shaft = shaft
		_sparks = sparks
		glow.visible = false
		shaft.visible = false
		var cream := Color("fff4d6")
		for spec in [[Vector3(0, h + 0.055, 0), Vector3(0.05, 0.012, d + 0.04)], [Vector3(0, h + 0.056, 0), Vector3(w + 0.04, 0.012, 0.05)],
				[Vector3(-0.05, h + 0.09, 0), Vector3(0.09, 0.05, 0.03)], [Vector3(0.05, h + 0.09, 0), Vector3(0.09, 0.05, 0.03)],
				[Vector3(w * 0.5 + 0.03, h * 0.4, 0.06), Vector3(0.012, 0.07, 0.05)]]:
			var rb := _box_in(tin, spec[0], spec[1], cream if spec[1].y < 0.06 else Color("ff7aa8"))
			rb.set_meta("x", rb.position.x)
			rb.set_meta("y", rb.position.y)
			_ribbon.append(rb)
		_ribbon[2].rotation.z = 0.5
		_ribbon[3].rotation.z = -0.5
	else:
		lid.rotation.x = -1.95
	return tin


func _heart_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _heart_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.amount = 20 if GraphicsQuality.current() == GraphicsQuality.SMOOTH else 40   # CPU particles: half on the lowest setting
	p.lifetime = 2.6
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.14, 0.02, 0.1)
	p.direction = Vector3(0, 1, 0)
	p.spread = 22.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.5, 1.0))
	g.set_color(1, Color(1.0, 0.45, 0.65, 0.0))
	p.color_ramp = g
	return p


# ------------------------------------------------------------------ the memory wall

func _wall() -> void:
	var o := MEM
	# the floating patch of grass under the open tin
	var isl := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.5
	cy.bottom_radius = 1.25
	cy.height = 0.3
	isl.mesh = cy
	isl.material_override = _mat(Color("4f8a4a"), 0.0)
	isl.position = o + Vector3(0, -0.62, 1.2)
	add_child(isl)
	var under := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 1.25
	cone.bottom_radius = 0.1
	cone.height = 1.1
	under.mesh = cone
	under.material_override = _mat(Color("6b4a32"), 0.0)
	under.position = o + Vector3(0, -1.32, 1.2)
	add_child(under)
	for i in 26:   # flowers and tufts
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 1.3
		var p := o + Vector3(cos(a) * r, -0.43, 1.2 + sin(a) * r)
		if p.distance_to(o + Vector3(0, -0.43, 1.2)) < 0.45:
			continue
		var c: Color = [Color("ff7aa8"), Color("fff4d6"), Color("ffd166"), Color("c58bff"), Color("6fb04a")][i % 5]
		_box(p, Vector3(0.07, 0.09, 0.07), c, 0.4 if i % 5 < 4 else 0.0)
	_wall_tin = _make_tin(false)
	_wall_tin.position = o + Vector3(0, -0.47, 1.2)
	_wall_tin.scale = Vector3.ONE * 1.4
	add_child(_wall_tin)
	var wl := OmniLight3D.new()
	wl.light_color = WARM
	wl.light_energy = 2.4
	wl.omni_range = 4.0
	wl.position = o + Vector3(0, 0.2, 1.6)
	add_child(wl)
	for n in _wall_tin.get_children():
		if n is CPUParticles3D:
			_wall_sparks = n
			n.emitting = true
	for pk in [["queenchie", Vector3(-0.85, -0.47, 1.45), 0.5], ["dog", Vector3(0.85, -0.47, 1.45), -0.5]]:
		var r: Array = PetActor._build(str(pk[0]))
		var n := Node3D.new()
		n.position = o + (pk[1] as Vector3)
		n.rotation.y = float(pk[2])
		n.scale = Vector3.ONE * 0.85
		n.add_child(r[0])
		add_child(n)
		_pets.append({"node": n, "tail": r[1], "ph": _rng.randf() * TAU})
	# blurred scenes from the chapters, drifting far behind
	var flashes := flash_textures(160)
	for i in flashes.size():
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(7.2, 3.2)
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = flashes[i]
		m.albedo_color = Color(1, 1, 1, 0.0)
		q.material_override = m
		var col := i % 4
		var row := (i / 4) % 3
		q.position = o + Vector3(-11.0 + col * 7.4 + (row % 2) * 2.5, -0.5 + row * 3.6, -16.0 - (i % 3) * 2.0)
		add_child(q)
		_stills.append({"node": q, "mat": m, "ph": float(i) * 1.7, "base": q.position})
	# bokeh: soft lights of all colors far away
	for i in 70:
		var p := o + Vector3(_rng.randf_range(-16, 16), _rng.randf_range(-3, 9), _rng.randf_range(-22, -9))
		var s := _sphere(p, _rng.randf_range(0.08, 0.22), BULBS[i % BULBS.size()], _rng.randf_range(2.0, 5.0))
		s.set_meta("float", true)
	_sky_dome(o)
	# the cards: videos first, then photos, on strings of fairy lights
	var items := CapsuleRules.wall_items(data)
	var slots := CapsuleRules.wall_slots(items.size())
	var rows := {}
	for i in items.size():
		var sl: Vector3 = slots[i]
		var key := "%d|%.2f" % [signi(int(sl.x)), sl.y]
		if not rows.has(key):
			rows[key] = sl
		var kind: String = items[i][0]
		var file: String = items[i][1]
		var card := _card(kind, sl.z)
		card.position = o + Vector3(sl.x, sl.y, 0)
		add_child(card)
		var half := Vector2(0.31, 0.37) * sl.z if kind == "photo" else Vector2(0.4, 0.3) * sl.z
		cards.append({"node": card, "kind": kind, "file": file, "half": half, "base": card.position,
			"ph": _rng.randf() * TAU, "hover": 0.0})
		_queue.append([i, CapsuleRules.dir + "/" + (file if kind == "photo" else CapsuleRules.poster(file)), kind == "video"])
	for key in rows:   # one string per row and side, sagging, with bulbs, above the cards
		var sl: Vector3 = rows[key]
		var side := signf(sl.x)
		var y := sl.y + 0.45 * sl.z + 0.06
		_string_lights(o + Vector3(side * 1.95, y + 0.05, -0.02), o + Vector3(side * 4.4, y + 0.05, -0.02), 0.12, 9)


## A card on the wall: a white polaroid frame with the photo (or a dark film frame with a poster and a play
## mark), a clothespin and a thread up to the string. The picture's texture loads a moment later.
func _card(kind: String, s: float) -> Node3D:
	var n := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	var photo := kind == "photo"
	var fw := 0.62 if photo else 0.8
	var fh := 0.74 if photo else 0.6
	var frame := _box_in(body, Vector3(0, 0, -0.01), Vector3(fw, fh, 0.015), Color("fffdf6") if photo else Color("231a26"))
	frame.name = "Frame"
	(frame.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if photo:
		(frame.material_override as StandardMaterial3D).albedo_color = Color("efe6d2")
	var pic := MeshInstance3D.new()
	pic.name = "Pic"
	var q := QuadMesh.new()
	q.size = Vector2(0.54, 0.54) if photo else Vector2(0.72, 0.405)
	pic.mesh = q
	var m := StandardMaterial3D.new()   # unshaded: the picture shows its own colors, never washed out
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("3a2f45")
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.material_override = m
	pic.position = Vector3(0, 0.05 if photo else 0.0, 0.0)
	body.add_child(pic)
	if not photo:   # film holes and a play mark
		for x in range(-5, 6):
			_box_in(body, Vector3(x * 0.07, 0.265, 0.0), Vector3(0.03, 0.025, 0.004), Color("fff4d6"), 0.4)
			_box_in(body, Vector3(x * 0.07, -0.265, 0.0), Vector3(0.03, 0.025, 0.004), Color("fff4d6"), 0.4)
		var tri := MeshInstance3D.new()
		var am := ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.05, 0.07, 0), Vector3(0.08, 0, 0), Vector3(-0.05, -0.07, 0)])
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		tri.mesh = am
		var tm := StandardMaterial3D.new()
		tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tm.albedo_color = Color(1, 1, 1, 0.85)
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.cull_mode = BaseMaterial3D.CULL_DISABLED
		tri.material_override = tm
		tri.position = Vector3(0.0, 0.0, 0.012)
		body.add_child(tri)
	var pin := _box_in(body, Vector3(0, fh * 0.5 + 0.01, 0.01), Vector3(0.05, 0.12, 0.03), Color("c8a46a"))
	pin.name = "Pin"
	_box_in(n, Vector3(0, fh * 0.5 + 0.08, 0), Vector3(0.006, 0.12, 0.006), Color("e8dcc0"))
	n.scale = Vector3.ONE * s
	return n


func _load_next() -> void:
	var job: Array = _queue.pop_front()
	var i: int = job[0]
	if i >= cards.size():
		return
	var img := Image.load_from_file(ProjectSettings.globalize_path(str(job[1])))
	if img == null or img.is_empty():
		return
	var pic := (cards[i].node as Node3D).get_node("Body/Pic") as MeshInstance3D
	var m := pic.material_override as StandardMaterial3D
	if bool(job[2]):
		if img.get_width() >= img.get_height():
			img.resize(128, 72, Image.INTERPOLATE_BILINEAR)
		else:   # a portrait video: a tall picture in the film frame
			img.resize(72, 128, Image.INTERPOLATE_BILINEAR)
			(pic.mesh as QuadMesh).size = Vector2(0.24, 0.43)
	else:
		img = ChapterStage._square(img, 96)
	var tex := ImageTexture.create_from_image(img)
	m.albedo_color = Color(0.92, 0.92, 0.92)
	m.albedo_texture = tex


func _animate_wall(delta: float) -> void:
	var tt := _wall_t
	# the camera breathes, and leans a little toward the pointer
	var pos := MEM + Vector3(sin(tt * 0.21) * 0.18 + _mouse.x * 0.35, 1.85 + sin(tt * 0.33) * 0.06 - _mouse.y * 0.18, 6.4)
	var look := MEM + Vector3(_mouse.x * 0.2, 1.8 - _mouse.y * 0.1, 0)
	var settle := smoothstep(0.0, 2.2, tt)   # a slow drift-in from the flash
	pos.z += (1.0 - settle) * 1.6
	pos.y += (1.0 - settle) * 0.4
	cam.fov = lerpf(36.0, 50.0, settle)
	cam.look_at_from_position(pos, look, Vector3.UP)
	for i in cards.size():
		var c: Dictionary = cards[i]
		var n: Node3D = c.node
		var target := 1.0 if i == hovered else 0.0
		c.hover = lerpf(float(c.hover), target, 1.0 - exp(-12.0 * delta)) if delta > 0.0 else target
		var h := float(c.hover)
		n.position = (c.base as Vector3) + Vector3(0, -0.04 * h, 0.35 * h)
		n.rotation.z = sin(tt * 0.9 + float(c.ph)) * 0.05 * (1.0 - h)
		n.rotation.y = sin(tt * 0.6 + float(c.ph)) * 0.08 * (1.0 - h)
		var body := n.get_node("Body") as Node3D
		body.scale = Vector3.ONE * (1.0 + 0.12 * h)
		var pm := (n.get_node("Body/Pic") as MeshInstance3D).material_override as StandardMaterial3D
		if pm.albedo_texture:   # hovered: the picture brightens
			pm.albedo_color = Color(0.92, 0.92, 0.92).lerp(Color.WHITE, h)
		# a card fades in one after another as the wall appears
		n.visible = tt > 0.15 + i * 0.06
	for s in _stills:   # chapters drift and breathe in and out, far and blurred
		var m: StandardMaterial3D = s.mat
		var w := 0.5 + 0.5 * sin(tt * 0.35 + float(s.ph))
		m.albedo_color.a = 0.15 + 0.45 * w * smoothstep(0.0, 2.0, tt)
		(s.node as Node3D).position = (s.base as Vector3) + Vector3(sin(tt * 0.05 + float(s.ph)) * 0.8, sin(tt * 0.08 + float(s.ph)) * 0.3, 0)
	for p in _pets:
		if p.tail:
			(p.tail as Node3D).rotation.z = sin((float(p.ph) + tt) * 9.0) * 0.5
	_wall_tin.rotation.y = sin(tt * 0.4) * 0.15


# ------------------------------------------------------------------ helpers

## The chapter stills (res://art/capsule_flash), shrunk to `w` px wide so they read soft and blurred.
static func flash_textures(w: int) -> Array:
	var out: Array = []
	for i in range(1, 13):
		var path := "res://art/capsule_flash/flash_%02d.jpg" % i
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var img := tex.get_image()
		if img == null:
			continue
		img.resize(w, maxi(1, int(w * float(img.get_height()) / img.get_width())), Image.INTERPOLATE_BILINEAR)
		out.append(ImageTexture.create_from_image(img))
	return out


## A 16 x 16 pixel heart (white, for tinting).
static func heart_texture() -> ImageTexture:
	var rows := ["................", "..XXX......XXX..", ".XXXXX....XXXXX.", "XXXXXXX..XXXXXXX", "XXXXXXXXXXXXXXXX",
		"XXXXXXXXXXXXXXXX", "XXXXXXXXXXXXXXXX", ".XXXXXXXXXXXXXX.", "..XXXXXXXXXXXX..", "...XXXXXXXXXX...",
		"....XXXXXXXX....", ".....XXXXXX.....", "......XXXX......", ".......XX.......", "................", "................"]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			img.set_pixel(x, y, Color.WHITE if rows[y][x] == "X" else Color(1, 1, 1, 0))
	return ImageTexture.create_from_image(img)


func _environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("0b0a20")
	mat.sky_horizon_color = Color("4a2550")
	mat.ground_horizon_color = Color("4a2550")   # the same as the sky's horizon: no hard band
	mat.ground_bottom_color = Color("1c1030")
	mat.ground_curve = 0.25
	mat.sky_curve = 0.2
	mat.sun_angle_max = 0.0
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("3d3a78")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.85
	GraphicsQuality.apply_env(env, GraphicsQuality.current(), true)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color("aab8ff")
	moon.light_energy = 0.4
	moon.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-150), 0)
	add_child(moon)


func _sky_dome(o: Vector3) -> void:
	_sphere(o + Vector3(-20, 34, -110), 7.0, Color("fff6dc"), 2.2)
	for i in 150:
		var a := _rng.randf() * TAU
		var e := _rng.randf_range(0.1, 1.3)
		var d := Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * 150.0
		_sphere(o + d, _rng.randf_range(0.2, 0.5), Color("fff8e8"), _rng.randf_range(1.5, 4.0))


func _string_lights(a: Vector3, b: Vector3, sag: float, n: int) -> void:
	var prev := a
	for i in range(1, n + 1):
		var k := float(i) / n
		var p := a.lerp(b, k) - Vector3(0, sin(k * PI) * sag, 0)
		var mid := (prev + p) * 0.5
		var seg := _box(mid, Vector3(0.012, 0.012, prev.distance_to(p)), Color("1a1a1e"))
		seg.look_at_from_position(mid, p, Vector3.UP if absf((p - prev).normalized().y) < 0.99 else Vector3.RIGHT)
		if i < n:
			_bulbs.append(_sphere(p - Vector3(0, 0.04, 0), 0.035, BULBS[i % BULBS.size()], 3.0))
		prev = p


func _person(look: String, at: Vector3) -> Node3D:
	var p := CharacterBuilder.build(look)
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	p.position = at
	add_child(p)
	Cine.add_face(p, CharacterBuilder.LOOKS[look].skin)
	return p


func _box_in(parent: Node3D, pos: Vector3, size: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(c, glow)
	mi.position = pos
	parent.add_child(mi)
	return mi


func _box(pos: Vector3, size: Vector3, c: Color, glow := 0.0) -> MeshInstance3D:
	return _box_in(self, pos, size, c, glow)


func _sphere(pos: Vector3, r: float, c: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	mi.mesh = sm
	mi.material_override = _mat(c, glow)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	return m
