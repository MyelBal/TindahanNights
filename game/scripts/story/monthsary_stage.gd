class_name MonthsaryStage
extends LoadingScene
## The Monthsary's 29 seconds: the loading screen's hill over the sea (the one every launch turns into the horde),
## at night, and this time nothing comes. The two of them, the pets, nine heart lanterns that rise into one big
## heart, fireworks behind it. Everything is driven by scene_time(t, delta) from the cutscene clock; the parent's
## own camera and its horde/monster builders are switched off.

const LENGTH := 29.0
const FIRST_RELEASE := 10.0
const RELEASE_GAP := 0.8
const FLIGHT := 5.0
const KEEPER_AT := 24.4          # the last lantern, the one they keep
## The big heart over the sea (the camera of the 18 to 25 s shot looks at it from about 35 m).
const HEART_AT := Vector3(0.0, 16.4, -23.0)
const HEART_R := 3.4
const HANDS := Vector3(0.0, 1.25, -0.45)
const KEEPER_DROP := 0.32        # the last lantern sits low and small: at hand height it hid her face
const KEEPER_SIZE := 0.7
const FIRST_DROP := 0.26
const PIXEL := 0.2                       # one lantern pixel (metres): a lantern is 7 wide, 1.4 m
const HELD_SCALE := 0.32
const FW_FROM := 18.6
const FW_TO := 25.5
const FW_GAP := 0.55
const FW_EMITTERS := 5
const ROSE := Color("ff7fa8")
const BITMAP := [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
const HOLD := -1.12              # arms forward, holding the lantern
const UP := -2.4                 # arms thrown up as one is let go
const SHOTS := [
	# [from, to, camera at the start, camera at the end, looks at at the start, at the end]
	[0.0, 4.5, Vector3(1.9, 1.7, 9.4), Vector3(0.9, 2.0, 8.4), Vector3(0.0, 1.8, -6.0), Vector3(0.0, 1.9, -6.0)],
	[4.5, 9.5, Vector3(0.8, 1.7, -3.9), Vector3(0.4, 1.7, -3.4), Vector3(0.0, 1.75, 0.3), Vector3(0.0, 1.75, 0.3)],
	[9.5, 18.0, Vector3(0.4, 1.4, 5.5), Vector3(0.0, 2.6, 8.5), Vector3(0.0, 2.0, -2.0), Vector3(0.0, 8.0, -20.0)],
	[18.0, 25.0, Vector3(0.0, 3.2, 10.0), Vector3(0.0, 4.2, 12.5), Vector3(0.0, 8.0, -20.0), Vector3(0.0, 8.6, -20.0)],
	[25.0, 29.1, Vector3(-1.6, 1.7, -3.7), Vector3(-1.0, 1.7, -3.2), Vector3(0.0, 1.75, 0.3), Vector3(0.0, 1.75, 0.3)],
]

var _him: Node3D
var _pets: Array[Dictionary] = []
var _lan: Array[Node3D] = []      # nine that rise, then the one they keep
var _lan_mesh: ArrayMesh
var _lan_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _held_light: OmniLight3D
var _faces_light: OmniLight3D
var _fill: OmniLight3D
var _fw: Array[CPUParticles3D] = []
var _fw_mats: Array[StandardMaterial3D] = []
var _fw_light: OmniLight3D
var _fw_fired := 0
var _fw_flash := 0.0
var _row: Array[Label] = []
var _row_box: HBoxContainer
var _placeholder: Camera3D
var _scene_t := 0.0
var _fw_rng := RandomNumberGenerator.new()
var _bark_t := -1.0


func _init() -> void:
	# The cutscene refuses a stage with no `cam`, and the parent only makes its camera in _ready (once in the tree).
	_placeholder = Camera3D.new()
	cam = _placeholder


func _ready() -> void:
	super()
	if is_instance_valid(_placeholder):
		_placeholder.free()
	_fw_rng.seed = 909
	_night()
	_stars()
	_moon()
	_make_lanterns()
	_fireworks_make()
	_hearts_row()
	scene_time(0.0, 0.0)


# ------------------------------------------------------------------ what the parent builds, switched off

func _creatures() -> void:
	pass


func _horde_make() -> void:
	pass


func _lunger_make() -> void:
	pass


func _hill_behind() -> void:
	pass


func _birds_make(_n: int) -> void:
	pass


func _sky_lanterns(_n: int) -> void:
	pass   # the only lanterns in this sky are the nine


func _place_camera() -> void:
	pass   # scene_time places it


## The sea at night: dark and glossy, so the moon and the lanterns shine in it.
func _sea() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("0a1530")
	mat.metallic = 0.0
	mat.metallic_specular = 0.8
	mat.roughness = 0.16
	mi.material_override = mat
	mi.position = Vector3(0, -7.0, -300)
	add_child(mi)


## The store, closed for the night: shuttered window, one porch lamp, a string of small bulbs under the eaves.
func _store_on_hill() -> void:
	var b := STORE_AT
	var wall := Color("8c7d68")
	var wood := Color("5e4029")
	for part in [[Vector3(0, 1.3, 1.27), Vector3(3.4, 2.6, 0.06)], [Vector3(-1.67, 1.3, 0), Vector3(0.06, 2.6, 2.6)],
			[Vector3(1.67, 1.3, 0), Vector3(0.06, 2.6, 2.6)], [Vector3(0, 0.42, -1.27), Vector3(3.4, 0.84, 0.06)],
			[Vector3(0, 2.2, -1.27), Vector3(3.4, 0.8, 0.06)], [Vector3(-1.45, 1.32, -1.27), Vector3(0.5, 0.96, 0.06)],
			[Vector3(1.45, 1.32, -1.27), Vector3(0.5, 0.96, 0.06)]]:
		_box(b + part[0], part[1], wall)
	_box(b + Vector3(0, 1.32, -1.25), Vector3(2.4, 0.96, 0.05), wood)   # the shutter, down
	for i in 6:
		_box(b + Vector3(0, 0.9 + i * 0.16, -1.29), Vector3(2.4, 0.03, 0.02), wood.darkened(0.3))
	var roof := _box(b + Vector3(0, 2.7, 0.05), Vector3(3.9, 0.16, 3.1), Color("8a3524"))
	roof.rotation.x = -0.08
	_box(b + Vector3(0, 0.88, -1.4), Vector3(2.6, 0.06, 0.32), wood)
	for i in 7:
		var s := _box(b + Vector3(-1.5 + i * 0.5, 1.98, -1.72), Vector3(0.5, 0.05, 0.95), Color("a82a26") if i % 2 == 0 else Color("cfc9bd"))
		s.rotation.x = 0.32
	var board := Label3D.new()
	board.text = "SARI-SARI STORE"
	board.font_size = 56
	board.pixel_size = 0.0055
	board.outline_size = 10
	board.modulate = Color("c9a24a")
	board.outline_modulate = Color("21110a")
	board.position = b + Vector3(0, 2.32, -1.31)
	board.rotation.y = PI
	add_child(board)
	for i in 9:   # the little bulbs, warm, along the front of the awning
		var bulb := _sphere(b + Vector3(-1.7 + i * 0.425, 2.3 - 0.1 * sin(float(i) / 8.0 * PI), -1.78), 0.05, Color("ffd9a0"), 3.5)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffbf7a")
	lamp.light_energy = 0.9
	lamp.omni_range = 4.0
	lamp.position = b + Vector3(0, 2.1, -2.0)
	add_child(lamp)


## Both of them standing on the edge facing the sea, the pets around them; sets what the parent animates.
func _couple() -> void:
	_him = _stander("him", Vector3(-0.6, 0.0, 0.3))
	_her = _stander("her", Vector3(0.6, 0.0, 0.3))
	_pet("queenchie", Vector3(1.7, 0.0, 0.6), 0.2, true)
	_pet("dog", Vector3(-1.7, 0.0, 0.6), -0.2, true)
	_pet("cat", Vector3(-1.15, 0.0, 0.9), 0.15, false)
	_pet("chick", Vector3(1.1, 0.0, -0.4), 0.3, false)
	_dog_tail = _pets[0].tail
	# A warm light between their faces (the lantern), a cool fill on their backs, set per shot in scene_time.
	_held_light = OmniLight3D.new()
	_held_light.light_color = Color("ffa66e")
	_held_light.omni_range = 5.0
	_held_light.light_energy = 0.0
	_held_light.position = HANDS + Vector3(0, 0.1, -0.5)
	add_child(_held_light)
	_faces_light = OmniLight3D.new()
	_faces_light.light_color = Color("ffc08a")
	_faces_light.omni_range = 4.5
	_faces_light.light_energy = 0.0
	_faces_light.position = Vector3(0.0, 1.9, -1.9)
	add_child(_faces_light)
	_fill = OmniLight3D.new()
	_fill.light_color = Color("8fa0ff")
	_fill.omni_range = 9.0
	_fill.light_energy = 0.0
	_fill.position = Vector3(0.6, 2.6, 3.2)
	add_child(_fill)


func _stander(look: String, at: Vector3) -> Node3D:
	var p := CharacterBuilder.build(look)
	var gun := p.get_node_or_null("Torso/ArmR/Gun")
	if gun:
		gun.visible = false
	p.position = at
	p.rotation.y = PI   # facing the sea
	add_child(p)
	Cine.add_face(p, CharacterBuilder.LOOKS[look].skin)
	return p


func _pet(kind: String, at: Vector3, yaw: float, wags: bool) -> void:
	# Through its script, not its class name: PetActor reads GameState, which tests lack.
	var r: Array = load("res://scripts/store/pet_actor.gd")._build(kind)
	var n := Node3D.new()
	n.position = at
	n.rotation.y = PI + yaw
	n.add_child(r[0])
	add_child(n)
	_pets.append({"node": n, "tail": r[1], "wags": wags, "base_y": n.rotation.y, "ph": float(_pets.size()) * 1.7})


# ------------------------------------------------------------------ the night

func _night() -> void:
	_sky.sky_top_color = Color("0b1030")
	_sky.sky_horizon_color = Color("4a3a78")
	_sky.ground_horizon_color = Color("2a2450")
	_sky.ground_bottom_color = Color("0a0c1c")
	_sky.sky_energy_multiplier = 1.0
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("4a5590")
	_env.ambient_light_energy = 0.6
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.fog_light_color = Color("2a2450")
	_env.fog_density = 0.003
	_env.glow_intensity = 1.0
	_env.glow_bloom = 0.25
	_env.glow_hdr_threshold = 0.9
	# The moon is the key light, shining from over the sea toward the hill.
	_sun.light_color = Color("aab8ff")
	_sun.light_energy = 0.5
	_sun.transform = Transform3D(Basis.looking_at(Vector3(0.2, -0.23, 0.95).normalized()), Vector3(-40, 46, -190))
	for l in _warm:   # the mango tree's paper lanterns keep their glow
		l.light_energy = maxf(l.light_energy, 0.5)


func _moon() -> void:
	var disc := _sphere(Vector3(-40, 46, -190), 9.0, Color("f3f1dc"), 1.4)
	(disc.material_override as StandardMaterial3D).disable_fog = true
	(disc.mesh as SphereMesh).radial_segments = 40
	(disc.mesh as SphereMesh).rings = 20
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(70, 70)
	halo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _radial(Color(0.75, 0.8, 1.0, 0.45))
	m.disable_fog = true
	m.no_depth_test = false
	halo.material_override = m
	halo.position = Vector3(-40, 46, -188)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)


## A soft round glow texture (colour in the middle, clear at the rim).
func _radial(c: Color, core := 0.3) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, core, 1.0])
	g.colors = PackedColorArray([c, Color(c.r, c.g, c.b, c.a * 0.35), Color(c.r, c.g, c.b, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


## About 260 stars on a far dome, one multi-mesh (one draw call).
func _stars() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	mm.mesh = q
	mm.instance_count = 260
	for i in 260:
		var dir := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.12, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
		var s := _rng.randf_range(0.5, 1.5) * (1.6 if i % 17 == 0 else 1.0)
		var t := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), dir * 420.0)
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color("fff3d6")
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ the heart lanterns

## One heart's mesh: a bitmap of cubes, built once and shared. Used by the lanterns here and the title's paper hearts.
static func heart_mesh(px: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := BITMAP.size()
	for r in rows:
		var line: String = BITMAP[r]
		for c in line.length():
			if line[c] != "#":
				continue
			var cx := (float(c) - 3.0) * px
			var cy := (float(rows - 1 - r) - 2.0) * px
			var glowy := 1.0 - clampf((Vector2(c - 3.0, r - 1.6).length() - 0.8) / 2.6, 0.0, 1.0)   # paler at the heart's middle
			_cube(st, Vector3(cx, cy, 0.0), Vector3(px, px, px * 1.1), ROSE.lerp(Color("ffd6e4"), glowy * 0.5))
	return st.commit()


func _make_lanterns() -> void:
	_lan_mesh = heart_mesh(PIXEL)
	_lan_mat = StandardMaterial3D.new()
	_lan_mat.vertex_color_use_as_albedo = true
	_lan_mat.roughness = 0.6
	_lan_mat.emission_enabled = true
	_lan_mat.emission = ROSE
	_lan_mat.emission_energy_multiplier = 1.7
	_lan_mat.disable_fog = true
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glow_mat.billboard_keep_scale = true
	_glow_mat.albedo_texture = _radial(Color(1.0, 0.45, 0.65, 0.34))
	_glow_mat.disable_fog = true
	var glow_mesh := QuadMesh.new()
	glow_mesh.size = Vector2(4.2, 4.2)
	for i in 10:   # nine that rise, the tenth is the one they keep
		var root := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = _lan_mesh
		mi.material_override = _lan_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var gl := MeshInstance3D.new()
		gl.mesh = glow_mesh
		gl.material_override = _glow_mat
		gl.position = Vector3(0, 0, 0.3)
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gl)
		root.visible = false
		add_child(root)
		_lan.append(root)


static func _cube(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],
		[Vector3(0, 0, -1), Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],
		[Vector3(1, 0, 0), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],
		[Vector3(-1, 0, 0), Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],
		[Vector3(0, 1, 0), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
		[Vector3(0, -1, 0), Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var tone := col.darkened(0.12 * (1.0 - n.dot(Vector3(0.3, 0.8, 0.5)) * 0.5)) if n.z <= 0.0 else col
		for k in [1, 2, 3, 1, 3, 4]:
			st.set_color(tone)
			st.set_normal(n)
			st.add_vertex(c + (f[k] as Vector3) * h)


## Where lantern i is at scene time t: [position, scale, visible].
func _lantern_state(i: int, t: float) -> Array:
	if i == 9:   # the one they keep
		if t < KEEPER_AT:
			return [HANDS, 0.0, false]
		var grow := smoothstep(0.0, 0.6, t - KEEPER_AT)
		return [HANDS + Vector3(0, sin(t * 1.7) * 0.02 - KEEPER_DROP, 0), HELD_SCALE * KEEPER_SIZE * grow, true]
	var release := FIRST_RELEASE + RELEASE_GAP * float(i)
	if i == 0 and t < release:
		var lit := smoothstep(4.3, 5.2, t)   # lit between their hands as the second shot opens
		# Low while the camera is on their faces, up to the hands before it leaves them.
		var drop := FIRST_DROP * (1.0 - smoothstep(9.3, release, t))
		return [HANDS + Vector3(0, sin(t * 1.9) * 0.02 - drop, 0), HELD_SCALE * lit, t >= 4.3]
	if t < release - 0.4:
		return [HANDS, 0.0, false]
	if t < release:
		return [HANDS, HELD_SCALE * smoothstep(release - 0.4, release - 0.05, t), true]
	var u := clampf((t - release) / FLIGHT, 0.0, 1.0)
	var hp := MonthsaryRules.heart_point(i)
	var goal := HEART_AT + Vector3(hp.x, hp.y, 0.0) * HEART_R
	var e := 1.0 - pow(1.0 - u, 2.4)          # quick off the hands, slowing into place
	var sway := sin(u * PI) * (1.0 if i % 2 == 0 else -1.0) * 2.2
	var p := HANDS.lerp(goal, e) + Vector3(sway, sin(u * PI) * 1.4, 0.0)
	var bob := 0.0 if u < 1.0 else sin(t * 1.3 + float(i)) * 0.05
	var beat := 1.0 + (0.045 * maxf(0.0, sin((t - 21.0) * 4.6)) if t > 21.4 else 0.0)
	return [p + Vector3(0, bob, 0), lerpf(HELD_SCALE, 1.0, smoothstep(0.0, 0.5, u)) * beat, true]


# ------------------------------------------------------------------ fireworks (five emitters, reused)

func _fireworks_make() -> void:
	var spark := QuadMesh.new()
	spark.size = Vector2(1.0, 1.0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	for i in FW_EMITTERS:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.albedo_texture = _radial(Color.WHITE, 0.16)
		m.disable_fog = true
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.explosiveness = 0.97
		p.amount = 52
		p.lifetime = 1.7
		p.direction = Vector3.UP
		p.spread = 180.0
		p.initial_velocity_min = 9.0
		p.initial_velocity_max = 11.5
		p.gravity = Vector3(0, -3.4, 0)
		p.damping_min = 2.0
		p.damping_max = 3.0
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.3
		p.color_ramp = ramp
		p.mesh = spark
		p.material_override = m
		add_child(p)
		_fw.append(p)
		_fw_mats.append(m)
	_fw_light = OmniLight3D.new()
	_fw_light.omni_range = 70.0
	_fw_light.light_energy = 0.0
	add_child(_fw_light)


func _burst(k: int) -> void:
	var colors := [Color("ff6f9c"), Color("ffd166"), Color("8fd0ff"), Color("ffffff"), Color("c79bff"), Color("ff9a5a")]
	var c: Color = colors[_fw_rng.randi() % colors.size()]
	var i := k % FW_EMITTERS
	# Right of the moon and clear of the heart (it must stay readable), a few on the far left.
	var at := Vector3(_fw_rng.randf_range(-3.0, 22.0), _fw_rng.randf_range(10.0, 22.0), _fw_rng.randf_range(-48.0, -36.0))
	if k % 4 == 3:
		at.x = _fw_rng.randf_range(-30.0, -22.0)
	elif absf(at.x) < 9.0 and at.y < 20.0:
		at.x = _fw_rng.randf_range(9.0, 22.0)
	var p := _fw[i]
	p.position = at
	_fw_mats[i].albedo_color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2, 1.0)   # over 1: it blooms
	p.restart()
	p.emitting = true
	_fw_light.position = at + Vector3(0, 0, 14)
	_fw_light.light_color = c
	_fw_flash = 1.0


# ------------------------------------------------------------------ the row of nine hearts at the top of the frame

func _hearts_row() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 89   # under the cutscene's own bars and text, over the picture
	add_child(layer)
	_row_box = HBoxContainer.new()
	_row_box.add_theme_constant_override("separation", 10)
	_row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_row_box)
	for i in 9:
		var l := Label.new()
		l.text = "♥"
		l.add_theme_font_size_override("font_size", 40)
		l.add_theme_color_override("font_outline_color", Color("2a0f24"))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.modulate = Color(1, 0.55, 0.7, 0.0)
		l.pivot_offset = Vector2(20, 24)
		_row_box.add_child(l)
		_row.append(l)


func _row_update(t: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	_row_box.size = Vector2(9.0 * 50.0, 52.0)
	_row_box.position = Vector2((vp.x - _row_box.size.x) * 0.5, vp.y * 0.13)
	var fade := 1.0 - smoothstep(18.0, 18.8, t)   # clear of the title card
	for i in 9:
		var since := t - (FIRST_RELEASE + RELEASE_GAP * float(i))
		var lit := since >= 0.0
		var pop := 1.0 + 0.7 * maxf(0.0, 1.0 - since / 0.35) if lit else 1.0
		_row[i].modulate = Color(1, 0.5, 0.68, (1.0 if lit else 0.22) * fade * smoothstep(9.4, 10.0, t))
		_row[i].scale = Vector2.ONE * pop


# ------------------------------------------------------------------ the clock

func scene_time(t: float, delta: float) -> void:
	_scene_t = t
	_camera(t)
	_lanterns_update(t)
	_people(t, delta)
	_pets_update(t)
	_lights(t, delta)
	while FW_FROM + FW_GAP * float(_fw_fired) <= FW_TO + 0.01 and t >= FW_FROM + FW_GAP * float(_fw_fired):
		_burst(_fw_fired)
		_fw_fired += 1
	_row_update(t)


func _camera(t: float) -> void:
	if cam == null:
		return
	for s in SHOTS:
		if t < float(s[1]) or s == SHOTS[SHOTS.size() - 1]:
			var k := smoothstep(0.0, 1.0, clampf((t - float(s[0])) / (float(s[1]) - float(s[0])), 0.0, 1.0))
			cam.position = (s[2] as Vector3).lerp(s[3], k)
			cam.look_at((s[4] as Vector3).lerp(s[5], k))
			return


func _lanterns_update(t: float) -> void:
	for i in _lan.size():
		var st := _lantern_state(i, t)
		_lan[i].visible = bool(st[2]) and float(st[1]) > 0.01
		_lan[i].position = st[0]
		_lan[i].scale = Vector3.ONE * float(st[1])


func _people(t: float, delta: float) -> void:
	var w := clampf(delta * 5.0, 0.0, 1.0)
	# Where each looks: the sea at first, at each other, then up at the lanterns, then at each other again.
	var look_him := Vector3.ZERO
	var look_her := Vector3.ZERO
	var phase := 0
	if t >= 5.0 and t < 9.8:
		phase = 1
	elif t >= 9.8 and t < 25.0:
		phase = 2
	elif t >= 25.0:
		phase = 1
	match phase:
		1:   # both at the lantern between them (their faces stay turned to the camera, a little toward each other)
			look_him = HANDS + Vector3(0, 0.45, 0)
			look_her = HANDS + Vector3(0, 0.45, 0)
		2:
			var lead := clampi(int(floor((t - FIRST_RELEASE) / RELEASE_GAP)), 0, 8)
			var target: Vector3 = _lan[lead].position if t < 18.0 else HEART_AT
			look_him = target
			look_her = target
	for who in [[_him, look_him], [_her, look_her]]:
		var p: Node3D = who[0]
		var head := p.get_node("Torso/Head") as Node3D
		if phase == 0:
			head.rotation = head.rotation.lerp(Vector3.ZERO, w)
		else:
			Cine.head_toward(p, who[1], w)
		Cine.animate_face(p, false, 0.0, delta)
	# Her head tips to his shoulder at the end; his leans in a little.
	var tip := smoothstep(25.2, 26.6, t)
	var her_h := _her.get_node("Torso/Head") as Node3D
	var him_h := _him.get_node("Torso/Head") as Node3D
	her_h.rotation.z = lerpf(her_h.rotation.z, -0.3 * tip, w)
	him_h.rotation.z = lerpf(him_h.rotation.z, 0.1 * tip, w)
	# Arms: down, up to hold the lantern between them, thrown up as each one is let go, then holding the last.
	var arm := _arm_x(t)
	for p in [_him, _her]:
		for n in ["Torso/ArmL", "Torso/ArmR"]:
			var a := p.get_node(n) as Node3D
			a.rotation.x = arm
			a.rotation.z = 0.0
	# Hands come together round the lantern: him on the right of it, her on the left (their local x is flipped).
	var close := clampf(-arm, 0.0, 1.0)
	(_him.get_node("Torso/ArmR") as Node3D).rotation.z = -0.28 * close
	(_him.get_node("Torso/ArmL") as Node3D).rotation.z = -0.1 * close
	(_her.get_node("Torso/ArmL") as Node3D).rotation.z = 0.28 * close
	(_her.get_node("Torso/ArmR") as Node3D).rotation.z = 0.1 * close


func _arm_x(t: float) -> float:
	var x := 0.0
	if t < 3.6:
		x = 0.0
	elif t < 4.7:
		x = lerpf(0.0, HOLD, smoothstep(3.6, 4.7, t))
	elif t < 18.4:
		x = HOLD
		var best := 0.0
		for i in 9:
			var d := t - (FIRST_RELEASE + RELEASE_GAP * float(i))
			var a := smoothstep(-0.35, 0.25, d) * (1.0 - smoothstep(0.25, 1.25, d))
			best = maxf(best, a)
		x = lerpf(HOLD, UP, best)
		if t > 17.6:
			x = lerpf(x, 0.0, smoothstep(17.6, 18.4, t))
	elif t < 24.0:
		x = 0.0
	elif t < 25.0:
		x = lerpf(0.0, HOLD, smoothstep(24.0, 25.0, t))
	else:
		x = HOLD
	return x


func _pets_update(t: float) -> void:
	for i in _pets.size():
		var d: Dictionary = _pets[i]
		var n: Node3D = d.node
		var ph: float = d.ph
		if d.wags:
			var fast := 1.0 + 1.6 * smoothstep(7.2, 7.6, t) * (1.0 - smoothstep(9.2, 9.6, t))   # tails go as they bark
			(d.tail as Node3D).rotation.y = sin(t * 8.0 * fast + ph) * 0.6
		var hop := maxf(0.0, sin(t * 3.0 + ph)) * 0.02 if t < 25.0 else 0.0
		n.position.y = hop
		# Every pet turns its head up toward the lanterns a little, and settles (low) for the last shot.
		var settle := smoothstep(25.0, 26.0, t)
		n.scale.y = 1.0 - 0.07 * settle


func _lights(t: float, delta: float) -> void:
	var lit := smoothstep(4.3, 5.4, t)
	_held_light.light_energy = 2.0 * lit * (1.0 - 0.65 * smoothstep(18.0, 19.0, t)) + 1.7 * smoothstep(24.4, 25.2, t)
	_held_light.light_energy = clampf(_held_light.light_energy, 0.0, 2.6) * (0.92 + 0.08 * sin(t * 13.0))
	var shot_faces := 1.0 if (t >= 4.5 and t < 9.5) or t >= 25.0 else 0.0
	_faces_light.light_energy = lerpf(_faces_light.light_energy, 0.7 * shot_faces, clampf(delta * 6.0, 0.0, 1.0))
	var behind := 1.0 if (t < 4.5 or (t >= 9.5 and t < 25.0)) else 0.0
	_fill.light_energy = lerpf(_fill.light_energy, 1.3 * behind, clampf(delta * 6.0, 0.0, 1.0))
	_fw_flash = maxf(0.0, _fw_flash - delta * 2.4)
	_fw_light.light_energy = 3.0 * _fw_flash
