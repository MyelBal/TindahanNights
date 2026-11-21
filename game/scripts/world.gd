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


func _ready() -> void:
	_parse_args()
	_build_environment()
	TownBuilder.new().build(self)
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
	_hud.show_menu()
	_run_test_flags()


func _process(_delta: float) -> void:
	if _in_game and not is_instance_valid(_rig.target):
		_rig.target = _players.get_node_or_null(str(Net.my_id()))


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
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48, -38, 0)
	sun.light_color = Color("ffe9cc")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)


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
	if _args.has("solo"):
		_start_solo()
	elif _args.has("host"):
		_start_host()
	elif _args.has("join"):
		_start_join(_args["join"])
	if _args.has("bot"):
		Net.connected.connect(func() -> void: _bot_client_wait())
	if _args.has("shot"):
		var at := float(_args.get("shot-at", "4"))
		get_tree().create_timer(at).timeout.connect(_save_shot.bind(_args["shot"]))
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
