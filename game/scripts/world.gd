extends Node3D
## Root of the game. The town is always loaded (it is the menu backdrop), so both peers
## have identical node paths before connecting. The host spawns players and bullets.
##
## Test flags (after `--` on the command line):
##   --solo | --host | --join=ADDR   start immediately
##   --bot                           local player walks and shoots by itself
##   --shot=PATH --shot-at=SEC       save a screenshot (absolute path)
##   --quit-at=SEC                   quit after SEC seconds

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SPAWNS := [Vector3(-2, 0, 2), Vector3(2, 0, 2)]

var _players: Node3D
var _bullets: Node3D
var _player_spawner: MultiplayerSpawner
var _bullet_spawner: MultiplayerSpawner
var _rig: CameraRig
var _hud: Hud
var _dummy: TargetDummy
var _args := {}
var _in_game := false
var _env: Environment
var _high_quality := true
var _fps_label: Label
var _grass: GrassField
var _voxel_mat: ShaderMaterial
var _hide_strength := [0.0, 0.0]


func _ready() -> void:
	_parse_args()
	_build_environment()
	var town := TownBuilder.new()
	town.build(self)
	var chunk := get_node_or_null("TownChunk_0") as MeshInstance3D
	if chunk:
		_voxel_mat = chunk.mesh.surface_get_material(0)
	_grass = GrassField.new()
	_grass.name = "Grass"
	add_child(_grass)
	_grass.setup(town.grass_points, town.grass_colors, 3)
	_players = Node3D.new()
	_players.name = "Players"
	add_child(_players)
	_bullets = Node3D.new()
	_bullets.name = "Bullets"
	add_child(_bullets)
	_player_spawner = MultiplayerSpawner.new()
	_player_spawner.name = "PlayerSpawner"
	add_child(_player_spawner)
	_player_spawner.spawn_path = _player_spawner.get_path_to(_players)
	_player_spawner.add_spawnable_scene(PLAYER_SCENE.resource_path)
	_bullet_spawner = MultiplayerSpawner.new()
	_bullet_spawner.name = "BulletSpawner"
	add_child(_bullet_spawner)
	_bullet_spawner.spawn_path = _bullet_spawner.get_path_to(_bullets)
	_bullet_spawner.spawn_function = _make_bullet
	_dummy = TargetDummy.new()
	_dummy.name = "Dummy"
	_dummy.position = Vector3(6, 0, 0)
	add_child(_dummy)
	_rig = CameraRig.new()
	_rig.name = "CameraRig"
	add_child(_rig)
	_hud = Hud.new()
	add_child(_hud)
	_hud.solo_pressed.connect(_start_solo)
	_hud.host_pressed.connect(_start_host)
	_hud.join_pressed.connect(_start_join)
	_hud.leave_pressed.connect(_leave.bind(""))
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(_on_peer_left)
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(func(reason: String) -> void: _leave(reason))
	Net.server_closed.connect(func() -> void: _leave("Your partner closed the game."))
	var fps_layer := CanvasLayer.new()
	fps_layer.layer = 5
	_fps_label = Label.new()
	_fps_label.position = Vector2(24, 860)
	_fps_label.add_theme_color_override("font_color", Color("fff4d6"))
	_fps_label.visible = _args.has("fps")
	fps_layer.add_child(_fps_label)
	add_child(fps_layer)
	set_quality(not _args.has("low"))
	_hud.show_menu()
	_run_test_flags()


func _process(_delta: float) -> void:
	if _in_game and not is_instance_valid(_rig.target):
		_rig.target = _players.get_node_or_null(str(Net.my_id()))
	var pp := PackedVector3Array()
	for p: Node3D in _players.get_children():
		if p.is_inside_tree() and not p.is_queued_for_deletion():
			pp.append(p.get_global_transform_interpolated().origin)
	_grass.set_player_positions(pp)
	_update_see_through(pp)
	if _fps_label.visible:
		_fps_label.text = "%d fps  [%s]" % [Engine.get_frames_per_second(), "High" if _high_quality else "Low"]


## Tell the voxel shader where players are on screen so trees/roofs that actually hide them fade away.
## A ray from the camera to each player against canopy/roof boxes decides "hidden"; strength eases in/out.
func _update_see_through(positions: PackedVector3Array) -> void:
	if _voxel_mat == null or _rig.camera == null:
		return
	var cam := _rig.camera
	var vp := get_viewport().get_visible_rect().size
	var view := cam.global_transform.affine_inverse()
	var space := get_world_3d().direct_space_state
	var dt := get_process_delta_time()
	var t: Array[Vector4] = []
	for k in 2:
		var w := 0.0
		var uv := Vector2.ZERO
		var depth := 0.0
		if k < positions.size():
			var p := positions[k] + Vector3(0, 1.0, 0)
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, TownBuilder.OCCLUDER_LAYER)
			var hidden := not space.intersect_ray(q).is_empty()
			_hide_strength[k] = move_toward(_hide_strength[k], 1.0 if hidden else 0.0, dt * 4.0)
			w = _hide_strength[k]
			uv = cam.unproject_position(p) / vp
			depth = -(view * p).z
		else:
			_hide_strength[k] = 0.0
		t.append(Vector4(uv.x, uv.y, depth, w))
	_voxel_mat.set_shader_parameter("targets", t)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			set_quality(not _high_quality)
		elif event.keycode == KEY_F2:
			_fps_label.visible = not _fps_label.visible


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("6fa4d8")
	sky_mat.sky_horizon_color = Color("f2d7b6")
	sky_mat.ground_horizon_color = Color("d9b99a")
	sky_mat.ground_bottom_color = Color("4a3b33")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.ambient_light_sky_contribution = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.08
	# Forward+ only (ignored on Mobile): soft contact shadows, bounce light, warm haze.
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color("ffe8cf")
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 80.0
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	_env = env
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.light_color = Color("ffe4c2")
	sun.light_energy = 1.6
	sun.light_angular_distance = 1.2
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-60, 140, 0)
	fill.light_color = Color("9fc3ff")
	fill.light_energy = 0.18
	add_child(fill)
	_add_vignette()


## Lightweight post: vignette + slight warm grade. Works on every renderer.
func _add_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform float strength = 0.45;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.35, 0.85, length(d * vec2(1.0, 1.15)));
	COLOR = vec4(0.08, 0.04, 0.06, v * strength);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


## High = all Forward+ effects. Low = for weak laptops. Toggle in game with F3.
func set_quality(high: bool) -> void:
	_high_quality = high
	_env.ssao_enabled = high
	_env.ssil_enabled = high
	_env.volumetric_fog_enabled = high
	get_viewport().msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if high else 0.77
	var sun := get_node("Sun") as DirectionalLight3D
	sun.shadow_blur = 1.4 if high else 0.6


func _make_bullet(data: Variant) -> Node:
	return Bullet.create(data[0], data[1], data[2])


@rpc("any_peer", "call_local", "reliable")
func request_shoot(origin: Vector3, dir: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	var p := _players.get_node_or_null(str(sender)) as Node3D
	if p == null or dir.length() < 0.5 or origin.distance_to(p.global_position) > 3.0:
		return
	_bullet_spawner.spawn([origin, dir.normalized(), sender])


func _start_solo() -> void:
	Net.solo()
	_enter_game("Solo practice")
	_add_player(1)


func _start_host() -> void:
	var err := Net.host()
	if err != OK:
		_hud.set_menu_status("Could not host (port %d busy?)" % Net.DEFAULT_PORT)
		return
	var ips := Net.local_addresses()
	_enter_game("Hosting. Partner joins with: %s" % (", ".join(ips) if ips.size() > 0 else "?"))
	_add_player(1)


func _start_join(text: String) -> void:
	var a := Net.parse_address(text)
	if not a.ok:
		_hud.set_menu_status(a.error)
		return
	if Net.join(a.host, a.port) != OK:
		_hud.set_menu_status("Could not start connection")
		return
	_hud.set_menu_status("Connecting to %s ..." % a.host)


func _on_connected() -> void:
	_enter_game("Connected to partner")


func _enter_game(status: String) -> void:
	_in_game = true
	_hud.show_game(status)


func _add_player(id: int) -> void:
	if _players.has_node(str(id)):
		return
	var p := PLAYER_SCENE.instantiate()
	p.name = str(id)
	p.position = SPAWNS[_players.get_child_count() % SPAWNS.size()]
	_players.add_child(p, true)
	if id == Net.my_id() and _args.has("bot"):
		p.bot = true


func _on_peer_joined(id: int) -> void:
	if not multiplayer.is_server():
		return
	_add_player(id)
	_dummy.send_state_to(id)


func _on_peer_left(id: int) -> void:
	var p := _players.get_node_or_null(str(id))
	if p and multiplayer.is_server():
		p.queue_free()


func _leave(message: String) -> void:
	Net.leave()
	_in_game = false
	for c in _players.get_children():
		c.queue_free()
	for c in _bullets.get_children():
		c.queue_free()
	_rig.target = null
	_hud.show_menu(message)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""


func _run_test_flags() -> void:
	if _args.has("zoom"):
		_rig.DISTANCE = float(_args["zoom"])
		_rig.camera.position = Vector3(0, sin(deg_to_rad(52.0)) * _rig.DISTANCE, cos(deg_to_rad(52.0)) * _rig.DISTANCE)
		(_rig.camera.attributes as CameraAttributesPractical).dof_blur_near_distance = _rig.DISTANCE - 4.0
		(_rig.camera.attributes as CameraAttributesPractical).dof_blur_far_distance = _rig.DISTANCE + 3.0
	if _args.has("look"):
		Game.my_look = _args["look"]
	if _args.has("solo"):
		_start_solo()
	elif _args.has("host"):
		_start_host()
	elif _args.has("join"):
		_start_join(_args["join"])
	if _args.has("bot"):
		Net.connected.connect(func() -> void: _bot_client_wait())
	if _args.has("shot") and not _args.has("burst"):
		var at := float(_args.get("shot-at", "4"))
		get_tree().create_timer(at).timeout.connect(_save_shot.bind(_args["shot"]))
	if _args.has("burst"):
		# --burst=N : save N frames 0.25 s apart starting at --shot-at, as <shot>_<i>.png
		var at := float(_args.get("shot-at", "4"))
		for i in int(_args["burst"]):
			get_tree().create_timer(at + i * 0.25).timeout.connect(_save_shot.bind(_args["shot"].replace(".png", "_%d.png" % i)))
	if _args.has("no-ssil"):
		_env.ssil_enabled = false
	if _args.has("no-ssao"):
		_env.ssao_enabled = false
	if _args.has("no-fog"):
		_env.volumetric_fog_enabled = false
	if _args.has("no-glow"):
		_env.glow_enabled = false
	if _args.has("no-dof"):
		_rig.camera.attributes = null
	if _args.has("quit-at"):
		get_tree().create_timer(float(_args["quit-at"])).timeout.connect(get_tree().quit)


func _bot_client_wait() -> void:
	for i in 60:
		await get_tree().create_timer(0.1).timeout
		var me := _players.get_node_or_null(str(Net.my_id()))
		if me:
			me.bot = true
			return


func _save_shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOT saved ", path, " players=", _players.get_child_count(), " dummy_hp=", _dummy.health.hp)
