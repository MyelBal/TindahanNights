extends Node3D
## Root of the game. The town is always loaded (it is the menu backdrop), so both peers
## have identical node paths before connecting. The host spawns players and bullets.
##
## Test flags (after `--` on the command line):
##   --solo | --host | --join=ADDR   start immediately
##   --bot                           local player walks and shoots by itself
##   --pause-at=S                    open the pause menu after S seconds (solo)
##   --exp-lot / --buy-lots          with --expedition: stand at a lot / buy lots automatically
##   --keep-prep --night-tp=X,Z --spawn=TYPE   night debug: keep build phase, stand at X,Z, spawn 3 of TYPE (east)
##   --tutorial=N                    open How to play at page N
##   --money=N                       start with N pesos (solo)
##   --exp-walk=M                    with --expedition: jump M meters into the forest
##   --shot=PATH --shot-at=SEC       save a screenshot (absolute path)
##   --quit-at=SEC                   quit after SEC seconds
##   --max-fps=N                     test runs: frame cap (default 60; 144 = a real screen, for net tests)
##   --night-now                     (solo) skip the day, start the night
##   --quality=N                     graphics level 0 Smooth .. 3 Ultra (test runs default to Medium)
##   --bench=S [--bench-at=S]        measure S s of frames, print a BENCH line (Bench), append to --bench-out
##   --recoil-log=S                  first person, trigger held 4 s from S; RECOIL lines (view kick, aim)
##   --fire-at=S                     trigger held 3 s from S in the current view
##   --snap-log (--skip-prep)        online test: SNAPLOG each second (snapshots seen, night counters); NETIN on the host
##   --waves-at=S --watch-store       solo night: start the waves at S; STOREWATCH lines (creatures inside the store: 0)
##   --upgrades=id:lv,..|all          store upgrade levels (StoreUpgrades) for shots
##   --place=type:lv[:br],.. --place-near=X,Z   towers on the pads nearest X,Z (night, keep-prep)
##   --fit-check                      FIT lines for controls past the window edge (with --resolution WxH)
##   --tour=DIR (--solo --fit-check)  every day screen in turn (pause pages, armory, bag, shop, help, map, the
##                                    closing screen's tabs): a shot of each in DIR and FIT lines (with --fit-check)
##   --hotbar=N (--night-now)         press hotbar key N in fight mode 4 s in
##   --dawn-at=S (--night-now)        sunrise S s in: the dawn screen (with --store-hp=N for a repair bill)
##   --ending-move=S                  a finale dawn: press Continue then Move S s in, open the store 3 s later
##   --close-at=S                     closing time S s in: the closing screen (--storebot --summary-tab=ID picks a tab)
##   --fps-at=S / --home-at=S         press T at S s / (host) leave the forest at S s
##   --down-at=S                      knock my player down at S s
##   --guns-all=LV / --fight-at=S[:GUN]  (host) own every gun / leave build mode at S s holding GUN
##   --shut-at=S1[,S2]                press G (my own window's shutter) at those seconds
##   --give-pets=a,b                  (host) those pets live in the store from 3 s
##   --frame-log                      FRAME lines every 5 s (frame ms, script ms, creatures, bullets)
##   --move-test=S (--night-now)     walk, sprint and jump in third then first person; MOVE lines (speeds, jump height)
##   --soak                           (host, --storebot --autopay) the first dawn goes to the forest, then home
##   --monkey=SEED [--fuzz]           a careless stranger clicks and presses everything (tests/qa_monkey.gd, tools/monkey.sh)
##   --ff=N                           the whole game runs N times faster
##   --shop-door=I [--shop-open-at=S]  stand at walk-in shop I's door (ShopRules) at 2 s; open it at S s

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SPAWNS := [Vector3(-2, 0, 2), Vector3(2, 0, 2)]

var _players: Node3D
var _bullets: Node3D
var _player_spawner: MultiplayerSpawner
var _rig: CameraRig
var _hud: Hud
var _dummy: TargetDummy
var _args := {}
var _in_game := false
var _env: Environment
var _quality := GraphicsQuality.HIGH
var _dof_attrs: CameraAttributes   # the camera's depth of field, kept while a level has it off
var _fps_label: Label
var _grass: GrassField
var _grass_stream: GrassStreamer
var _store: StoreInterior
var _town_parts: Array = []   # [StoreShell, its collision shapes, the lot's grass] handed to the store
var _store_ui: StoreUI
var _me: Player
var _roof: StoreRoof
var _plush: PlushCorner   # the Sungkit Machine corner (the toys, the shelf, Flan's plate)
var _roof_test_t := 0.0   # --roof: seconds of night before climbing up
var _night: NightDirector
var _feed: NetFeed
var _towers: TowerManager
var _tower_ui: TowerUI
var _build_mode := false
var _pause: PauseMenu
var _mem_stage: MemoryStage
var _mem_ui: MemoryUI
var _ch_stage: ChapterStage
var _in_memory := false
var _mem_in := MemInput.new()       # my keys in a memory scene, sent when they change
var _mem_view := MemoryView.new()   # partner: the scene run locally between the host's snapshots
var _fog := FogMap.new()            # the forest ground seen this trip (both maps draw it)
const FOG_EVERY := 0.25             # s between fog updates (a player walks under 2 m meanwhile)
var _fog_t := 0.0
var _bosses_out := 0   # bosses alive tonight (boss_arrive / boss_down): the boss theme plays while > 0
var _exp: ExpeditionWorld
var _town_portal: Portal
var _portal_cd := 0.0
var _flash: ColorRect
var _minimap: MapView
var _fullmap: MapView
var _sky_mat: ProceduralSkyMaterial
var _lamps: Array[OmniLight3D] = []
var _night_amount := 0.0
var _voxel_mat: ShaderMaterial
var _hide_strength := [0.0, 0.0]
var _see_ray: PhysicsRayQueryParameters3D   # one reusable x-ray query
var _see_t := 0.0
var _see_hidden := [false, false]   # the last x-ray result per player, kept between the 20 Hz tests
var _see_last: Array[Vector4] = []
var _see_exp_synced := false


var _boot_t := 0
var _hitch_watch := 20.0
var _hitch_prev := 0   # usec of the previous frame (the hitch log's real frame time)
var _ff := 1.0   # --ff=N: the whole game runs N times faster (QA runs)


## Harbor town's dressing over the barangay's layout (HarborDressing), on every peer, while the save's town is
## the harbor; it comes and goes with the town (a move, a loaded save, leaving to the menu).
var _harbor: HarborDressing


func _sync_town_look() -> void:
	var want := TownRules.id(GameState.s) == "harbor"
	if want == (_harbor != null):
		return
	if want:
		_harbor = HarborDressing.new()
		_harbor.build()
		add_child(_harbor)
	else:
		_harbor.queue_free()
		_harbor = null


## Startup profiling: how long each build step of the world took (BOOT lines in the log).
func _boot_mark(step: String) -> void:
	var now := Time.get_ticks_usec()
	print("BOOT %-28s %6.1f ms" % [step, (now - _boot_t) / 1000.0])
	_boot_t = now


func _ready() -> void:
	_boot_t = Time.get_ticks_usec()
	get_tree().auto_accept_quit = false
	if OS.has_feature("shipped"):
		# The Windows release is the signed Godot editor program next to the pack (release.yml), a debug build, and
		# Godot ends a debug build's window title with " (DEBUG)". Set on the DisplayServer, the name stays plain.
		DisplayServer.window_set_title.call_deferred(str(ProjectSettings.get_setting("application/config/name")))
	add_to_group("brownout_light")
	_parse_args()
	_hitch_watch = float(_args.get("hitch-watch", _hitch_watch))   # test flag: --hitch-watch=SECS logs stutters for longer
	_build_environment()
	_boot_mark("_build_environment()")
	ShaderWarmup.prebuild_models()   # built in the background from now on: no model is meshed mid-play
	ShaderWarmup.compile_shaders()   # under the startup screen, not at a night's first effect
	_boot_mark("ShaderWarmup.compile_shaders()")
	var town := TownBuilder.new()
	town.build(self)
	_boot_mark("town.build(self)")
	GameState.changed.connect(_sync_town_look)
	GameState.changed.connect(_watch_main_window)
	_bake_nav()
	_boot_mark("_bake_nav()")
	var chunk := get_node_or_null("TownChunk_0") as MeshInstance3D
	if chunk:
		_voxel_mat = chunk.mesh.surface_get_material(0)
		_voxel_mat.set_shader_parameter("rot_ok", 1.0)   # the town withers in the final boss's rot (FinalScene)
	Outskirts.tufts = not Touch.active
	if not OS.get_cmdline_user_args().has("--no-outskirts"):
		var outskirts := Outskirts.new()
		outskirts.material = _voxel_mat
		add_child(outskirts)
		_grass_stream = GrassStreamer.new()   # the town's blades on the mainland around you
		add_child(_grass_stream)
	_towers = TowerManager.new()
	add_child(_towers)
	_boot_mark("add_child(_towers)")
	var all_pads := town.pads.duplicate()
	all_pads.append_array(StoreLayout.lot_pads())   # pads on the store's lot, open while it is not built over
	var roof_from := all_pads.size()
	all_pads.append_array(StoreLayout.roof_pads())   # and on a grown store's roof, from tier 3
	_towers.setup(all_pads, town.pads.size(), roof_from)
	if multiplayer.is_server():   # the town was re-laid out since this save: towers follow their spot, not their pad index
		TowerRules.relayout(GameState.s)
	_build_lane_arrows()
	_build_caves()
	_tower_ui = TowerUI.new()
	_tower_ui.manager = _towers
	add_child(_tower_ui)
	_towers.selection_changed.connect(_tower_ui.show_for)
	_grass = GrassField.new()
	_grass.name = "Grass"
	add_child(_grass)
	_boot_mark("add_child(_grass)")
	_grass.setup(town.grass_points, town.grass_colors, 3)
	var lot_grass := GrassField.new()
	lot_grass.name = "LotGrass"
	add_child(lot_grass)
	lot_grass.setup(town.lot_grass_points, town.lot_grass_colors, 3)
	_town_parts = [town.store_shell, town.store_shapes, lot_grass]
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
	_feed = NetFeed.new()
	_feed.name = "NetFeed"   # the same path on both machines: its tick is an RPC
	_feed.players = _players
	add_child(_feed)
	_night = NightDirector.new()
	_night.name = "NightDirector"
	add_child(_night)
	_boot_mark("add_child(_night)")
	_night.setup(self)
	_night.towers = _towers
	_feel = ActionFeel.new()
	_feel.name = "ActionFeel"
	add_child(_feel)
	_build_lamps()
	_boot_mark("_build_lamps()")
	_exp = ExpeditionWorld.new()
	add_child(_exp)
	_boot_mark("add_child(_exp)")
	_town_portal = Portal.new()
	_town_portal.label = "EXPEDITION"
	_town_portal.position = Vector3(8.0, 0, 8.5)
	_town_portal.rotation.y = PI
	add_child(_town_portal)
	var fl := CanvasLayer.new()
	fl.layer = 30
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(_flash)
	add_child(fl)
	_mem_stage = MemoryStage.new()
	add_child(_mem_stage)
	_boot_mark("add_child(_mem_stage)")
	_ch_stage = ChapterStage.new()
	add_child(_ch_stage)
	_mem_ui = MemoryUI.new()
	_mem_ui.data = GameState.mem_data
	add_child(_mem_ui)
	_store = StoreInterior.new()
	add_child(_store)
	_roof = StoreRoof.new()
	add_child(_roof)
	_plush = PlushCorner.new()
	_plush.world = self
	add_child(_plush)
	_store.pet_fetched.connect(_on_pet_fetched)
	_store.set_town_parts(_town_parts[0], _town_parts[1], _town_parts[2])
	_store.layout_changed.connect(func() -> void:
		if get_node_or_null("Blockers"):
			_bake_nav()
		# The building changed around me in store hours (a joining client learns the tier after it placed
		# itself; a new tier bought at closing): stand at my window again, not inside the new shelving.
		if is_instance_valid(_me) and not _in_memory and str(GameState.s.phase) in ["day", "summary"]:
			_apply_phase.call_deferred(true))
	if StoreNav.active():   # a saved grown store was built before this hookup: bake it in
		_bake_nav()
	_boot_mark("add_child(_store)")
	_store_ui = StoreUI.new()
	_store_ui.name = "StoreUI"
	add_child(_store_ui)
	_boot_mark("add_child(_store_ui)")
	var moved := int(GameState.s.get("relayout_refund", 0))
	if moved > 0:
		_store_ui.toast("The barangay was re-laid out: towers that lost their spot were packed up, ₱%d back." % moved, StoreUI.GOLD)
		GameState.s.erase("relayout_refund")
	var subs := Subtitles.new()
	subs.name = "Subtitles"
	_store_ui.add_child(subs)
	var blink_layer := CanvasLayer.new()  # above every HUD (minimap included): shut eyes cover all
	blink_layer.layer = 100
	add_child(blink_layer)
	var blink := EyeBlink.new()
	blink.name = "EyeBlink"
	blink_layer.add_child(blink)
	_store_ui.mode_pressed.connect(func() -> void: set_build_mode(not _build_mode))
	_store_ui.combat.slot_pressed.connect(_hotbar_slot)
	# Read the modal state now, not the signal's flag: closing one modal can open the next inside the same
	# emit (the dawn closing into the summary), and the stale "closed" would arrive last and win.
	_store_ui.modal_changed.connect(func(_open: bool) -> void:
		if is_instance_valid(_me):
			_me.set_locked(_store_ui.has_modal())
		# Full-screen panels (summary, dawn, pet, armory) own the screen; on a PC payments leave the minimap be. On
		# a phone every panel nearly fills the screen and the minimap (a layer above) covered the payment's
		# prices (user 2026-12-03), so any panel hides it there.
		if _minimap:
			_minimap.visible = _minimap_wanted()
		_refresh_cursor.call_deferred())
	GameState.event.connect(_on_game_event)
	add_child(DayHud.new())
	add_child(BlessDirector.new())   # the night's charm cards (host deals); named in its own _ready so rpc paths match
	add_child(BlessHud.new())
	_dummy = TargetDummy.new()
	_dummy.name = "Dummy"
	_dummy.position = Vector3(8, 0, 7.5)   # across the road: the store front stays clear
	add_child(_dummy)
	_rig = CameraRig.new()
	_rig.name = "CameraRig"
	add_child(_rig)
	_hud = Hud.new()
	add_child(_hud)
	_tutorial = TutorialUI.new()
	add_child(_tutorial)
	_hud.tutorial_pressed.connect(_open_tutorial)
	_story = StoryDirector.new()
	_story.world = self
	add_child(_story)
	for extra in ["res://scripts/story/neighbour_watch.gd", "res://scripts/story/keepsake_shelf.gd"]:
		if ResourceLoader.exists(extra):
			var part: Node = (load(extra) as GDScript).new()
			part.set("world", self)
			add_child(part)
	_hud.solo_pressed.connect(_first_time.bind(_start_solo_from_menu))
	_hud.siege_pressed.connect(_first_time.bind(_start_siege_from_menu))
	_hud.host_pressed.connect(_first_time.bind(_open_host_setup.bind(false)))
	_hud.continue_solo_pressed.connect(_start_solo_from_menu.bind(true))
	_hud.continue_host_pressed.connect(_open_host_setup.bind(true))
	_hud.dev_pressed.connect(_open_dev_title)
	if _args.has("dev-title"):   # test: the title's command center
		get_tree().create_timer(float(_args["dev-title"])).timeout.connect(_open_dev_title)
	_hud.join_pressed.connect(func(_addr: String) -> void: _first_time(_open_join_setup))
	_hud.leave_pressed.connect(_leave.bind(""))
	_pause = PauseMenu.new()
	add_child(_pause)
	_pause.quit_to_menu.connect(_leave.bind(""))
	_pause.tutorial_pressed.connect(_open_tutorial)
	_pause.resume.connect(_refresh_cursor)
	_tutorial.closed.connect(_refresh_cursor)
	_hud.pause_pressed.connect(func() -> void:
		if _dev_open():
			_dev_game.toggle()
		elif not _pause.is_open() and not _tutorial.visible:
			_pause.open()
			_refresh_cursor())
	var map_layer := CanvasLayer.new()
	map_layer.layer = 6
	add_child(map_layer)
	_minimap = MapView.new()
	_minimap.world = self
	_minimap.fog = _fog
	var touch := get_node_or_null("/root/Touch")
	if touch != null and touch.active:
		# A phone: the top-left corner (tap it for the big map), small; the bottom right is the fire button's.
		_minimap.size = Vector2(CombatHud.TOUCH_MAP, CombatHud.TOUCH_MAP)
		_minimap.radius_px = CombatHud.TOUCH_MAP * 0.5 - 12.0   # (its frame and N marker sit outside the disc)
		_place_phone_map()
		touch.changed.connect(_place_phone_map)   # (a method: Godot drops it when this world is freed)
	else:
		_minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_minimap.size = Vector2(230, 230)
		_minimap.position = Vector2(-250, -250)
	_minimap.visible = false
	map_layer.add_child(_minimap)
	_fullmap = MapView.new()
	_fullmap.world = self
	_fullmap.fog = _fog
	_fullmap.mode = "full"
	_fullmap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fullmap.visible = false
	map_layer.add_child(_fullmap)
	_minimap.clicked.connect(_toggle_full_map)
	_fullmap.clicked.connect(_toggle_full_map)
	Net.peer_joined.connect(_on_peer_joined)
	Net.peer_left.connect(_on_peer_left)
	Net.connected.connect(_on_connected)
	Net.connection_failed.connect(func(reason: String) -> void:
		if _reconnect_try > 0:
			_reconnect_later()
		elif _join_setup:   # still on the join screen: say why there, the player can fix the address
			_end_loading()
			_join_setup.visible = true
			_join_setup.failed(reason)
			_hud.set_menu_status(reason)
		else:
			_leave(reason))
	Net.server_closed.connect(_on_server_closed)
	Net.away.came_back.connect(_on_host_back)   # methods: they disconnect themselves when the world reloads
	Net.away.gave_up.connect(_on_host_gone_quiet)
	Net.away.leave_pressed.connect(_leave.bind(""))
	Net.online_changed.connect(_on_online_changed)   # a method: it disconnects itself when the world reloads
	var fps_layer := CanvasLayer.new()
	fps_layer.layer = 5
	_fps_label = Label.new()
	_fps_label.position = Vector2(24, 860)
	_fps_label.add_theme_color_override("font_color", Color("fff4d6"))
	_fps_label.visible = _args.has("fps")
	fps_layer.add_child(_fps_label)
	add_child(fps_layer)
	var lvl := int(get_tree().root.get_node("Game").quality)
	if _args.has("quality"):
		lvl = int(_args["quality"])
	elif _args.has("low"):
		lvl = GraphicsQuality.SMOOTH
	set_quality(lvl)
	if _args.has("fullmap"):
		get_tree().create_timer(float(_args.get("shot-at", "4")) - 0.5).timeout.connect(_toggle_full_map)
	_hud.show_menu()
	Snd.music(self, "title")
	var testing := false
	for k in ["solo", "siege", "host", "join", "shot", "storebot"]:
		testing = testing or _args.has(k)
	if Game.has_meta("left"):   # back from a game (_leave): the menu with what happened, and no autostart flags
		_hud.show_menu(str(Game.get_meta("left")))
		for k in ["solo", "siege", "host", "join", "final-boss", "night-now", "expedition", "memory", "ending-move"]:
			_args.erase(k)
	elif not testing or _args.has("intro"):
		_hud.play_intro(_rig)
	_run_test_flags()


## The phone's small map: top left, or top right for a left-handed player.
func _place_phone_map() -> void:
	var safe := Touch.safe_rect()
	_minimap.position = Touch.hand_rect(Rect2(safe.position + Vector2(12, 10), _minimap.size)).position


func _process(_delta: float) -> void:
	ModelTemplates.tick()
	_update_loading()
	_predawn()
	if _hitch_watch > 0.0:  # first 20 s: log frames slower than 50 ms (stutters)
		_hitch_watch -= _delta
		var now := Time.get_ticks_usec()
		var real := (now - _hitch_prev) / 1000.0 if _hitch_prev > 0 else 0.0   # not _delta: delta smoothing hid half of a stall
		_hitch_prev = now
		if real > 50.0:
			print("HITCH %.0f ms at %.1f s phase=%s %s" % [real, now / 1000000.0, GameState.s.get("phase", ""), "loading" if _loading != null else ("in game" if _in_game else "title")])
	_update_lane_arrows()
	_update_house_labels()
	_update_shop_signs()
	_shop_frame()
	_update_fog(_delta)
	_town_mist_step(_delta)
	_log_shots(_delta)
	_sync_pets(_delta)
	# Safety net: anyone who slips under the ground (a chunk not built yet, a gap) lands back on top.
	if is_instance_valid(_me) and GameState.s.get("phase", "") != "expedition":
		var p := _me.global_position
		if TerrainRules.outside(p.x, p.z) > 0.0 and p.y < TerrainRules.height(p.x, p.z) - 1.0 or p.y < -6.0:
			_me.teleport(Vector3(p.x, TerrainRules.height(p.x, p.z) + 0.5, p.z))
	_update_holo()
	_update_partner_ghosts()
	_roof_test(_delta)
	_final_test(_delta)
	if _in_game and not is_instance_valid(_me):
		_me = _players.get_node_or_null(str(Net.my_id())) as Player
		_roof.me = _me
		if _me:
			_rig.target = _me
			_me.hovered_changed.connect(_store_ui.set_hover)
			_me.lock_cleared.connect(func() -> void: _store_ui.toast("Lock off: all clear.", Color("7df9ff")))
			_store_ui.my_id = Net.my_id()
			_store_ui.player = _me
			_apply_phase(true)
			var me := _me
			# Shown to the others a moment after being placed, so they never see the spawn point first.
			get_tree().create_timer(0.3).timeout.connect(func() -> void:
				if is_instance_valid(me):
					me.arrived = true)
			if _args.has("tp"):
				var xz: PackedStringArray = _args["tp"].split(",")
				_after_terrain(func() -> void:
					_me.teleport(Vector3(float(xz[0]), TerrainRules.height(float(xz[0]), float(xz[1])) + 0.2, float(xz[1]))))
			if _args.has("look-yaw"):
				_me._look_yaw = deg_to_rad(float(_args["look-yaw"]))
				_me._look_pitch = deg_to_rad(float(_args.get("look-pitch", "-8")))
			if _args.has("open-fridge"):
				_store.toggle_fridge()
	var pp := PackedVector3Array()
	for p: Node3D in _players.get_children():
		if p.is_inside_tree() and not p.is_queued_for_deletion():
			pp.append(p.get_global_transform_interpolated().origin)
	_grass.set_player_positions(pp)
	# 2x speed for the fight (s.night.speed, any peer can toggle; everyone follows); normal otherwise.
	var n: Dictionary = GameState.s.get("night", {})
	var ts := 1.0   # 2x speed no longer scales time: only the waves, the night clock and the creatures speed up (WaveDirector.pace)
	if is_instance_valid(_feel):   # hit-stop and the last kill's slow motion, only when nobody else is connected
		ts *= _feel.time_scale(_delta / maxf(Engine.time_scale, 0.01))
	ts *= _ff
	if Engine.time_scale != ts:
		Engine.time_scale = ts
	if _grass_stream and is_instance_valid(_me):
		_grass_stream.update(PackedVector3Array([_me.global_position]))
	_update_see_through(pp)
	if _in_memory:
		_memory_frame(_delta)
	_portal_frame(_delta)
	if _args.has("storebot") and _in_game:
		_storebot(_delta)
	if _fps_label.visible:
		_fps_label.text = "%d fps  [%s]" % [Engine.get_frames_per_second(), GraphicsQuality.NAMES[_quality]]


var _fps_on := false
var _fps_combat := false   # optional first person at night and in the forest (key T)
var _blend_cam: Camera3D


## Road lamps: dark by day, warm pools of light at night.
func _build_lamps() -> void:
	for x in [-22.5, -16.0, -9.0, -4.4, 4.5, 11.0, 17.5, 22.0]:   # -4.4: clear of the walk up to the store front; the ends light the road out to the 26 m edge
		var post := Node3D.new()
		post.position = Vector3(x, 0, 5.4 + 1.5 * sin(x * 0.16))
		add_child(post)
		var pole := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.12, 3.0, 0.12)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("3a3f4b")
		pm.material = mat
		pole.mesh = pm
		pole.position = Vector3(0, 1.5, 0)
		post.add_child(pole)
		var head := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.36, 0.18, 0.36)
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color("ffe1a8")
		hmat.emission_enabled = true
		hmat.emission = Color("ffcf7a")
		hmat.emission_energy_multiplier = 0.0
		hm.material = hmat
		head.mesh = hm
		head.position = Vector3(0, 3.0, 0)
		post.add_child(head)
		var light := OmniLight3D.new()
		light.position = Vector3(0, 2.8, 0)
		light.light_color = Color("ffc36e")
		light.omni_range = 7.5
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.set_meta("bulb", hmat)
		post.add_child(light)
		_lamps.append(light)


## Tween between day (0) and night (1): moonlight, deep-blue sky, cooler haze, lamps on.
func _set_night(on: bool, sec := 2.5) -> void:
	var tw := create_tween()
	tw.tween_method(_apply_night, _night_amount, 1.0 if on else 0.0, sec)


## The last PREDAWN_SEC of an ordinary night: the sky warms and lightens toward the sunrise (every peer, from
## the synced clock); at dawn it comes up over SUNRISE_SEC instead of switching. A finale (it ends when its
## boss falls) and the arcade have no sunrise.
const PREDAWN_SEC := 40.0
const PREDAWN_NIGHT := 0.55
const SUNRISE_SEC := 4.5
var _dawn_glow := 0.0


func _predawn() -> void:
	var s: Dictionary = GameState.s
	if str(s.get("phase", "")) != "night" or _in_memory or SiegeRules.on(s) or CampaignRules.night_kind(s) == "finale":
		return
	var nn: Dictionary = s.get("night", {}) if s.get("night") is Dictionary else {}
	if int(nn.get("prep", 0)) > 0 or not nn.has("left"):
		return
	var k := 1.0 - clampf(float(nn.left) / PREDAWN_SEC, 0.0, 1.0)   # 0 with 40 s to go, 1 at sunrise
	if absf(k - _dawn_glow) < 0.01:
		return
	_dawn_glow = k
	_apply_night(lerpf(1.0, PREDAWN_NIGHT, k))


func _apply_night(t: float) -> void:
	_night_amount = t
	var sun := get_node("Sun") as DirectionalLight3D
	sun.light_energy = lerpf(1.6, 0.7, t)
	sun.shadow_opacity = lerpf(1.0, 0.55, t)
	sun.light_color = Color("ffe4c2").lerp(Color("a9bcff"), t)
	sun.rotation_degrees = Vector3(lerpf(-46.0, -62.0, t), lerpf(-38.0, 150.0, t), 0)
	(get_node("SkyFill") as DirectionalLight3D).light_energy = lerpf(0.18, 0.05, t)
	_env.ambient_light_energy = lerpf(0.55, 0.42, t)
	_env.volumetric_fog_albedo = Color("ffe8cf").lerp(Color("6f78b8"), t)
	_env.volumetric_fog_density = lerpf(0.006, 0.014, t)
	_env.glow_intensity = lerpf(0.55, 0.95, t)
	_sky_mat.sky_top_color = Color("6fa4d8").lerp(Color("0b1026"), t)
	_sky_mat.sky_horizon_color = Color("f2d7b6").lerp(Color("2a2347"), t)
	_sky_mat.ground_horizon_color = Color("d9b99a").lerp(Color("1d1a30"), t)
	if _dawn_glow > 0.0:   # first light: a warm horizon that fades with the night itself
		var g := _dawn_glow * t
		_sky_mat.sky_horizon_color = _sky_mat.sky_horizon_color.lerp(Color("ff9e6e"), g * 0.75)
		_sky_mat.sky_top_color = _sky_mat.sky_top_color.lerp(Color("5b5a9e"), g * 0.5)
		sun.light_color = sun.light_color.lerp(Color("ffb27f"), g * 0.8)
		_env.volumetric_fog_albedo = _env.volumetric_fog_albedo.lerp(Color("ffb48a"), g * 0.6)
	for l in _lamps:
		l.light_energy = 1.8 * t
		(l.get_meta("bulb") as StandardMaterial3D).emission_energy_multiplier = 4.0 * t
	BrownoutLook.apply(_env, _sky_mat, sun, get_node("SkyFill") as DirectionalLight3D, _brownout)


var _brownout := 0.0


## 0 = power on, 1 = the brownout's dim. EventBanner drives it (it follows s.event on both screens). The look is
## written again first, so the dim never stacks on itself.
func set_brownout(k: float) -> void:
	if k <= 0.0 and _brownout <= 0.0:
		return
	_brownout = k
	if _dusk_amount > 0.0:
		_apply_dusk(_dusk_amount)
	else:
		_apply_night(_night_amount)


var _dusk_amount := 0.0
var _nm_base := {}   # the night look under the nightmare (taken when it starts, put back when it ends)


## The final boss's nightmare (0 = the ordinary night, 1 = a blood-red sky, red fog, a red moon, washed-out
## colors). FinalScene drives it: up when he raises his arms, down as the rot heals.
func nightmare(k: float) -> void:
	var sun := get_node("Sun") as DirectionalLight3D
	if _nm_base.is_empty():
		if k <= 0.0:
			return
		_nm_base = {"top": _sky_mat.sky_top_color, "hor": _sky_mat.sky_horizon_color, "gnd": _sky_mat.ground_horizon_color,
			"fog": _env.volumetric_fog_albedo, "dens": _env.volumetric_fog_density, "sun": sun.light_color, "sat": _env.adjustment_saturation,
			"amb": _env.ambient_light_energy, "amb_color": _env.ambient_light_color, "amb_sky": _env.ambient_light_sky_contribution,
			"sun_e": sun.light_energy}
	var b := _nm_base
	_sky_mat.sky_top_color = (b.top as Color).lerp(Color("1c0204"), k)
	_sky_mat.sky_horizon_color = (b.hor as Color).lerp(Color("7a0e0a"), k)
	_sky_mat.ground_horizon_color = (b.gnd as Color).lerp(Color("2a0505"), k)
	_env.volumetric_fog_albedo = (b.fog as Color).lerp(Color("8a1410"), k)
	_env.volumetric_fog_density = lerpf(float(b.dens), 0.022, k)
	sun.light_color = (b.sun as Color).lerp(Color("d0604c"), k)
	_env.adjustment_saturation = lerpf(float(b.sat), 0.62, k)
	# A floor of light that does not come from the sky: a blood-black sky lights nothing, and on a phone
	# outdoors the creatures and the path were lost.
	_env.ambient_light_sky_contribution = lerpf(float(b.amb_sky), 0.25, k)
	_env.ambient_light_color = (b.amb_color as Color).lerp(Color("c25a55"), k)
	_env.ambient_light_energy = lerpf(float(b.amb), 0.62, k)
	sun.light_energy = lerpf(float(b.sun_e), 0.9, k)
	if k <= 0.0:
		_nm_base.clear()
var _feel: ActionFeel   # streaks, banners and the other answers of a fight


## The forest at dusk (0 = day, 1 = sunset): a low orange sun, long shadows, a pink-and-purple sky, warm haze.
## Back to the day look at 0 (going home resets it).
func _apply_dusk(k: float) -> void:
	_dusk_amount = k
	var sun := get_node("Sun") as DirectionalLight3D
	sun.light_energy = lerpf(1.6, 0.75, k)
	sun.light_color = Color("ffe4c2").lerp(Color("ff8a4a"), k)
	sun.rotation_degrees = Vector3(lerpf(-46.0, -14.0, k), lerpf(-38.0, -80.0, k), 0)
	(get_node("SkyFill") as DirectionalLight3D).light_energy = lerpf(0.18, 0.08, k)
	_env.ambient_light_energy = lerpf(0.55, 0.32, k)
	_env.volumetric_fog_albedo = Color("ffe8cf").lerp(Color("ff9a6a"), k)
	_env.volumetric_fog_density = lerpf(0.006, 0.016, k)
	_sky_mat.sky_top_color = Color("6fa4d8").lerp(Color("3a2a6a"), k)
	_sky_mat.sky_horizon_color = Color("f2d7b6").lerp(Color("ff7a5a"), k)
	_sky_mat.ground_horizon_color = Color("d9b99a").lerp(Color("6a3a4a"), k)
	BrownoutLook.apply(_env, _sky_mat, sun, get_node("SkyFill") as DirectionalLight3D, _brownout)


func _memory_frame(delta: float) -> void:
	var host_m: Dictionary = GameState.s.get("memory", {})
	var later := int(host_m.get("chapter", 1)) >= 2
	var cdata := GameState.chapter_data() if later else {}
	var role := _my_mem_role(host_m)
	_mem_ui.role = role
	var partner := not GameState.is_host()
	# A press carries the scene time and part I am looking at, so the host judges it where I saw it.
	var seen: Dictionary = _mem_view.m if partner and not _mem_view.m.is_empty() else host_m
	if not _args.has("autopay"):
		var keys := {
			"w": Input.is_action_pressed("move_up"), "a": Input.is_action_pressed("move_left"),
			"d": Input.is_action_pressed("move_right"), "f": Input.is_action_pressed("interact"),
			"q": Input.is_action_pressed("cam_left"), "e": Input.is_action_pressed("cam_right"),
		}
		if Touch.active or _args.has("mem-bot"):
			# A phone plays its part by itself, from what this screen shows (MemPilot). Its only control left is the
			# capsule's Go on button, which holds USE.
			var go_on: bool = keys.f
			keys = MemPilot.keys(role, seen, cdata, multiplayer.get_peers().is_empty())
			keys.f = bool(keys.f) or go_on
		var pkt := _mem_in.update(keys, [] if later else ["q", "e"], float(seen.get("t", 0.0)), MemInput.step_key(seen))
		if not pkt.is_empty():
			GameState.send_mem_input(role, pkt.held, pkt.taps)
	var m := host_m
	if partner and not host_m.is_empty():
		var other := "him" if role == "her" else "her"
		var shown: Dictionary = host_m.get("held", {})
		var inputs := {other: shown.get(other, {})}
		inputs[role] = shown.get(role, {}) if _args.has("autopay") else MemInput.merge(_mem_in.held, _mem_in.taps, MemInput.step_key(seen))
		var ahead := Net.link.srtt * 0.5   # the one-way delay: how old the host's snapshot is when it lands
		var rules := func(mem: Dictionary, dt: float, inp: Dictionary) -> void:
			if later:
				ChapterRules.tick({"memory": mem}, dt, inp, cdata)
			else:
				MemoryRules.tick({"memory": mem, "money": 0}, dt, inp, GameState.mem_data)
		m = _mem_view.frame(host_m, delta, inputs, ahead, rules)
		if _mem_view.hit and role == "her" and not _args.has("autopay"):
			Snd.play(self, "coin", null, -8.0)   # my own beat sounds now, not a round trip later
			if _args.has("log"):
				print("MEMHIT local pen=%d t=%.2f" % [int(_mem_view.m.get("pen", 0)), float(_mem_view.m.get("t", 0.0))])
	if later:
		if not _args.has("nopose"):
			_ch_stage.pose(m, cdata, delta)
		if not _args.has("noui"):
			_mem_ui.show_chapter(m, cdata)
			_mem_ui.phone_prompt()
		_capsule_overlay(str(ChapterRules.beat(cdata, m).get("kind", "")) == "capsule")
		if _cap_layer != null:
			(_cap_layer.get_child(0) as CapsuleView).waiting = ChapterRules.waits_for_partner(m, role)
	else:
		if not _args.has("nopose"):
			_mem_stage.pose(m, delta)
		if not _args.has("noui"):
			_mem_ui.show_state(m)
			_mem_ui.phone_prompt()


## My part in the scene: the one the host gave me (a clash moves the second player), else the look I picked.
func _my_mem_role(m: Dictionary) -> String:
	var who: Dictionary = m.get("who", {})
	for r in who:
		if int(who[r]) == multiplayer.get_unique_id():
			return str(r)
	return str(get_tree().root.get_node("Game").my_look)


## Portals: the town portal glows at dawn (walk in = expedition); inside, chests and the HOME portal.
func _portal_frame(delta: float) -> void:
	var phase: String = GameState.s.phase
	_town_portal.active = phase == "dawn"
	_portal_cd -= delta
	if not is_instance_valid(_me) or _portal_cd > 0.0:
		return
	var pos := _me.global_position
	if phase == "dawn" and pos.distance_to(_town_portal.global_position) < 1.3:
		_portal_cd = 2.0
		GameState.request("expedition")
	elif phase == "expedition":
		if _args.has("exp-run"):  # test flag: keep walking outward (m/s) to soak-test chunk streaming
			var dir := Vector3(0.6, 0, -0.8)
			var np := pos + dir * float(_args["exp-run"]) * delta
			_me.global_position = np
			_me.velocity = Vector3.ZERO
			pos = np
		if _args.has("exp-soak"):
			_soak_tick(delta, pos)
		_ambush_tick(delta, pos)
		var dk := ExpeditionRules.dusk(float(GameState.s.get("expedition", {}).get("t", 0.0)))
		if absf(dk - _dusk_amount) > 0.01:   # the forest light turns orange, then dim, toward sunset
			_apply_dusk(dk)
		_exp.stream(pos)
		_exp.sync_opened(GameState.s.expedition.opened)
		var branches := BranchRules.list(GameState.s)
		_exp.sync_branches(branches)
		var lost := PetRules.lost(GameState.s)
		_exp.sync_strays(lost)
		var stray := _exp.stray_near(pos)
		var warp := _exp.warp_near(pos)
		var lot := _exp.lot_near(pos)
		var br := _exp.branch_near(pos, branches)
		var mo := _exp.moment_near(pos)
		var hk := "stray" if stray != "" else ("warp" if warp != "" else ("lot" if not lot.is_empty() else ("branch" if br != "" else str(mo.get("kind", "")))))
		var hid: String = stray if stray != "" else (warp if warp != "" else lot.get("id", br if br != "" else str(mo.get("id", ""))))
		if hk != _exp_hover_kind or hid != _exp_hover_id:
			_exp_hover_kind = hk
			_exp_hover_id = hid
			_store_ui.set_hover(hk, hid)
		if pos.distance_to(_exp.home_portal.global_position) < 1.3:
			_portal_cd = 2.0
			GameState.request("go_home")
		elif stray != "" and (Input.is_action_just_pressed("interact") or _args.has("auto-rescue")):
			GameState.request("rescue", [stray])
		elif warp != "" and _portal_cd <= 0.0 and (Input.is_action_just_pressed("interact") or _args.has("auto-warp")):
			var nx := BranchRules.warp_next(branches, warp)   # hop along the branch network (each player for themself)
			_portal_cd = 1.5
			_teleport_fx(_exp.position + (nx.pos as Vector3) + Vector3(0, 0.2, 0))
			if _args.has("log"):
				print("WARP %s -> %s" % [warp, nx.id])
		elif Input.is_action_just_pressed("interact") or _args.has("buy-lots") or (_auto_moment() and not mo.is_empty()):
			var k := _exp.chest_near(pos, GameState.s.expedition.opened)
			if k.x != 9999:
				GameState.request("chest", [k.x, k.y])
			elif not lot.is_empty():
				GameState.request("buy_lot", [lot.cx, lot.cz])
				_portal_cd = 1.0
			elif br != "" and Input.is_action_just_pressed("interact"):
				GameState.request("branch_up", [br, int(BranchRules.find(GameState.s, br).get("level", 0))])
				_portal_cd = 0.5
			elif not mo.is_empty():   # F at a picnic blanket, a carved tree or a shrine
				_portal_cd = 1.0
				match str(mo.kind):
					"picnic":
						GameState.request("picnic", [mo.id])
					"shrine":
						GameState.request("wish")
					"carving":
						_store_ui.toast(ForestMoments.carving(int(GameState.s.expedition.seed), int(mo.cx), int(mo.cz)), Color("ffc4d6"))
						if is_instance_valid(_me):
							_me._float_heart(_me.global_position + Vector3(0, 2.0, 0))


## Test flags: upgrade the tower on `pad` from the level it has now.
func _test_upgrade(pad: int, branch: String) -> void:
	GameState.request("upgrade", [pad, branch, int(GameState.s.towers.get(str(pad), {}).get("level", 0))])


## Test flag --purify-test=LV (host): build the purifiers and two turrets close together, then every 8 s cast
## Gaze (stun) and Blight in turn on them, so the statuses, the purify and its cooldown icon can be watched.
func _purify_test(lv: int) -> void:
	var s := GameState.s
	s.money = 99999
	if not s.has("tower_owned"):
		s["tower_owned"] = []
	for t in ["kampana", "parol", "turret"]:
		if not s.tower_owned.has(t):
			s.tower_owned.append(t)
	var order: Array = range(_towers.pads.size())
	var near := Vector3(-6, 0, 13)
	order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(near) < (_towers.pads[y] as Vector3).distance_to(near))
	var centre: Vector3 = _towers.pads[order[0]]   # the Parol's pad; the others as close to it as pads allow
	order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(centre) < (_towers.pads[y] as Vector3).distance_to(centre))
	var kinds := ["parol", "turret", "kampana", "turret"]
	var built: Array = []
	for i in kinds.size():
		GameState.request("build", [order[i], kinds[i]])
		for k in lv - 1:
			_test_upgrade(order[i], "a")
		built.append(_towers.pads[order[i]])
	var mid := Vector3.ZERO
	for p in built:
		mid += p
	mid /= float(built.size())
	if is_instance_valid(_me):   # stand beside them so the camera frames them
		_me.bot = false
		_me.teleport(mid + Vector3(3.5, 0.3, 4.5))
	GameState.request("skip_prep")
	var n := [0]
	var cast := func() -> void:
		var skill := "gaze" if n[0] % 2 == 0 else "blight"
		n[0] += 1
		var hit: Array = _towers.afflict_around(skill, mid)
		if _args.has("log"):
			print("PURIFY-TEST %s on %s" % [skill, hit])
	var timer := Timer.new()
	timer.wait_time = 8.0
	timer.timeout.connect(cast)
	add_child(timer)
	timer.start()
	get_tree().create_timer(2.0).timeout.connect(cast)


var _final_test_t := 0.0
var _final_scene: FinalScene


## Test flag --final-boss (host): make tonight the finale, skip the build phase and the waves, and summon the
## final boss 2.5 s into the night (every peer then plays his entrance).
func _final_test(delta: float) -> void:
	if not _args.has("final-boss") or _final_test_t < 0.0 or not multiplayer.is_server() or str(GameState.s.phase) != "night":
		return
	_final_test_t += delta
	if _final_test_t >= 1.0 and CampaignRules.act(GameState.s) != CampaignRules.FINALE:
		CampaignRules.data(GameState.s)["act"] = CampaignRules.FINALE
		GameState.request("skip_prep")
	if _final_test_t >= 2.5:
		_final_test_t = -1.0
		_night.debug_summon()
		if _args.has("log"):
			print("FINAL summoned: ", GameState.s.night.get("final", {}))
		if _args.has("final-kill"):   # --final-kill=T: T s after the summon, a blow that fells him
			get_tree().create_timer(float(_args["final-kill"])).timeout.connect(func() -> void:
				var b: Node3D = _night._final
				if is_instance_valid(b):
					b.apply_hit(100000000, 0, b.global_position))


## Test flag --roof: 1.5 s into the night, climb the store's ladder and stand on the roof (bot off); --roof=foot
## stands at its foot.
func _roof_test(delta: float) -> void:
	if not _args.has("roof") or _roof_test_t < 0.0 or not is_instance_valid(_me) or str(GameState.s.phase) != "night":
		return
	_roof_test_t += delta
	if _roof_test_t >= 1.5:
		_roof_test_t = -1.0
		_me.bot = false
		if str(_args["roof"]) == "foot":   # --roof=foot: stand at the ladder's foot instead
			_me.teleport(StoreRoof.climb_to("down", _roof.tier))
		else:
			_roof.climb("up")
		if not _args.has("keep-prep") and int(GameState.s.get("night", {}).get("prep", 1)) > 0:
			GameState.request("skip_prep")   # into the fight
		if _args.has("log"):
			print("ROOF up at ", _me.global_position, " on_roof=", StoreRoof.on_roof(_me.global_position, _roof.tier))


## A shooting star across the sky above `at` (a wish at a shrine; 11:11 at the store).
func _shooting_star(at: Vector3) -> void:
	var star := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 2.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff6c8")
	mat.emission_enabled = true
	mat.emission = Color("fff1a8")
	mat.emission_energy_multiplier = 4.0
	bm.material = mat
	star.mesh = bm
	add_child(star)
	var a := at + Vector3(-16, 16, -18)
	var b := at + Vector3(14, 10, -20)
	star.global_position = a
	star.look_at_from_position(a, b)
	var tw := star.create_tween()
	tw.tween_property(star, "global_position", b, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 1.3).set_delay(0.6)
	tw.tween_callback(star.queue_free)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


## Test flag --auto-moment[=S]: press F at a forest moment (from S seconds of run time).
func _auto_moment() -> bool:
	if not _args.has("auto-moment"):
		return false
	var v := str(_args["auto-moment"])
	return not v.is_valid_float() or Time.get_ticks_msec() / 1000.0 >= float(v)


var _ambush_t := 15.0
var _exp_hover_kind := ""
var _exp_hover_id := ""


var _lane_arrows := {}  # lane -> Node3D
var _holo: Node3D
var _holo_type := ""
var _holo_pad := -1
var _holo_armed := -1   # touch: the pad the first tap showed the tower on (a second tap there builds)
var _holo_mat: StandardMaterial3D
var _fps_before_build := false  # build mode stepped out of first person: go back to it when building ends


## Hotbar slot (click or 1-5): a tower to place in build mode (five), otherwise a gun (four).
func _hotbar_slot(i: int) -> void:
	var lo := TowerRules.loadout(GameState.s, GameState.my_seat())
	if i < 0 or i >= (lo.size() if _build_mode else GunRules.ORDER.size()):
		return
	if _build_mode:
		var t: String = lo[i]
		_set_holo("" if _holo_type == t else t)
	elif is_instance_valid(_me):
		var g: String = GunRules.ORDER[i]
		var tag := GunRules.lock_tag(GameState.s, g)
		if tag != "":   # not owned yet: say where it is sold instead of a dead key
			var nm: String = GunRules.GUNS[g].name
			if tag == "Blueprint":
				_store_ui.toast("%s: find its blueprint in an expedition chest first." % nm, Color("fff4d6"))
			else:
				var need: String = GunRules.NEEDS.get(g, "")
				_store_ui.toast("%s: %s (armory, Character)." % [nm,
					("buy the %s first" % GunRules.GUNS[need].name) if tag.begins_with("Needs") else "sold for " + tag], Color("fff4d6"))
			return
		_me.switch_gun(g)


## The phone's Pause button: the pause menu at once, whatever is open (Esc would first end build mode or close
## a panel; the Back gesture still does that).
func open_pause() -> void:
	if _in_game and not _pause.is_open() and not _tutorial.visible:
		_pause.open()
		_refresh_cursor()


## The phone's gun wheel picked slot `i` (0-4): as the hotbar's slot (a locked gun says where it is sold).
func pick_gun(i: int) -> void:
	if not _build_mode:
		_hotbar_slot(i)


## --fit-check: report each visible control whose box runs past the window's edges (once per control): the sides,
## and the top or bottom (a phone's canvas can be only 720 high). Inside a ScrollContainer only the container
## itself counts (its content scrolls by design).
func _fit_check(n: Node, win: Vector2, seen: Dictionary) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Control:
		var r := (n as Control).get_global_rect()
		var out_x := r.size.x > 1.0 and (r.position.x < -2.0 or r.end.x > win.x + 2.0)
		var out_y := r.size.y > 1.0 and (r.position.y < -2.0 or r.end.y > win.y + 2.0)
		if (out_x or out_y) and not seen.has(n.get_path()):
			seen[n.get_path()] = true
			print("FIT over x=%d..%d y=%d..%d (window %dx%d) %s" % [int(r.position.x), int(r.end.x), int(r.position.y),
				int(r.end.y), int(win.x), int(win.y), n.get_path()])
		if n is ScrollContainer:
			return
	for c in n.get_children():
		_fit_check(c, win, seen)


## --tour=DIR: the day's screens one after another (TOUR), each shot to DIR/tour_NN_name.png 1.8 s after it
## opens, so one launch at a phone's size shows whether every screen fits (with --fit-check: FIT lines).
const TOUR := ["pause", "settings", "controls", "credits", "campaign", "armory_towers", "armory_character",
	"inventory", "shop", "tutorial", "map", "closing", "", "closing_store", "closing_garage"]


func _screen_tour(dir: String) -> void:
	for i in TOUR.size():
		var at := 4.0 + i * 2.6
		if TOUR[i] == "":
			continue   # the closing screen waits for the last customer to leave
		get_tree().create_timer(at).timeout.connect(_tour_step.bind(TOUR[i]))
		get_tree().create_timer(at + (6.0 if TOUR[i] == "closing" else 1.8)).timeout.connect(
			_save_shot.bind(dir.path_join("tour_%02d_%s.png" % [i, TOUR[i]])))


func _tour_step(step: String) -> void:
	print("TOUR ", step)
	if not step.begins_with("closing_") and step not in ["settings", "controls", "credits", "campaign"]:
		if _pause.is_open():
			_pause.close()
		if _store_ui.has_modal():
			_store_ui._close_modal()
		_tutorial.close()
		if _fullmap != null:
			_fullmap.visible = false
	match step:
		"pause":
			open_pause()
		"settings":
			_pause._settings_page()
		"controls":
			_pause._controls_page()
		"credits":
			_pause._credits_page()
		"campaign":
			_pause._campaign_page()
		"armory_towers":
			_store_ui.open_loadout("towers")
		"armory_character":
			_store_ui.open_loadout("character")
		"inventory":
			_store_ui.open_inventory()
		"shop":
			_store_ui.open_shop(0)
		"tutorial":
			_open_tutorial(0)
		"map":
			if _fullmap != null:
				_fullmap.visible = true
		"closing":
			GameState.s.clock = 1.0   # as --close-at: the clock runs out and the line goes home
			GameState.s.queue.clear()
			for k in GameState.s.get("lines", {}):
				GameState.s.lines[k].clear()
		"closing_store", "closing_garage":
			if _store_ui._modal is SummaryScreen:
				(_store_ui._modal as SummaryScreen)._tab = step.trim_prefix("closing_")
				(_store_ui._modal as SummaryScreen).refresh()
	_refresh_cursor()


## A see-through hologram of the chosen tower follows the cursor, snapping onto the nearest free pad
## (green) or floating red where it cannot be built. A ring shows its range.
func _set_holo(type: String) -> void:
	if _holo:
		_holo.queue_free()
		_holo = null
	_holo_type = type
	_holo_pad = -1
	_holo_armed = -1
	_store_ui.combat.selected_tower = type
	if is_instance_valid(_me):
		_me.ghost = type   # the partner sees it as a ghost (_update_partner_ghosts)
	if type == "":
		return
	_holo = TowerModels.build(type, 1).root
	if _holo_mat == null:
		_holo_mat = StandardMaterial3D.new()
		_holo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_holo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_holo_mat.no_depth_test = false
	for mi in _holo.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).material_override = _holo_mat
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	var rng := float(TowerRules.stats(type, 1).range)
	tm.inner_radius = rng - 0.06
	tm.outer_radius = rng
	tm.rings = 48
	ring.mesh = tm
	ring.material_override = _holo_mat
	ring.position.y = 0.05
	ring.scale.y = 0.15
	_holo.add_child(ring)
	if type in ["bakod", "barracks"]:   # where its fence / tanods will stand on the lane
		var spot := Node3D.new()
		spot.name = "Spot"
		spot.top_level = true
		if type == "bakod":
			var f := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(3.1, 1.2, 0.14)
			f.mesh = fb
			f.position.y = 0.6
			f.material_override = _holo_mat
			spot.add_child(f)
		else:
			for k in 3:
				var c := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.28
				cm.bottom_radius = 0.28
				cm.height = 1.5
				c.mesh = cm
				c.position = Vector3((k - 1) * 0.9, 0.75, 0)
				c.material_override = _holo_mat
				spot.add_child(c)
		_holo.add_child(spot)
	add_child(_holo)


## `at`: the screen point to place it under (a tap: the pointer may have jumped there this very frame, after
## _process placed it under the old one); by default the mouse.
func _update_holo(at := Vector2.INF) -> void:
	if _holo == null or not is_instance_valid(_rig) or _rig.camera == null:
		return
	var mp := at if at != Vector2.INF else (Touch.pointer_pos if Touch.active else get_viewport().get_mouse_position())
	var cam := _rig.camera
	var o := cam.project_ray_origin(mp)
	var n := cam.project_ray_normal(mp)
	if absf(n.y) < 0.001:
		return
	var p := o + n * (-o.y / n.y)
	if _args.has("holo-near"):   # test flag: aim the hologram at X,Z instead of the mouse
		var hz: PackedStringArray = str(_args["holo-near"]).split(",")
		p = Vector3(float(hz[0]), 0, float(hz[1]))
	_holo_pad = -1
	var best := 2.2 if not _args.has("holo-near") else 99.0
	for i in _towers.pads.size():
		if GameState.s.towers.has(str(i)) or not TowerRules.pad_usable(GameState.s, i) or not LaneReveal.pad_open(GameState.s, i):
			continue
		var d := Vector2(_towers.pads[i].x - p.x, _towers.pads[i].z - p.z).length()
		if d < best:
			best = d
			_holo_pad = i
	var ok := _holo_pad >= 0 and int(GameState.s.money) >= TowerRules.build_cost(_holo_type)
	if _holo_pad >= 0:
		p = _towers.pads[_holo_pad]
	_holo.global_position = Vector3(p.x, 0.0, p.z)
	if is_instance_valid(_me):
		_me.ghost_at = _holo.global_position
	var spot := _holo.get_node_or_null("Spot") as Node3D
	if spot:
		var r := RamRules.rally(GameState.s.get("night", {}).get("lanes", []), Vector3(p.x, 0, p.z), float(TowerRules.stats(_holo_type, 1).range))
		spot.visible = _holo_pad >= 0 and r.pos != Vector3.INF
		if spot.visible:
			spot.global_position = r.pos
			spot.rotation = Vector3(0, atan2((r.dir as Vector3).x, (r.dir as Vector3).z), 0)
		elif _holo_pad >= 0:
			ok = false   # no lane in reach: it would stand idle
	var pulse := 0.45 + 0.15 * sin(Time.get_ticks_msec() * 0.008)
	_holo_mat.albedo_color = Color(0.45, 1.0, 0.85, pulse) if ok else Color(1.0, 0.35, 0.35, pulse)


var _partner_ghosts := {}   # player node name -> [tower type, ghost node]


## The partner's build hologram, as a faint ghost in their color (pink for her, blue for him): where they are
## about to put a tower (user 2026-11-27: "on night mode i should be able to see their hologram for the tower
## shes holding and dragging"). Their Player syncs `ghost` and `ghost_at`.
func _update_partner_ghosts() -> void:
	var night: bool = GameState.s.get("phase", "") == "night"
	for p in _players.get_children():
		if p == _me or not (p is Player):
			continue
		var want: String = p.ghost if night and p.arrived and TowerRules.TOWERS.has(p.ghost) else ""   # synced: fail closed
		var cur: Array = _partner_ghosts.get(p.name, ["", null])
		if cur[0] != want:
			if cur[1]:
				cur[1].queue_free()
			cur = [want, _partner_ghost(want, p.look_id) if want != "" else null]
			_partner_ghosts[p.name] = cur
		if cur[1] and p.ghost_at.is_finite():
			cur[1].global_position = p.ghost_at
	for k in _partner_ghosts.keys():
		if not _players.has_node(NodePath(str(k))):
			if _partner_ghosts[k][1]:
				_partner_ghosts[k][1].queue_free()
			_partner_ghosts.erase(k)


func _partner_ghost(type: String, look: String) -> Node3D:
	var g: Node3D = TowerModels.build(type, 1).root
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var c: Color = VehicleModels.bike_color(look)
	mat.albedo_color = Color(c.r, c.g, c.b, 0.42)
	for mi in g.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).material_override = mat
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	var rng := float(TowerRules.stats(type, 1).range)
	tm.inner_radius = rng - 0.06
	tm.outer_radius = rng
	tm.rings = 48
	ring.mesh = tm
	ring.material_override = mat
	ring.position.y = 0.05
	ring.scale.y = 0.15
	g.add_child(ring)
	add_child(g)
	return g


## Bakes a navigation mesh of the town from its solid colliders (in the background), so creatures can
## path around trees, rocks, crates and houses instead of getting stuck on them.
func _bake_nav() -> void:
	# Rebaking (the store grew) reuses the region: the new mesh replaces the old one when it is ready.
	var region := get_node_or_null("TownNav") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "TownNav"
		add_child(region)
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.5    # whole cells (0.25 m): what the baker rounded 0.45 up to anyway
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	var src := NavigationMeshSourceGeometryData3D.new()
	var blockers := get_node_or_null("Blockers")
	if blockers == null:
		return
	NavigationServer3D.parse_source_geometry_data(nm, src, blockers)
	# The store is not walkable for creatures (only they use this mesh): they stay outside and come
	# to its front, never in through a door.
	var fp := StoreLayout.footprint(int(GameState.s.get("store_tier", 1)))
	src.add_projected_obstruction(PackedVector3Array([Vector3(fp.position.x, 0, fp.position.y),
		Vector3(fp.end.x, 0, fp.position.y), Vector3(fp.end.x, 0, fp.end.y), Vector3(fp.position.x, 0, fp.end.y)]),
		-1.0, 8.0, false)
	var t0 := Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		if not is_instance_valid(region):
			return   # a newer bake replaced this one
		region.navigation_mesh = nm
		if _args.has("log"):
			print("NAV baked ", nm.get_polygon_count(), " polygons in ", Time.get_ticks_msec() - t0, " ms"))
var _tutorial: TutorialUI


func _open_tutorial(at := 0) -> void:
	Game.tutorial_seen = true
	_tutorial.open(at)
	_refresh_cursor()


## Crosshair only while aiming outside with nothing on screen to click; otherwise the normal pointer.
## The minimap shows in a game, outside memories, under no panel that owns the screen (on a phone, under no
## panel at all).
func _minimap_wanted() -> bool:
	return _in_game and not _in_memory and not _store_ui.full_screen_open() and not (Touch.active and _store_ui.has_modal())


func _refresh_cursor() -> void:
	if not _in_game:
		return
	var busy: bool = _store_ui.has_modal() or _pause.is_open() or _tutorial.visible or (_fullmap != null and _fullmap.visible) or Cutscene.is_playing() or _dev_open()
	var d := CursorRules.decide(busy, _in_memory, _build_mode, _fps_on, _fps_combat, Game.store_click and not Touch.active)
	_hud.set_reticle(d.reticle)
	Input.mouse_mode = d.mouse
	if _fps_combat and (not is_instance_valid(_me) or _me.downed or GameState.s.phase not in ["night", "expedition", "dawn"]):
		_set_fps_combat(false)


## The very first time a game is started, show "How to play" first; the game starts when it closes.
func _first_time(start: Callable) -> void:
	if Game.tutorial_seen or not _args.is_empty():
		start.call()
		return
	_open_tutorial()
	_tutorial.closed.connect(func() -> void: start.call(), CONNECT_ONE_SHOT)


## Red chevrons at each lane mouth, shown during the build phase for the lanes this night uses.
func _build_lane_arrows() -> void:
	for lane in LaneMap.LANES:
		var p := LaneMap.path(lane)
		var dir := (p[1] - p[0]).normalized()
		var root := Node3D.new()
		root.name = "LaneArrow_" + lane
		root.position = p[0] + dir * 2.2 + Vector3(0, 0.08, 0)
		root.rotation.y = atan2(dir.x, dir.z)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("ff3b3b")
		mat.emission_enabled = true
		mat.emission = Color("ff3b3b")
		mat.emission_energy_multiplier = 3.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		for i in 3:
			for side in [-1, 1]:
				var bar := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.16, 0.06, 0.9)
				bm.material = mat
				bar.mesh = bm
				bar.position = Vector3(side * 0.3, 0, i * 1.1)
				bar.rotation.y = -side * 0.75
				bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(bar)
		var l := Label3D.new()
		l.text = "INCOMING"
		l.font_size = 48
		l.outline_size = 10
		l.pixel_size = 0.008
		l.modulate = Color("ff6b6b")
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = Vector3(0, 1.6, 1.0)
		root.add_child(l)
		var light := OmniLight3D.new()
		light.light_color = Color("ff3b3b")
		light.light_energy = 2.0
		light.omni_range = 4.0
		light.position = Vector3(0, 0.8, 1.0)
		root.add_child(light)
		root.visible = false
		root.set_meta("mat", mat)
		root.set_meta("label", l)
		add_child(root)
		_lane_arrows[lane] = root


## Build phase: the big red INCOMING arrow of each open path travels from its entrance along the path to
## the store, then starts again at the entrance; all paths' arrows reach the store together (LaneFlow).
## A path opened for the first time tonight says NEW PATH.
var _caves := {}  # lane -> Node3D (CaveMouth): where its creatures come from (FinalScene breaks them)
var _lane_paths: LanePaths


## The paths' dirt and their caves, thickets and balete trees (LanePaths): each rises the night its lane opens.
func _build_caves() -> void:
	_lane_paths = LanePaths.new()
	_lane_paths.name = "LanePaths"
	add_child(_lane_paths)
	_caves = _lane_paths.origins
	_town_mist = TownMist.new()
	_town_mist.name = "TownMist"
	add_child(_town_mist)
	_town_mist.setup(_lane_paths.origins)


func _update_lane_arrows() -> void:
	var s := GameState.s
	var night: Dictionary = s.get("night", {})
	var on: bool = s.get("phase", "") == "night" and int(night.get("prep", 0)) > 0
	var lanes: Array = night.get("lanes", [])
	var fresh := LaneFlow.new_lanes(int(s.get("day", 1)))
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	var cyc := LaneFlow.longest(lanes) if on else 0.0
	var t := Time.get_ticks_msec() / 1000.0
	var at := {}   # lane -> arrow position, for the arrows on screen
	for lane in _lane_arrows:
		var a: Node3D = _lane_arrows[lane]
		if not (on and lanes.has(lane)):
			a.visible = false
			continue
		var m: Dictionary = LaneFlow.group(lane, t, cyc)[0]
		a.visible = float(m.alpha) > 0.0
		if not a.visible:
			continue
		a.position = (m.pos as Vector3) + Vector3(0, 0.08, 0)
		a.rotation.y = float(m.yaw)
		at[lane] = a.position
		(a.get_meta("mat") as StandardMaterial3D).albedo_color.a = pulse * float(m.alpha)
		(a.get_meta("label") as Label3D).text = "NEW PATH" if fresh.has(lane) else "INCOMING"
		(a.get_meta("label") as Label3D).modulate.a = float(m.alpha)
	var show := LaneFlow.labelled(at, fresh)
	for lane in show:
		((_lane_arrows[lane] as Node3D).get_meta("label") as Label3D).visible = show[lane]


## Test helper: jump next to the nearest lot for sale (or owned branch) in this expedition.
func _tp_to_lot() -> void:
	if not is_instance_valid(_me):
		return
	var best := Vector3.INF
	var kind := str(_args.get("exp-feature", "chest" if _args.has("exp-chest") else "lot"))   # --exp-feature=picnic|carving|shrine
	if not _args.has("exp-feature"):
		for b in BranchRules.list(GameState.s):
			best = Vector3(float(b.x), 0, float(b.z))
	if best == Vector3.INF:
		for r in range(1, 6):
			for cx in range(-r, r + 1):
				for cz in range(-r, r + 1):
					var f := ExpeditionRules.feature(int(GameState.s.expedition.seed), cx, cz)
					if f.kind == kind and best == Vector3.INF:
						best = f.pos
	if best != Vector3.INF:
		_me.teleport(ExpeditionRules.ORIGIN + best + (Vector3(0, 0, 2.6) if kind == "lot" else (Vector3(1.2, 0, 1.6) if kind == "carving" else Vector3(0, 0, 1.2))))
		_me.bot = false


## Host: now and then, creatures ambush the explorers (more and tougher on later days).
var _soak_t := 0.0
var _soak_log := 0.0


## Test flag --exp-soak: like a player clearing the forest. Every 1.5 s kill every creature in reach and
## open the nearest chest; every 10 s print memory and object counts (to catch a leak or runaway growth).
func _soak_tick(delta: float, pos: Vector3) -> void:
	_soak_t -= delta
	_soak_log -= delta
	if _soak_log <= 0.0:
		_soak_log = 10.0
		print("SOAK t=%d mem=%.1fMB objects=%d nodes=%d orphans=%d enemies=%d" % [Time.get_ticks_msec() / 1000,
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			get_node("Enemies").get_child_count() if has_node("Enemies") else -1])
	if _soak_t > 0.0:
		return
	_soak_t = 1.5
	var en := get_node_or_null("Enemies")
	if en:
		for z in en.get_children():
			if z.has_method("apply_hit") and z.global_position.distance_to(pos) < 30.0:
				z.apply_hit(9999, 1, z.global_position)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var local := pos - _exp.position
			var cx := floori(local.x / ExpeditionRules.CHUNK) + dx
			var cz := floori(local.z / ExpeditionRules.CHUNK) + dz
			if ExpeditionRules.feature(int(GameState.s.expedition.seed), cx, cz).kind == "chest":
				GameState.request("chest", [cx, cz])


func _ambush_tick(delta: float, pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	# The forest clock (host): dusk, then sunset pulls everyone home.
	var ex: Dictionary = GameState.s.expedition
	var before := int(float(ex.get("t", 0.0)))
	ex["t"] = float(ex.get("t", 0.0)) + delta
	var t := float(ex.t)
	if int(t) != before:
		GameState.touch()
		if before < int(ExpeditionRules.DAY_SEC * ExpeditionRules.DUSK_AT) and int(t) >= int(ExpeditionRules.DAY_SEC * ExpeditionRules.DUSK_AT):
			GameState.host_event("dusk", {})
		if ExpeditionRules.is_sunset(t):
			GameState.host_event("sunset", {})
			GameState.request("go_home")
			return
	_ambush_t -= delta
	var enemies := get_node_or_null("Enemies")
	if _ambush_t > 0.0 or enemies == null or enemies.get_child_count() >= ExpeditionRules.ambush_cap_at(int(GameState.s.day), t):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_ambush_t = ExpeditionRules.ambush_gap(t, rng)
	if pos.distance_to(_exp.home_portal.global_position) < 8.0:
		return
	for type in ExpeditionRules.ambush_types_at(int(GameState.s.day), t, rng):
		var a := rng.randf() * TAU
		_night.spawn_ambush(type, pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(12.0, 16.0))
	GameState.host_event("ambush", {})


## Teleport with style: white flash, FOV punch, the avatar shrinks out and pops back in.
func _teleport_fx(to: Vector3) -> void:
	if not is_instance_valid(_me):
		return
	Snd.play(self, "evolve", null, -4.0)
	Snd.play(self, "zap", null, -6.0)
	var cam := _rig.camera
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 1.0, 0.25)
	tw.parallel().tween_property(cam, "fov", 70.0, 0.25)
	tw.parallel().tween_property(_me, "scale", Vector3(0.1, 1.6, 0.1), 0.25)
	tw.tween_callback(func() -> void:
		_me.teleport(to)
		_rig.global_position = to)
	tw.tween_property(_me, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(cam, "fov", 32.0, 0.6)
	tw.parallel().tween_property(_flash, "color:a", 0.0, 0.6)


var _cap_layer: CanvasLayer


## Chapter 5's capsule beat: the capsule (letter, photos, videos) over the scene until both have read it.
func _capsule_overlay(on: bool) -> void:
	if on and _cap_layer == null:
		_cap_layer = CanvasLayer.new()
		_cap_layer.layer = 90
		add_child(_cap_layer)
		var v := CapsuleView.new()
		v.embedded = true
		_cap_layer.add_child(v)
		GameState.s.capsule_opened = true
	elif not on and _cap_layer != null:
		var layer := _cap_layer
		_cap_layer = null
		var tw := create_tween()
		tw.tween_property(layer.get_child(0), "modulate:a", 0.0, 0.6)
		tw.tween_callback(layer.queue_free)


## Key T outside the store: first person for the fight (look with the mouse, left click shoots), and back.
## The View button / T: first person or third person, outside the store (night, forest, dawn).
func toggle_view() -> void:
	if is_instance_valid(_me) and not _fps_on and not _in_memory and GameState.s.phase in ["night", "expedition", "dawn"]:
		_set_fps_combat(not _fps_combat)


func is_first_person() -> bool:
	return _fps_combat


## The phone: a quick tap on the store's view (TouchHud) uses the shelf, box or window under the finger, or goes
## in at the town shop's door it lands on.
func tap_use(at: Vector2) -> bool:
	if not is_instance_valid(_me) or not _fps_on:
		return false
	if _me.use_at(at):
		return true
	var i := _open_shop_near()
	var cam := get_viewport().get_camera_3d()
	if i < 0 or cam == null or not ShopRules.ray_hits_door(i, cam.project_ray_origin(at), cam.project_ray_normal(at)):
		return false
	_store_ui.open_shop(i)
	return true


## The town shop whose door the player stands at, while it is open (-1: none).
func _open_shop_near() -> int:
	return _store_ui.shop_near if ShopRules.is_open(str(GameState.s.get("phase", ""))) else -1


## The label of the phone's USE button at night ("" = no USE): see TouchUse.
func _night_use() -> String:
	var pat_near := false
	for p in _players.get_children():
		if p != _me and p is Player and not p.downed and ReactionRules.in_reach(_me.global_position, p.global_position):
			pat_near = true
			break
	var foe := _me._nearest_creature(12.0)
	return TouchUse.label(_me._partner_downed_near() != null,
			StoreRoof.action_at(_me.global_position, int(GameState.s.get("store_tier", 1))),
			pat_near, INF if foe == null else foe.global_position.distance_to(_me.global_position))


## What the phone controls (TouchHud) should offer right now: `mode` (TouchRules.buttons; "" while a menu,
## panel, the map or a loading screen is up, so every finger goes to it), and what is usable this moment.
func touch_context() -> Dictionary:
	if not _in_game or not is_instance_valid(_me) or not is_instance_valid(_store_ui):
		return {}
	if _store_ui.has_modal() or _pause.is_open() or _tutorial.visible or (_fullmap != null and _fullmap.visible) \
			or _loading != null or _cap_layer != null or Cutscene.is_playing() or Net.away.holding() or _dev_open():   # (the capsule has its own Go on button: CapsuleView)
		return {}
	if is_instance_valid(_final_scene) and _final_scene.owns_screen():   # his entrance and words: no stick or buttons over them
		return {}
	var s: Dictionary = GameState.s
	var phase := str(s.get("phase", ""))
	var mode := "tp"
	if _in_memory:
		mode = "memory"
	elif _me.downed:
		mode = "down"
	elif _build_mode:
		mode = "build"
	elif _fps_on:
		mode = "store"
	elif _fps_combat:
		mode = "fp"
	elif phase not in ["night", "expedition", "dawn"]:
		mode = "walk"
	var n: Dictionary = s.get("night", {})
	var fight: bool = phase == "night" and int(n.get("prep", 0)) <= 0
	var night_use := _night_use() if phase == "night" and not _build_mode else ""
	var ctx := {"mode": mode, "player": _me, "rig": _rig, "day": phase == "day", "night": phase == "night",
		"fight": fight, "next_wave": fight and bool(n.get("next", false)),
		"can_build": phase in ["night", "dawn"], "can_view": not _fps_on and phase in ["night", "expedition", "dawn"],
		"ride": not _fps_on and VehicleRules.best(s) != "", "pets": phase != "day", "treat": true,
		"loadout": not _store_ui.has_modal(), "lock_chain": _me.lock_chain, "kidlat_aiming": _me.kidlat_aiming,
		"lock_on": is_instance_valid(_me.lock_target) or _me.lock_chain,
		"heal": true, "melee": true, "throw": GunRules.has_tsinelas(s) and _me.slippers > 0,
		"kidlat": GunRules.has_kidlat(s), "gun": _me.gun,
		# At night USE shows only when it does something calm: revive, the roof ladder, a pat (TouchUse).
		"use": phase != "night" or night_use != "" or BakunawaRules.pot_near(s, _me.global_position)}
	if night_use != "":
		ctx["use_label"] = night_use
	if BakunawaRules.pot_near(s, _me.global_position):
		ctx["use_label"] = "Bang!"
	var slots: Array = []
	var owned: Dictionary = s.get("guns", {"pistol": {}})
	for i in GunRules.ORDER.size():
		if i < 5 and owned.has(GunRules.ORDER[i]):
			slots.append(i + 1)
	ctx["guns"] = slots.size()
	ctx["gun_slots"] = slots
	ctx["gun_slot"] = GunRules.ORDER.find(_me.gun) + 1
	# The gun wheel (a phone's hotbar): the first five guns, and why one cannot be picked yet.
	var wheel: Array = []
	for g in GunRules.ORDER.slice(0, 5):
		wheel.append({"id": g, "lock": GunRules.lock_tag(s, g)})
	ctx["gun_list"] = wheel
	# Cooldowns still to run, 0..1 (drawn as a shade over the button).
	ctx["cd"] = {
		"dash": clampf(_me.dash_cd / maxf(0.01, float(SkillRules.stats(s, "dash").cd)), 0.0, 1.0),
		"heal": clampf(_me.heal_cd / maxf(0.01, float(SkillRules.stats(s, "heal").cd)), 0.0, 1.0),
		"melee": clampf(_me.melee_cd / maxf(0.01, float(GunRules.melee_stats(s).cd)), 0.0, 1.0),
		"kidlat": clampf(_me.kidlat_cd / maxf(0.01, float(SkillRules.stats(s, "kidlat").cd)), 0.0, 1.0),
	}
	if _open_shop_near() >= 0:   # at a town shop's door: USE goes in (by day the phone has no other USE)
		ctx["door"] = true
		ctx["use_label"] = "Enter"
	if mode == "store":
		ctx["pet"] = _me.hovered_kind == "pet"
		ctx["carrying"] = PetRules.carrying(s, Net.my_id()) != ""
	return ctx


func _set_fps_combat(on: bool, quiet := false) -> void:
	if on == _fps_combat or not is_instance_valid(_me) or (on and _in_memory):
		return
	if on and _build_mode:
		set_build_mode(false)   # building happens in the overhead view: first person ends it
	_fps_combat = on
	_me.set_fps(on, _me.aim_yaw - PI, true)
	_rig.input_enabled = not on
	_sync_camera(not _in_memory)
	_refresh_cursor()
	if quiet or _in_memory:
		return
	_store_ui.toast("First person: look with the mouse, click to shoot. T to go back." if on else "Back to the overhead view.", Color("fff4d6"))


func _set_memory(on: bool) -> void:
	_in_memory = on
	_players.visible = not on
	if not on:
		_capsule_overlay(false)
	var later := int(GameState.s.get("memory", {}).get("chapter", 1)) >= 2
	_mem_stage.activate(on and not later)
	_ch_stage.activate(on and later)
	if on and is_instance_valid(_me):
		# A fight view has no place in a story scene: drop it quietly here, while the stage owns the view.
		_me._unlock()
		_set_fps_combat(false, true)
	# Cut (no blend) both ways: the stage's view starts the scene, and at its end the partner was once left on
	# the hidden memory set (a grey screen) when only a view-mode flip switched cameras.
	_sync_camera(false)
	_log_view("memory")
	# Chapters 2+ light their own sets (weather, time of day): the town's sun and fill stay off meanwhile.
	for light in ["Sun", "SkyFill"]:
		var l := get_node_or_null(light) as Light3D
		if l:
			l.visible = not (on and later)
	_mem_ui.visible = on
	_mem_ui.role = get_tree().root.get_node("Game").my_look
	_mem_in.reset()   # the first keys of a scene go at once (they claim the role on the host)
	_mem_view.reset()
	_minimap.visible = not on and _in_game
	_store_ui.visible = not on
	if on:
		set_build_mode(false)
		Snd.music(self, "memory")
	else:
		_store_ui.visible = true
	_refresh_cursor()


## The forest map lights up around both players as they walk (FogMap); the fog only exists in the forest.
var _mist := FogRules.NONE   # the mist's look now (FogRules), eased toward the phase's
var _town_mist: TownMist


## The mist over the town, its edge and its paths: thick through the build phase, thinner in the fight, by
## morning a clear town under a hazy horizon.
func _town_mist_step(delta: float) -> void:
	if _env == null:
		return
	var goal: Dictionary = FogRules.NONE if _in_memory else FogRules.target(GameState.s)
	_mist = FogRules.step(_mist, goal, delta)
	var tint := Color("c9d3df").lerp(Color("3a4168"), _night_amount)
	_env.fog_enabled = float(_mist.density) > 0.005
	_env.fog_density = float(_mist.density)
	# The fog is measured from the camera: zoomed out past the usual distance, the band moves out with it, so the
	# town under the player reads the same at any zoom (the high view was washed out whole).
	var zoom := 0.0
	var cam := get_viewport().get_camera_3d()
	if cam and is_instance_valid(_me):
		zoom = maxf(0.0, cam.global_position.distance_to(_me.global_position) - FogRules.CAMERA_DIST)
	_env.fog_depth_begin = float(_mist.begin) + zoom
	_env.fog_depth_end = float(_mist.end) + zoom
	_env.fog_depth_curve = float(_mist.curve)
	_env.fog_light_color = tint
	if _town_mist:
		_town_mist.set_fog(float(_mist.mist), tint.lightened(0.12))


func _update_fog(delta: float) -> void:
	_fog_t -= delta
	if _fog_t > 0.0 or GameState.s.get("phase", "") != "expedition":
		return
	_fog_t = FOG_EVERY
	for p: Node3D in _players.get_children():
		_fog.reveal(p.global_position)


func _on_game_event(name: String, _data: Dictionary) -> void:
	if DownRules.restores_on(name) and is_instance_valid(_me):
		_me.restore(name)
	if name == "expedition_start":
		_fog.clear()   # every trip starts dark (a new forest seed)
		_exp.begin(int(_data.seed))
		_apply_phase(false)
		var idx := 0 if multiplayer.is_server() else 1
		_teleport_fx(ExpeditionRules.ORIGIN + Vector3(idx * 1.2 - 0.6, 0, -1.5))
		return
	if name == "picnic" and is_instance_valid(_me):   # a picnic: hearts, and a full heal for whoever sat down
		if bool(_data.together) or int(_data.peer) == multiplayer.get_unique_id():
			_me.heal_by(int(_data.heal))
			for i in (6 if bool(_data.together) else 2):
				get_tree().create_timer(i * 0.35).timeout.connect(func() -> void:
					if is_instance_valid(_me):
						_me._float_heart(_me.global_position + Vector3(randf_range(-0.6, 0.6), 1.9, randf_range(-0.6, 0.6))))
	if name == "wish" and is_instance_valid(_me):
		_shooting_star(_me.global_position)
	if name in ["wish", "picnic"]:
		_exp_hover_kind = ""   # re-read the prompt (the blanket or shrine has been used)
	if name == "eleven":   # 11:11 on the store clock
		_shooting_star(Vector3(0, 0, -2))
	if name == "expedition_end":
		get_tree().create_timer(0.3).timeout.connect(_exp.end)
		if _dusk_amount > 0.0:   # home in the town's own light
			_apply_dusk(0.0)
			_apply_night(_night_amount)
		if multiplayer.is_server():
			_night.stop()
	if name == "memory_start":
		_set_memory(true)
		return
	if name == "memory_end":
		_set_memory(false)
		if _watching > 0:
			_end_watch.call_deferred()
			return
	if name == "wave" and int(_data.get("wave", 0)) == 1 and _build_mode:
		set_build_mode(false)
	if name == "capsule_open":
		get_tree().root.get_node("Game").open_capsule_view()
	if name == "pet_trick":
		_store.pet_trick(str(_data.get("pid", "")), str(_data.get("trick", "")))
	if name == "final_boss":   # the finale's final boss: his entrance (the host holds him until it ends)
		if is_instance_valid(_final_scene):
			_final_scene.queue_free()
		_final_scene = FinalScene.new()
		_final_scene.world = self
		_final_scene.boss_type = str(_data.get("boss", ""))
		_final_scene.lane = str(_data.get("lane", ""))
		_final_scene.intro = bool(_data.get("intro", false))
		add_child(_final_scene)
	if name == "boss_skill" and is_instance_valid(_final_scene):
		_final_scene.warn(str(_data.get("skill", "")), Vector3(float(_data.get("x", 0.0)), 0.0, float(_data.get("z", 0.0))), float(_data.get("r", 0.0)))
	if name == "final_skipped" and is_instance_valid(_final_scene):
		_final_scene.skip_speech()
	if name == "final_blink" and is_instance_valid(_final_scene):
		_final_scene.blink(Vector3(float(_data.get("fx", 0.0)), 0.0, float(_data.get("fz", 0.0))),
				Vector3(float(_data.get("tx", 0.0)), 0.0, float(_data.get("tz", 0.0))))
	if name == "final_down" and is_instance_valid(_final_scene):
		_final_scene.end()
	if name == "dawn" and is_instance_valid(_final_scene):
		_final_scene.lost()   # nothing to do if he fell: his death scene is what brought the dawn
	if name == "boss_arrive":
		# The boss theme cuts in over a sting; the night theme comes back when the last boss is down.
		_bosses_out += 1
		Snd.play(self, "boss_sting", null, 2.0)
		Snd.music(self, Snd.track_for(str(GameState.s.phase), _bosses_out, CampaignRules.night_kind(GameState.s)))
	if name == "boss_down":
		_bosses_out = maxi(0, _bosses_out - 1)
		Snd.music(self, Snd.track_for(str(GameState.s.phase), _bosses_out, CampaignRules.night_kind(GameState.s)))
	if name == "window_shut":   # a player shuttered (or opened) their window: they tell the line (both screens)
		if _args.has("log"):
			print("WINDOWS main %d %s shut %s" % [GameState.s.queue.size(), str(GameState.s.get("lines", {}).keys().map(
				func(k): return "%s:%d" % [k, GameState.s.lines[k].size()])), str(GameState.s.get("win_shut", {}))])
		var me := int(_data.get("peer", 0)) == Net.my_id()
		var who := "You" if me else "Your partner"
		if bool(_data.get("down", false)):
			_store_ui.toast("%s: \"This window is closed for a moment, please line up next door.\"" % who, Color("fff4d6"))
		else:
			_store_ui.toast("%s: \"This window is open again!\"" % who, Color("c9f2b0"))
	if name == "aswang_reveal":
		_store.reveal_fx()
		shake_at(_store.global_position + StoreInterior.queue_at(0), 0.9, 30.0)
	if name == "mem_pen_hit":
		if GameState.is_host() or _mem_ui.role != "her" or _args.has("autopay"):
			Snd.play(self, "coin", null, -8.0)   # her own beat already sounded on her screen (_memory_frame)
	elif name == "mem_fall":
		Snd.play(self, "thud")
	elif name == "mem_bike_done" or name == "mem_done":
		Snd.play(self, "dawn")
	if _args.has("storebot") or _args.has("log"):
		print("EVENT ", name, " ", _data if name != "result" else "", " t=%.1f" % (Time.get_ticks_msec() / 1000.0), " day=", GameState.s.day, " money=", GameState.s.money, " phase=", GameState.s.phase)
	if (name == "day_start" or name == "night_start") and _in_memory:
		_set_memory(false)
	if name == "day_start" or name == "night_start":
		_apply_phase(true)
	if name == "day_start":
		set_build_mode(false)
	if name == "night_start":
		_set_night(true)
		# Nights open in build mode (pointer + buttons); the first wave switches to fight mode (crosshair).
		(func() -> void: set_build_mode(true)).call_deferred()
		if _args.has("store-hp") and multiplayer.is_server():
			GameState.s.store_hp = int(_args["store-hp"])
		if _args.has("spawn") and multiplayer.is_server():
			var kinds: PackedStringArray = str(_args["spawn"]).split(",")   # one kind, or several: --spawn=a,b,c
			# --spawn-n=N of each kind (3), --spawn-gap=S between them (0.6), --spawn-lane=LANE or all (the night's lanes)
			var lanes: Array = GameState.s.get("night", {}).get("lanes", []) if str(_args.get("spawn-lane", "")) == "all" else [str(_args.get("spawn-lane", "south_w"))]
			if lanes.is_empty():
				lanes = ["south_w"]
			var each := int(_args.get("spawn-n", "3"))
			var gap := float(_args.get("spawn-gap", "0.6"))
			for i in each * kinds.size():
				get_tree().create_timer(1.0 + i * gap).timeout.connect(_night._spawn.bind(kinds[i % kinds.size()], str(lanes[i % lanes.size()])))
		if _args.has("night-tp") and is_instance_valid(_me):
			var xz: PackedStringArray = _args["night-tp"].split(",")
			get_tree().create_timer(0.3).timeout.connect(func() -> void:
				_me.teleport(Vector3(float(xz[0]), 0, float(xz[1])))
				_me.bot = false)
		if multiplayer.is_server():
			_night.start(TownRules.night(GameState.s), _players.get_child_count())
	elif name == "dawn":
		if not SiegeRules.on(GameState.s):
			_dawn_glow = 1.0   # a night cleared early still has its sunrise
		_set_night(false, SUNRISE_SEC)
	elif name == "day_start":
		_dawn_glow = 0.0
		_set_night(false)


## Ate Lorna has the main window (WindowLines.plan): its player stands a step back beside it, not where she
## stands to serve.
func _main_window_aside(at: Vector3) -> Vector3:
	var out := StoreInterior.queue_at(0, 0) - at
	out.y = 0.0
	if out.length() <= 0.01:
		return at
	out = out.normalized()
	var side := Vector3(out.z, 0, -out.x)
	if (StoreNav.spot("counter") - at).dot(side) > 0.0:
		side = -side   # away from her counter spot: she idles there, and it stood between the player and the window
	return StoreNav.free_floor(at - out * 1.3 + side * 0.9, StoreNav.PET_R, at)


var _lorna_had_main := false


## She takes the main window back in the middle of a day (switched on again, or hired): if its player is still
## standing at it, they step aside as at the morning, or she walks into their face.
func _watch_main_window() -> void:
	if not _in_game or _in_memory or not is_instance_valid(_me):
		return   # judged once the player stands in the world (the first snapshot comes before them)
	var hers := str(GameState.s.get("phase", "")) == "day" and StaffRules.serves_main(GameState.s)
	if hers and not _lorna_had_main and WindowLines.player_window(GameState.s, Net.my_id()) == 0:
		var spot := StoreInterior.spawn_at(0 if multiplayer.is_server() else 1, 0)
		var here := _me.global_position
		if Vector2(here.x - spot.x, here.z - spot.z).length() < 1.0:
			var at := _main_window_aside(spot)
			_me.teleport(at)
			if _fps_on:
				var to := StoreInterior.queue_at(0, 0) - at
				_me.set_fps(true, atan2(-to.x, -to.z))
	_lorna_had_main = hers


## Day = first person inside the store; night = third person outside. `move` teleports the local player.
func _apply_phase(move: bool) -> void:
	if not is_instance_valid(_me) or _in_memory:
		return
	var day: bool = GameState.s.phase in ["day", "summary"]
	var idx := 0 if multiplayer.is_server() else 1
	var face := PI   # first person looks out of my window (the second player's tier-1 spot is beside it, not behind)
	if move:
		var k := WindowLines.player_window(GameState.s, Net.my_id())
		var at := StoreInterior.spawn_at(idx, k) if day else StoreInterior.night_exit() + Vector3(idx * 0.8, 0, 0)
		if day and k == 0 and StaffRules.serves_main(GameState.s):
			at = _main_window_aside(at)
		_me.teleport(at)
		if day:
			var to := StoreInterior.queue_at(0, k) - at
			face = atan2(-to.x, -to.z)
			if _fps_on:   # already in first person (the store was rebuilt around me): turn now
				_me.set_fps(true, face)
	_store_ui.show_store(true)
	_store.set_pet_mode([] if day else _players.get_children())
	var phase: String = GameState.s.phase
	if day or phase == "dawn":
		_bosses_out = 0
	Snd.music(self, Snd.track_for(phase, _bosses_out, CampaignRules.night_kind(GameState.s)))
	if phase == "night":
		_warm_up()
	if day and _fps_combat:
		_set_fps_combat(false)
	if day != _fps_on:
		_fps_on = day
		_me.set_fps(day, face)
		_rig.input_enabled = not day
		_sync_camera()
	_refresh_cursor()
	if _args.has("log"):   # online tests read the view each phase set up (the partner once kept the day view all night)
		_log_view("phase")


var _warmed_level := -1   # the graphics level the shaders were last warmed for


## At night start (and after a graphics level change, which swaps the full / lite shaders): draw one of
## everything tiny in front of the camera for two frames, so no pipeline compiles in the middle of a fight.
func _warm_up() -> void:
	if _warmed_level == _quality or not is_instance_valid(_rig) or _rig.camera == null or get_node_or_null("ShaderWarmup"):
		return
	_warmed_level = _quality
	var w := ShaderWarmup.new()
	w.name = "ShaderWarmup"
	add_child(w)
	w.start(_rig.camera, [_voxel_mat])


## A pet brought the ball back. Playing counts as a pat for the thrower (bond), up to the daily limit.
func _on_pet_fetched(pid: String, thrower: Node3D) -> void:
	if thrower != _me:
		return
	_store_ui.toast("%s brought the ball back! Good girl!" % PetRules.PETS[pid].name if pid != "cat" else "Muning brought the ball back. A cat that fetches!", Color("ff9cc2"))
	if int(GameState.s.get("pets", {}).get(pid, {}).get("today", 99)) < PetRules.PETS_PER_DAY:
		GameState.request("pet", [pid])


## Z outside: throw a ball the way you face; it lands short of walls, on the ground. Every peer sees it.
func _throw_ball() -> void:
	var yaw: float = _me.get("aim_yaw") if _me.get("aim_yaw") != null else _me.rotation.y
	var from := _me.global_position + Vector3(0, 1.3, 0)
	var to := PetLife.throw_point(from, yaw)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [_me.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		to = Vector3(hit.position) - (to - from).normalized() * 0.6
	var down := PhysicsRayQueryParameters3D.create(to + Vector3(0, 2, 0), to - Vector3(0, 30, 0), 1)
	down.exclude = [_me.get_rid()]
	var g := space.intersect_ray(down)
	to.y = float(g.position.y) if not g.is_empty() else _me.global_position.y
	throw_ball.rpc(from, to)


@rpc("any_peer", "call_local", "reliable")
func throw_ball(from: Vector3, to: Vector3) -> void:
	var who := multiplayer.get_remote_sender_id()
	if who == 0:
		who = multiplayer.get_unique_id()
	var thrower := _players.get_node_or_null(str(who)) as Node3D
	if thrower:
		_store.throw_ball(from, to, thrower)


# ------------------------------------------------------------------ pets (PetCodec, docs/NETCODE.md "Pets")
const PET_SEND_EVERY := 0.125   # s: 8 states a second (they walk slowly; NetInterp fills in between)
var _pet_send_t := 0.0
var _pet_log_sec := 0   # the wall-clock second of the last PETS line: both screens log on the same tick


## Host: every pet's state to the guests. Everyone (--log): a PETS line a second, to compare the two screens.
func _sync_pets(delta: float) -> void:
	_pet_send_t += delta
	var send := _pet_send_t >= PET_SEND_EVERY and multiplayer.is_server() and not multiplayer.get_peers().is_empty()
	var log := _args.has("log") and int(Time.get_unix_time_from_system()) != _pet_log_sec
	if not send and not log:
		return
	var live: Array = _store.pets().filter(func(p: PetActor) -> bool: return not p.showroom and p.mode != "posed")
	if send:
		_pet_send_t = 0.0
		if not live.is_empty():
			_pets_state.rpc(PetCodec.encode(Time.get_ticks_msec(), live.map(func(p: PetActor) -> Dictionary: return p.net_snapshot())))
	if log:
		_pet_log_sec = int(Time.get_unix_time_from_system())
		var parts := []
		for p: PetActor in live:
			parts.append("%s %.2f,%.2f yaw %.2f head %.2f" % [p.pid, p.global_position.x, p.global_position.z, p.global_rotation.y,
				p._head.rotation.y if p._head else 0.0])
		if not parts.is_empty():
			print("PETS %.2f %s" % [Time.get_unix_time_from_system(), " | ".join(parts)])


@rpc("authority", "call_remote", "unreliable_ordered")
func _pets_state(data: PackedByteArray) -> void:
	var d := PetCodec.decode(data)
	if d.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	for st: Dictionary in d.pets:
		var pet := _store._pets.get(st.pid) as PetActor
		if pet:
			pet.net_state(float(d.t) / 1000.0, now, st)


## Guest -> host: I patted this pet (the bond goes through GameState "pet"; this is the pet's own reaction).
@rpc("any_peer", "call_remote", "unreliable")
func _pet_patted(pid: String) -> void:
	if multiplayer.is_server() and _players.has_node(str(multiplayer.get_remote_sender_id())):
		_store.pet_love(pid)


## Guest -> host: the call key. Only near the caller (a guest cannot send the pets across the map).
@rpc("any_peer", "call_remote", "reliable")
func _pets_come(to: Vector3) -> void:
	var p := _players.get_node_or_null(str(multiplayer.get_remote_sender_id())) as Node3D
	if multiplayer.is_server() and p and to.is_finite() and to.distance_to(p.global_position) < 3.0:
		_store.call_pets(to)


var _cam_goal: Camera3D       # the camera the view is on, or blending to
var _cam_tween: Tween
var _story: StoryDirector
var _cutscene_cam: Camera3D   # FinalScene's shot camera while it runs


## The camera the view should be on, decided in one place. User test 2026-11-27 round 6: after the forest the
## guest sat on a solid screen in third person with her gun out during the memory, because leaving her
## first-person fight blended the view back to the town camera after the memory stage had taken it.
## A story scene wins, then a cutscene, then first person (the store or a fight), else the overhead rig.
func _wanted_camera() -> Camera3D:
	if _in_memory:
		return _ch_stage.cam if _ch_stage.visible else _mem_stage.cam
	if is_instance_valid(_cutscene_cam):
		return _cutscene_cam
	if is_instance_valid(_me) and (_fps_on or _fps_combat):
		return _me.fps_cam
	return _rig.camera


## Put the view on _wanted_camera(): a short blend, or a cut. Nothing else makes a world camera current.
func _sync_camera(blend := true) -> void:
	var cam := _wanted_camera()
	if cam == null:
		return
	var from := get_viewport().get_camera_3d()
	if cam == _cam_goal and (from == cam or (_cam_tween != null and _cam_tween.is_running())):
		return   # already there, or on the way
	_cam_goal = cam
	if _cam_tween != null:
		_cam_tween.kill()
		_cam_tween = null
	if not blend or from == null or from == cam:
		cam.make_current()
		return
	if _blend_cam == null:
		_blend_cam = Camera3D.new()
		_blend_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_blend_cam)
	var start := from.global_transform
	var start_fov := from.fov
	_blend_cam.global_transform = start
	_blend_cam.fov = start_fov
	_blend_cam.attributes = null
	_blend_cam.make_current()
	_cam_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The goal is read from _cam_goal, never captured: quitting to the title frees the player and their camera
	# in the middle of a blend.
	_cam_tween.tween_method(func(t: float) -> void:
		if is_instance_valid(_cam_goal):
			_blend_cam.global_transform = start.interpolate_with(_cam_goal.global_transform, t)
			_blend_cam.fov = lerpf(start_fov, _cam_goal.fov, t), 0.0, 1.0, 0.9)
	_cam_tween.tween_callback(func() -> void:
		if is_instance_valid(_cam_goal):
			_cam_goal.make_current()
			_log_view("blend"))


## --log: what the view is (online tests read it: the partner once kept the day view all night, and once sat
## on the town camera during a memory).
func _log_view(why: String) -> void:
	if not _args.has("log") or not is_instance_valid(_me):
		return
	var cur := get_viewport().get_camera_3d()
	print("VIEW %s phase=%s store_fp=%s fight_fp=%s memory=%s cam=%s pos=%s" % [why, GameState.s.phase, _fps_on,
		_fps_combat, _in_memory, cur.name if cur else "none", _me.global_position.snapped(Vector3.ONE * 0.1)])


## FinalScene's shot camera takes the view (a cut) while it runs; null hands the view back with a blend.
func set_cutscene_camera(cam: Camera3D) -> void:
	_cutscene_cam = cam
	_sync_camera(cam == null)


## Called by the local player when clicking something in the store.
func store_interact(kind: String, pid: String) -> void:
	var s := GameState.s
	if is_instance_valid(_me) and kind in ["shelf", "crate", "tray", "window", "fridge", "pet", "staff"]:
		if _me.fp_arms and kind != "pet":   # a pet gets the stroke below instead
			_me.fp_arms.reach(_me.hover_point)
		_me.reach_anim.rpc(_me.hover_point)   # the partner sees the arm go out too
	var carrying: String = s.carrying.get(str(Net.my_id()), "")
	if kind in ["tray", "window"] and pid != "" and not WindowLines.owns(s, Net.my_id(), int(pid)):
		_store_ui.toast(_store_ui.not_my_window(int(pid)), Color("fff4d6"))
		return
	match kind:
		"shelf":
			if carrying == pid:
				GameState.request("stock", [pid])
			elif carrying == "":
				GameState.request("take", [pid])
		"crate":
			if carrying == pid:   # the same box back onto its shelf: lifting it is cancelled
				GameState.request("put_back", [pid])
			elif Catalog.info(pid).unlock_day <= int(s.day):
				GameState.request("grab", [pid])
		"tray":
			var my_tray: Dictionary = WindowLines.view(s, Net.my_id()).tray
			if not my_tray.is_empty():
				GameState.request("return", [my_tray.keys().back()])
		"window":
			GameState.request("handover")
		"fridge":
			_store.toggle_fridge()
		"plush":
			_plush.use(pid)
		"staff":
			if pid == "tindera":
				GameState.request("tindera_toggle", [StaffRules.tindera_on(s)])
			elif WindowLines.CASHIERS.has(pid):   # take her window and serve it, or give it back
				GameState.request("take_window", [pid, int(s.get("took", {}).get(pid, 0)) == Net.my_id()])
			elif pid == "manager":
				_store_ui.toast("Ma'am Cora: \"I order stock every morning. Keep the shelves full, hija!\"", Color("c9f2b0"))
			else:
				var info: Dictionary = StaffRules.STAFF.get(pid, {})
				_store_ui.toast("%s: \"%s\"" % [info.get("name", ""), info.get("desc", "")], Color("8fd3ff"))
		"pet":
			if str(GameState.s.get("treat_hold", {}).get(str(Net.my_id()), "")) != "":
				GameState.request("give_treat", [pid])
				return
			var pet: Node3D = _store._pets.get(pid)
			if pet and not ReactionRules.in_reach(_me.global_position, pet.global_position):
				_store_ui.toast("Get closer to pet %s." % PetRules.PETS[pid].name, Color("fff4d6"))
				return
			if pet and _me.fp_arms:
				_me.fp_arms.stroke(pet.global_position + Vector3(0, 0.45, 0))
			if not _store.pet_love(pid):
				_store_ui.toast("%s is grumpy from all the pats. Give them a minute!" % PetRules.PETS[pid].name, Color("ffb3a8"))
				return
			if not multiplayer.is_server():
				_pet_patted.rpc_id(1, pid)   # the host's pet feels it (it runs the pet: hearts, a pause, grumpiness)
			GameState.request("pet", [pid])
		"pet_wear":   # right-click a pet: its panel (showroom, name, accessories, pose, talent, tricks, grooming)
			_store_ui.open_pet_panel(pid)
		"partner":
			var other := _players.get_node_or_null(pid) as Node3D
			if other and _me.pat(other) == "far":
				_store_ui.toast("Get closer to pat your partner.", Color("fff4d6"))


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
	if _see_ray == null:
		_see_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, TownBuilder.OCCLUDER_LAYER)
	_see_t -= dt
	var ray_due := _see_t <= 0.0
	if ray_due:
		_see_t = 0.05
	# First person (store hours or the optional night/forest view): no x-ray, you are the camera. Nor while
	# another camera renders (a cutscene): the hole would be cut where the player sits on the rig's screen.
	var first := _fps_on or _fps_combat or get_viewport().get_camera_3d() != cam
	for k in 2:
		if first:
			_hide_strength[k] = 0.0
		var w := 0.0
		var uv := Vector2.ZERO
		var depth := 0.0
		if k < positions.size():
			var p := positions[k] + Vector3(0, 1.0, 0)
			# In the forest anything tall in front of a player fades (trees have no occluder boxes).
			var in_forest: bool = GameState.s.get("phase", "") == "expedition"
			if ray_due:   # the x-ray test runs 20 times a second; the fade easing below still runs every frame
				_see_ray.from = cam.global_position
				_see_ray.to = p
				_see_hidden[k] = not space.intersect_ray(_see_ray).is_empty()
			var hidden: bool = not first and (in_forest or _see_hidden[k])
			_hide_strength[k] = move_toward(_hide_strength[k], 1.0 if hidden else 0.0, dt * 4.0)
			w = _hide_strength[k]
			uv = cam.unproject_position(p) / vp
			depth = -(view * p).z
		else:
			_hide_strength[k] = 0.0
		t.append(Vector4(uv.x, uv.y, depth, w))
	if t != _see_last:   # only push the shader parameter when something moved or faded
		_see_last = t
		_voxel_mat.set_shader_parameter("targets", t)
		if _exp and _exp.visible:
			_exp.mat.set_shader_parameter("targets", t)
	elif _exp and _exp.visible and not _see_exp_synced:
		_exp.mat.set_shader_parameter("targets", t)
	_see_exp_synced = _exp != null and _exp.visible


func _toggle_full_map() -> void:
	_fullmap.visible = not _fullmap.visible
	_refresh_cursor()


func skip_prep() -> void:
	_night.skip_prep()


## Build mode is always the overhead view with a free mouse cursor and a tower hologram under it (user: "when im
## building mode in night there should be mouse and there should be hologram"): from first person it steps
## back to the overhead view, and returns to first person when building ends.
func set_build_mode(on: bool) -> void:
	var can: bool = on and GameState.s.phase in ["night", "dawn"] and is_instance_valid(_me) and not _fps_on
	if can and _fps_combat:
		_fps_before_build = true
		_set_fps_combat(false, true)
	_build_mode = can
	_tower_ui.set_build_mode(_build_mode)
	if is_instance_valid(_me):
		_me.build_mode = _build_mode
	_refresh_cursor()
	# No hologram picked for the player (user: "dont equip hologram of a tower i will click pods ... myself"):
	# a pad clicked, or a hotbar slot, chooses one.
	if not _build_mode:
		_towers.select(-1)
		_set_holo("")
		if _fps_before_build:
			_fps_before_build = false
			_set_fps_combat(true, true)
	_store_ui.show_mode(_build_mode, GameState.s.phase == "night")


func _input(event: InputEvent) -> void:
	if not _in_game:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return   # typing (the capsule letter, a name): keys are letters, not game controls
	if _in_memory:
		return   # a story scene reads its own keys (MemInput): no build, ride, lock or pet keys under it
	if Cutscene.is_playing():
		return
	# Named actions (Game.KEYS), so the touch controls and a gamepad reach the same moves as the keyboard.
	var esc: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE
	if event.is_action_pressed("build"):
		if GameState.s.phase in ["night", "dawn"]:
			set_build_mode(not _build_mode)
		elif GameState.s.phase == "expedition":
			_store_ui.toast("Nothing to build in the forest: fight or explore.", Color("fff4d6"))
		get_viewport().set_input_as_handled()
	elif esc and _holo_type != "":
		_set_holo("")
		get_viewport().set_input_as_handled()
	elif esc and _build_mode:
		set_build_mode(false)
		get_viewport().set_input_as_handled()
	elif _build_mode and _slot_pressed(event) >= 0:
		_hotbar_slot(_slot_pressed(event))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ride") and not _fps_on and VehicleRules.best(GameState.s) != "":
		GameState.request("ride")
	elif event.is_action_pressed("lock") and not _build_mode and _fps_combat and is_instance_valid(_me):
		_me.toggle_lock()   # first person only: in third person the right mouse button locks (Player._rmb_lock)
	elif event.is_action_pressed("lock_next") and is_instance_valid(_me) and _me.lock_chain:
		_me.lock_next()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skip") and GameState.s.phase == "night":
		GameState.request("skip_prep")   # build phase: start now; fight: call the next wave early
	elif event.is_action_pressed("speed") and GameState.s.phase == "night":
		GameState.request("speed", [int(GameState.s.get("night", {}).get("speed", 1))])
	elif event.is_action_pressed("loadout") and is_instance_valid(_store_ui) and not _store_ui.has_modal():
		_store_ui.open_loadout()   # the tower loadout screen (by day and in the build phase)
	elif event.is_action_pressed("bag") and is_instance_valid(_store_ui) and not _in_memory:
		_store_ui.toggle_inventory()   # the bag, any time
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("treat") and is_instance_valid(_me):
		next_treat()
	elif event.is_action_pressed("ball") and is_instance_valid(_me) and GameState.s.phase != "day" and not _in_memory and not _build_mode:
		_throw_ball()
	elif event.is_action_pressed("pets") and is_instance_valid(_me) and GameState.s.phase != "day":   # C is the dash
		if _store.call_pets(_me.global_position) > 0:
			_store_ui.toast("Here, girls! Come!", Color("fff4d6"))
			if not multiplayer.is_server():
				_pets_come.rpc_id(1, _me.global_position)   # the host runs the pets
	elif event.is_action_pressed("view"):
		toggle_view()
	elif event.is_action_pressed("map"):
		_toggle_full_map()
	elif esc and _fullmap.visible:
		_toggle_full_map()
		get_viewport().set_input_as_handled()
	elif _build_mode and event is InputEventMouseButton and event.pressed:
		# Clicks on buttons and the hotbar belong to the UI, not the world.
		if get_viewport().gui_get_hovered_control() != null or _store_ui.combat.hotbar_has_point(event.position):
			return
		if _holo_type != "":
			if event.button_index == MOUSE_BUTTON_LEFT:
				# Where the click is: a tap jumps the pointer, so the hologram may still be under the last one.
				_update_holo(event.position)
				if Touch.active and _holo_pad >= 0 and _holo_pad != _holo_armed:
					# Touch: the first tap shows the tower on the pad (its reach, its cost colour); the second builds.
					_holo_armed = _holo_pad
					_store_ui.toast("Tap again to build here.", Color("fff4d6"))
				elif _holo_pad >= 0:
					_holo_armed = -1
					GameState.request("build", [_holo_pad, _holo_type])
					if int(GameState.s.money) < TowerRules.build_cost(_holo_type) * 2:
						_set_holo("")
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_set_holo("")
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hit := _towers.pick(_rig.camera, event.position)
			if hit.kind != "":
				_towers.select(hit.pad)
				get_viewport().set_input_as_handled()
			elif Touch.active:
				_towers.select(-1)   # a phone has no right click: a tap on open ground closes the panel
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_towers.select(-1)


## Which hotbar slot (0..4) this event presses ("slot_1".."slot_5": keys 1-5, the touch build bar), or -1.
static func _slot_pressed(event: InputEvent) -> int:
	for i in 5:
		if event.is_action_pressed("slot_%d" % (i + 1)):
			return i
	return -1


## K: hold the next pet treat you have (after the one held now), or keep the one held.
func next_treat() -> void:
	var held := str(GameState.s.get("treat_hold", {}).get(str(Net.my_id()), ""))
	var order: Array = PetRules.TREAT_ORDER
	var next := ""
	for k in range(order.find(held) + 1, order.size()):
		if PetRules.treats(GameState.s, order[k]) > 0:
			next = order[k]
			break
	GameState.request("hold_treat", [next if next != "" else held])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("shutter") and _in_game and GameState.s.phase == "day":
		_store_ui.request_shutter()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			set_quality((_quality + 1) % GraphicsQuality.NAMES.size())   # F3 cycles the levels (not saved)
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
	_sky_mat = sky_mat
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
	# The mist over the paths (FogRules, _town_mist_step): plain distance fog, so it reaches the caves 45+ m
	# out on every graphics level (the volumetric haze above is High and Ultra only, and stops at 80 m).
	env.fog_enabled = false
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.0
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
## Apply a graphics level (GraphicsQuality): effects, render scale, shadows, depth of field and grass.
## MSAA stays off at every level: with SSAO/SSIL it left black jagged streaks on silhouettes; FXAA instead.
func set_quality(level: int) -> void:
	_quality = GraphicsQuality.clamp_level(level)
	var q := GraphicsQuality.info(_quality)
	GraphicsQuality.apply_all(_env, get_viewport(), get_node("Sun") as DirectionalLight3D, _quality)
	if _rig and _rig.camera:
		if q.dof and _rig.camera.attributes == null and _dof_attrs:
			_rig.camera.attributes = _dof_attrs
		elif not q.dof and _rig.camera.attributes:
			_dof_attrs = _rig.camera.attributes
			_rig.camera.attributes = null
	GfxGlobals.set_level(_quality)   # shaders' cheap paths on Smooth (global uniform gfx_level)
	GrassField.set_fade_end(float(q.grass_fade))   # before the rebuilds below, which read it
	Outskirts.set_view(float(q.far))   # how far the hills are drawn, and which far chunks cast shadows
	if _grass_stream and _grass_stream.has_method("set_quality"):
		_grass_stream.set_quality(float(q.grass), float(q.grass_radius))
	for n in ["Grass", "LotGrass"]:
		var g := get_node_or_null(n)
		if g and g.has_method("set_density"):
			g.set_density(float(q.grass))
	_warmed_level = -1   # the shaders changed: warm them again at the next night (or now, if it is night)
	if is_instance_valid(_me) and GameState.s.get("phase", "") == "night":
		_warm_up()


## Shake the local camera if `at` is within `radius` of the local player (amount scales with distance).
func shake_at(at: Vector3, amount: float, radius := 12.0) -> void:
	if not is_instance_valid(_me):
		return
	var d := at.distance_to(_me.global_position)
	if d < radius:
		_rig.shake(amount * (1.0 - d / radius))


## The local third-person camera (players use it for camera-relative controls).
func rig() -> CameraRig:
	return _rig


# ------------------------------------------------------------------ shots (docs/NETCODE.md "Shots", ShotCodec)
# User test 2026-11-27 round 6: with many creatures the guest saw none of her own bullets and no hit feedback,
# and lagged. Each pellet used to be a replicated node. Now the shooter draws its rounds at once, the host
# simulates the damaging ones locally, the other screens get one small unreliable message a shot, and the
# shooter gets small hit confirmations.

var _pellet_rng := RandomNumberGenerator.new()
var _hits_out := {}           # host: shooter peer -> [[at, dmg, zone, killed, seed], ...] waiting for this frame's send
var _shot_sent := {}          # guest: seed -> ms the shot left (for the confirmation's delay in SHOTS lines)
var _shot_stats := {"fired": 0, "tracers": 0, "confirms": 0, "delay_ms": 0, "fx_in": 0}
var _shot_log_t := 0.0


## The local player pulls the trigger (Player._weapons). The seed picks the pellet pattern, so the rounds
## drawn here are the ones the host simulates.
func fire(origin: Vector3, dir: Vector3, gun: String) -> void:
	var seed := _pellet_rng.randi() & 0xffff
	if multiplayer.is_server():
		_host_shoot(Net.my_id(), origin, dir, gun, seed)
		return
	_spawn_rounds(Net.my_id(), origin, dir, gun, _gun_level(gun), seed, true)   # my own rounds, this frame
	_shot_stats.fired += 1
	_shot_stats.tracers += 1
	_shot_sent[seed] = Time.get_ticks_msec()
	request_shoot.rpc_id(1, origin, dir, gun, seed)


## Guest -> host: a shot. Reliable: a lost one would be a shot that drew a round on her screen and did nothing.
@rpc("any_peer", "call_remote", "reliable")
func request_shoot(origin: Vector3, dir: Vector3, gun: String, seed: int) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	var p := _players.get_node_or_null(str(sender)) as Node3D
	if p == null or not dir.is_finite() or dir.length() < 0.5 or not origin.is_finite() 			or origin.distance_to(p.global_position) > 3.0:
		return
	_host_shoot(sender, origin, dir.normalized(), gun, seed & 0xffff)


## Host: the damaging rounds (gun and level from the host's own state: never the sender's word), and the shot
## for every screen but the shooter's.
func _host_shoot(shooter: int, origin: Vector3, dir: Vector3, gun: String, seed: int) -> void:
	if not GameState.s.get("guns", {}).has(gun):
		gun = "pistol"
	var lv := _gun_level(gun)
	_spawn_rounds(shooter, origin, dir, gun, lv, seed, false)
	var data := ShotCodec.encode_shot(shooter, origin, dir, gun, lv, seed)
	for pid in multiplayer.get_peers():
		if pid != shooter:
			_shot_fx.rpc_id(pid, data)


func _gun_level(gun: String) -> int:
	return int(GameState.s.get("guns", {}).get(gun, {"level": 1}).get("level", 1))


func _spawn_rounds(shooter: int, origin: Vector3, dir: Vector3, gun: String, lv: int, seed: int, fx: bool) -> void:
	var st := BlessRules.gun(GameState.s, shooter, GunRules.stats(gun, lv))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for d in GunRules.spread_dirs(dir, int(st.pellets), float(st.spread), rng):
		var b := Bullet.create(origin, d, shooter, int(st.dmg), int(st.pierce), gun, lv)
		b.fx = fx
		b.seed = seed
		_bullets.add_child(b)


## Host -> another screen: someone's shot, drawn as cosmetic rounds. Unreliable: a late shot is no use.
@rpc("authority", "call_remote", "unreliable")
func _shot_fx(data: PackedByteArray) -> void:
	var s := ShotCodec.decode_shot(data)
	if s.is_empty() or int(s.shooter) == Net.my_id():
		return
	_shot_stats.fx_in += 1
	_spawn_rounds(int(s.shooter), s.origin, s.dir, str(s.gun), int(s.level), int(s.seed), true)


## Host: a damaging round of `shooter` (a guest) hit. Batched: one packet per frame and shooter.
func confirm_hit(shooter: int, seed: int, at: Vector3, dmg: int, zone: String, killed: bool) -> void:
	if not multiplayer.get_peers().has(shooter):
		return   # a tower, a pet or a player who just left
	if _hits_out.is_empty():
		_send_hits.call_deferred()
	if not _hits_out.has(shooter):
		_hits_out[shooter] = []
	_hits_out[shooter].append([at, dmg, zone, killed, seed])


func _send_hits() -> void:
	for shooter: int in _hits_out:
		var hits: Array = _hits_out[shooter]
		while not hits.is_empty():   # (more than ShotCodec.MAX_HITS in one frame go in a second packet)
			_hits.rpc_id(shooter, ShotCodec.encode_hits(hits))
			hits = hits.slice(ShotCodec.MAX_HITS)
	_hits_out.clear()


## Host -> the shooter: my rounds that landed: the hit marker and the damage number.
@rpc("authority", "call_remote", "unreliable")
func _hits(data: PackedByteArray) -> void:
	var now := Time.get_ticks_msec()
	for h: Array in ShotCodec.decode_hits(data):
		_shot_stats.confirms += 1
		if _shot_sent.has(int(h[4])):
			_shot_stats.delay_ms = now - int(_shot_sent[int(h[4])])
		if is_instance_valid(_me):
			_me.mark_hit(str(h[2]), bool(h[3]))
		HitPopup.show(self, ("HEAD %d" % int(h[1])) if str(h[2]) == "head" else str(h[1]), h[0])


## --log, the guest: one SHOTS line every 5 s while shooting (online tests read it: rounds drawn the frame the
## trigger was pulled, confirmations and how long the last one took).
func _log_shots(delta: float) -> void:
	_shot_log_t += delta
	if _shot_log_t < 5.0:
		return
	_shot_log_t = 0.0
	var now := Time.get_ticks_msec()
	for k in _shot_sent.keys():
		if now - int(_shot_sent[k]) > 3000:
			_shot_sent.erase(k)
	if _args.has("log") and (_shot_stats.fired > 0 or _shot_stats.fx_in > 0):
		print("SHOTS fired %d, own rounds drawn at once %d, partner shots drawn %d, hit confirmations %d (last %d ms after its shot)" % [
			_shot_stats.fired, _shot_stats.tracers, _shot_stats.fx_in, _shot_stats.confirms, _shot_stats.delay_ms])
	_shot_stats = {"fired": 0, "tracers": 0, "confirms": 0, "delay_ms": 0, "fx_in": 0}


## Ipo-ipo (V): the player spins with the walis or bolo and hits every creature around them, with knockback.
@rpc("any_peer", "call_local", "reliable")
func request_melee(origin: Vector3, dir: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	var enemies := get_node_or_null("Enemies")
	var ms := GunRules.melee_stats(GameState.s)
	if enemies:
		for e in enemies.get_children():
			if e.has_method("apply_hit") and GunRules.in_whirl(origin, e.global_position, ms):
				e.apply_hit(int(ms.dmg), sender, origin, true)
	_melee_fx.rpc(origin, dir, float(ms.range), sender, ms.color)


## Kidlat (host): the caster's marked spot `aim` is struck after the cast's wind-up, `bolts` times at the
## skill's level. The host holds the cooldown per caster and the reach from the caster's own body, so a
## repeated or forged request strikes nothing extra.
var _kidlat_ready := {}   # peer -> msec when that caster may strike again


@rpc("any_peer", "call_local", "reliable")
func request_kidlat(aim: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	var caster := _players.get_node_or_null(str(sender)) as Node3D
	if caster == null or not GunRules.has_kidlat(GameState.s):
		return
	var lv := SkillRules.level(GameState.s, "kidlat")
	var st := SkillRules.stats_at("kidlat", lv)
	var now := Time.get_ticks_msec()
	if now < int(_kidlat_ready.get(sender, 0)):
		return
	_kidlat_ready[sender] = now + int((float(st.cd) - 0.5) * 1000.0)   # half a second of slack for frame timing
	var from := caster.global_position
	var flat := Vector3(aim.x - from.x, 0, aim.z - from.z)
	if flat.length() > float(st.range) + 1.0:
		aim = from + flat.normalized() * float(st.range)
		aim.y = from.y
	_kidlat_cast_fx.rpc(sender)
	for b in int(st.bolts):
		get_tree().create_timer(SkillRules.CAST_WINDUP + b * SkillRules.BOLT_GAP).timeout.connect(_kidlat_strike.bind(aim, sender, lv, b))


## Every peer but the caster (who already moved): the caster's arm goes up and throws the bolt down.
@rpc("authority", "call_local", "reliable")
func _kidlat_cast_fx(who: int) -> void:
	var p := _players.get_node_or_null(str(who))
	if p and p.has_method("cast_kidlat") and not p.is_multiplayer_authority():
		p.cast_kidlat()


## Host: one strike on `aim`: every creature within the strike radius, then the leaps.
func _kidlat_strike(aim: Vector3, sender: int, lv: int, bolt: int) -> void:
	var st := SkillRules.stats_at("kidlat", lv)
	var enemies := get_node_or_null("Enemies")
	var list: Array = []
	var pos: Array = []
	if enemies:
		for e in enemies.get_children():
			if e.visible and e.get("health") and not e.health.is_dead():
				list.append(e)
				pos.append(e.global_position)
	var pts := PackedVector3Array()
	for i in SkillRules.kidlat_targets(aim, pos, st):
		var e: Node3D = list[i]
		pts.append(e.aim_point())
		e.apply_status("freeze", 0.0, float(st.stun))
		e.apply_hit(int(st.dmg), sender, e.global_position + Vector3(0, 1, 0), true)
	if _args.has("log"):
		print("KIDLAT lv%d bolt %d struck %d" % [lv, bolt, pts.size()])
	_kidlat_fx.rpc(aim, pts, lv, bolt)


## Every peer: a jagged bolt from the sky onto the marked spot (as thick as the level is wide), arcs from it
## to every creature it hit, a ring of light across the strike radius, the flash and thunder; the colour
## and how long it lingers come with the level.
@rpc("authority", "call_local", "unreliable")
func _kidlat_fx(aim: Vector3, pts: PackedVector3Array, lv := 1, bolt := 0) -> void:
	var st := SkillRules.stats_at("kidlat", lv)
	var c: Color = st.color
	var linger := float(st.linger)
	var w := float(st.width)
	var ground := pts[0] if not pts.is_empty() else aim + Vector3(0, 0.2, 0)
	var root := Node3D.new()
	add_child(root)
	var sky := ground + Vector3(randf_range(-1.5, 1.5), 16.0, randf_range(-1.5, 1.5))
	var arcs: Array = []   # out to each creature struck
	for p in pts:
		if p.distance_to(ground) > 0.3:
			arcs.append(TowerRules.bolt_points(ground, p, randi()))
	var ring := FxKit.ground("kidlat", c, float(st.radius))
	ring.position = aim + Vector3(0, 0.12, 0)
	var parts := [FxKit.bolt([TowerRules.bolt_points(sky, ground, randi(), 12)], c, 0.7 * w), FxKit.bolt(arcs, c, 0.4 * w), ring]
	for part in parts:
		root.add_child(part)
	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 9.0
	light.omni_range = 10.0 + float(st.radius) * 2.0
	root.add_child(light)
	light.global_position = ground + Vector3(0, 2.0, 0)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(k: float) -> void:
		for part in parts:
			FxKit.at(part, k), 0.0, 1.0, linger)
	tw.tween_property(light, "light_energy", 0.0, linger)
	tw.chain().tween_callback(root.queue_free)
	Snd.play(self, "zap", ground, 4.0)
	Snd.play(self, "boom", ground, -4.0 if bolt == 0 else -9.0)
	if is_instance_valid(_me) and _me.global_position.distance_to(ground) < 18.0:
		_rig.shake(0.22 + 0.06 * lv)


## Test: once a creature is within 9 m (retrying every 0.5 s), open the Kidlat aim mode with the marker on
## it, hold 1.2 s (shot _aim), then cast; with --shot, burst-shoot the cast and strikes (_k0.._k3).
func _kidlat_test(tries: int) -> void:
	if tries <= 0 or not is_instance_valid(_me):
		return
	var en := get_node_or_null("Enemies")
	var pos: Array = []
	if en:
		for e in en.get_children():
			if e.visible:
				pos.append(e.global_position)
	var near := pos.filter(func(q): return (q as Vector3).distance_to(_me.global_position) < 9.0)   # close: in frame
	if near.is_empty():
		get_tree().create_timer(0.5).timeout.connect(_kidlat_test.bind(tries - 1))
		return
	set_build_mode(false)   # aim mode only runs in fight mode
	_me.kidlat_force = near[0]
	_me.kidlat_cd = 0.0
	_me.kidlat_aiming = true
	if _args.has("shot"):
		get_tree().create_timer(1.0).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_aim.png")))
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if is_instance_valid(_me):
			_me.kidlat_track()
			_me.kidlat_cast()
			_me.kidlat_force = Vector3.INF
		if _args.has("shot"):
			for i in 4:
				get_tree().create_timer(0.12 + i * 0.22).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_k%d.png" % i))))


## A thrown tsinelas (host): it smacks the first creature on its line (damage and a short stun).
@rpc("any_peer", "call_local", "reliable")
func request_throw(origin: Vector3, dir: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	var enemies := get_node_or_null("Enemies")
	var list: Array = []
	var pos: Array = []
	if enemies:
		for e in enemies.get_children():
			if e.visible and not e.get("flyer") and e.get("health") and not e.health.is_dead():
				list.append(e)
				pos.append(e.global_position)
	var ts := SkillRules.stats(GameState.s, "tsinelas")
	var i := GunRules.throw_hit(origin, dir, pos, ts)
	var end := origin + Vector3(dir.x, 0, dir.z).normalized() * float(ts.range)
	if i >= 0:
		var e: Node3D = list[i]
		end = e.global_position + Vector3(0, 1.0, 0)
		e.apply_status("freeze", 0.0, float(ts.stun))
		e.apply_hit(int(ts.dmg), sender, end, true)
	if _args.has("log"):
		print("THROW from %s hit=%s" % [origin.snapped(Vector3.ONE * 0.1), i >= 0])
	_throw_fx.rpc(origin, end, i >= 0, ts.color)


## Every peer: a rubber slipper (of the level's colour) spins through the air to where it lands (a smack if
## it hit).
@rpc("authority", "call_local", "unreliable")
func _throw_fx(from: Vector3, to: Vector3, hit: bool, tint := Color("3a7bd5")) -> void:
	var s := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.03, 0.3)
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	bm.material = m
	mi.mesh = bm
	s.add_child(mi)
	var strap := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.13, 0.05, 0.04)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color("f4f4f4")
	sb.material = sm
	strap.mesh = sb
	strap.position = Vector3(0, 0.03, 0.05)
	s.add_child(strap)
	add_child(s)
	s.global_position = from
	var t := from.distance_to(to) / 22.0
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "global_position", to, t)
	tw.tween_property(s, "rotation:y", TAU * 3.0, t)
	tw.chain().tween_callback(func() -> void:
		if hit:
			Snd.play(self, "thud", to, 2.0)
		s.queue_free())
	Snd.play(self, "take", from, -6.0)


@rpc("authority", "call_local", "unreliable")
func _melee_fx(origin: Vector3, dir: Vector3, reach := 3.6, who := 0, tint := Color(1.0, 0.96, 0.78)) -> void:
	Snd.play(self, "take", origin, 0.0)
	Snd.play(self, "zap", origin, -8.0)
	var p := _players.get_node_or_null(str(who))
	if p and p.has_method("whirl"):
		p.whirl()
	# The gust: wind ribbons spinning out to the reach, and a swirl of broom straws and leaves flung around.
	var gust := FxKit.ground("whirl", tint, reach)
	add_child(gust)
	gust.global_position = origin + Vector3(0, 0.3, 0)   # below eye level: first person sees it sweep out
	FxKit.play(gust, GunRules.WHIRL_SEC + 0.1)
	var cols := [Color("d9c27a"), Color("bfa15a"), Color("7fbf5a"), Color("e9dca8")]
	for i in 18:
		var bit := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, 0.28) if i % 3 else Vector3(0.16, 0.03, 0.12)
		var mm := StandardMaterial3D.new()
		mm.albedo_color = cols[i % cols.size()]
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.material = mm
		bit.mesh = bm
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bit)
		var a0 := float(i) / 18.0 * TAU
		var h := 0.2 + fmod(float(i) * 0.37, 0.75)
		var spin := func(k: float) -> void:   # around and out: a third of a turn while flying to the reach
			if is_instance_valid(bit):
				var a := a0 + k * 2.2
				var r := lerpf(1.1, reach, k)   # from arm's length out, never inside the first-person camera
				bit.global_position = origin + Vector3(cos(a) * r, h + sin(k * PI) * 0.3, sin(a) * r)
				bit.rotation = Vector3(k * 6.0, -a, 0)
				bit.scale = Vector3.ONE * (1.0 - k * 0.7)
		spin.call(0.0)
		var tw2 := bit.create_tween()
		tw2.tween_method(spin, 0.0, 1.0, GunRules.WHIRL_SEC + 0.12)
		tw2.tween_callback(bit.queue_free)


## Heal pulse: heals the caster and anyone within the level's radius.
@rpc("any_peer", "call_local", "reliable")
func request_heal(origin: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var st := SkillRules.stats(GameState.s, "heal")
	for p in _players.get_children():
		if p.global_position.distance_to(origin) < float(st.radius):
			p.heal_by.rpc_id(p.name.to_int(), int(st.amount))
	_heal_fx.rpc(origin, st.color, float(st.radius))


@rpc("authority", "call_local", "unreliable")
func _heal_fx(origin: Vector3, tint := Color("7ee081"), radius := 4.0) -> void:
	Snd.play(self, "chime", origin, 0.0)
	var bloom := FxKit.ground("heal", tint, radius)
	add_child(bloom)
	bloom.global_position = origin + Vector3(0, 0.12, 0)
	FxKit.play(bloom, 0.8)
	var sparks := FxKit.bits(tint.lightened(0.3), 16)
	add_child(sparks)
	sparks.global_position = origin + Vector3(0, 0.4, 0)
	FxKit.play(sparks, 0.7)


## Secret preview (capsule editor, title screen only): play memory chapter `ch` solo on a throwaway save,
## then return to the title. Nothing is saved to the real game and no reward is kept.
var _watching := 0
var _watch_save := ""   # the save path to go back to (a test run's is not the real one)


func watch_chapter(ch: int) -> void:
	if _in_game or not GameState.chapters.has(ch):
		return
	_watching = ch
	_watch_save = GameState.save_path
	GameState.save_path = "user://save_preview.dat"
	_start_solo(false)
	_after_terrain(func() -> void:
		get_tree().create_timer(1.0).timeout.connect(func() -> void: GameState.start_chapter(ch)))


func _end_watch() -> void:
	_watching = 0
	Game.set_meta("watched", true)   # the --watch test flag runs once, not again on the reloaded title
	Net.leave()
	GameState.s = StoreRules.new_game()
	GameState.save_path = _watch_save
	for end in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_preview.dat" + end))
	get_tree().reload_current_scene()


func _start_solo(continue_save := false) -> void:
	Net.solo()
	_enter_game("Solo")
	_add_player(1)
	GameState.begin(continue_save)


## The host screen (HostSetup: mode, difficulty, addresses to copy) before hosting; one at a time.
var _host_setup: HostSetup


func _open_host_setup(continue_save: bool) -> void:
	if _host_setup:
		return
	_host_setup = HostSetup.new()
	_host_setup.player_name = Game.my_name
	_host_setup.start.connect(func(mode: String, difficulty: String) -> void:
		Game.my_name = _host_setup.player_name
		_start_host(continue_save, difficulty, mode))
	_host_setup.back.connect(func() -> void:
		Net.close_online()   # not hosting after all: the port goes back down
		_close_host_setup())
	# The router is asked while the host picks a mode, so the code is usually ready by Start hosting. Version 1
	# plays on one network only (Net.LAN_ONLY): no router, no code.
	if not Net.LAN_ONLY:
		Net.prepare_online(str(_args.get("upnp-fake", "")))
	_host_setup.online = Net.online
	_host_setup.invite_code = Net.invite_code()
	_hud.add_child(_host_setup)


## The router answered the Host screen's question: show the invite code (or why there is none).
func _on_online_changed() -> void:
	if _host_setup:
		_host_setup.set_online(Net.online, Net.invite_code())


func _close_host_setup() -> void:
	if _host_setup:
		_host_setup.queue_free()
		_host_setup = null


## `difficulty`: the host screen's pick ("" keeps the save's own, as the --host test flag does).
func _start_host(continue_save := false, difficulty := "", mode := "campaign") -> void:
	# What the Join screen on the partner's device lists for this game (LanBeacon).
	Net.lan_info = func() -> Dictionary: return {"name": Game.my_name, "day": int(GameState.s.get("day", 0))}
	var err := Net.host()
	if err != OK:
		var why := "Could not host (port %d busy? Is another copy of the game hosting?)" % Net.DEFAULT_PORT
		_hud.set_menu_status(why)
		if _host_setup:
			_host_setup.failed(why)
		return
	var from_screen := _host_setup != null
	_close_host_setup()
	if not from_screen:   # the --host test flag: straight in
		_enter_host(continue_save, difficulty, mode)
		return
	# From the host screen: the server is already up (the partner may join meanwhile); the store opens when the
	# loading screen is done.
	_begin_loading("Opening the store...")
	_loading.finish("Ready! Your partner can join now.")
	_loading.done.connect(_enter_host.bind(continue_save, difficulty, mode), CONNECT_ONE_SHOT)


func _enter_host(continue_save: bool, difficulty: String, mode := "campaign") -> void:
	var ips := Net.local_addresses()
	var code := Net.invite_code()
	if Net.LAN_ONLY:
		var lan := Array(ips).filter(func(ip: String) -> bool: return Net.address_kind(ip) == "lan")
		var typed := (" (or types %s)" % lan[0]) if not lan.is_empty() else ""
		_enter_game("Hosting. Your partner taps your game on their Join screen" + typed)
	else:
		_enter_game("Hosting. Partner joins with  %s%s" % [("invite code %s   " % code) if code != "" else "", Net.describe_addresses(ips)])
	_add_player(1)
	if mode == "siege":   # the arcade mode: no save is read or written; the night opens a moment after the players stand in the world
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if _in_game:
				GameState.begin_siege(difficulty))
		return
	GameState.begin(continue_save)
	if difficulty != "" and DifficultyRules.set_level(GameState.s, difficulty) == "ok":
		GameState.touch()


## The loading screen (LoadingScreen: a sunset diorama with tips, then a glimpse of the creatures) between the
## menu and the game; one at a time. finish() on it starts the reveal; `done` opens the game.
var _loading: LoadingScreen
## Its own layer, over every HUD layer (the minimap, the top bar) but under the eye blink, so the iris that
## opens on the game covers the HUD too.
var _loading_layer: CanvasLayer


func _begin_loading(status: String) -> void:
	if _loading:
		_loading.status = status
		return
	_hud.backdrop.covered = true
	_loading = LoadingScreen.new()
	_loading.status = status
	_loading.done.connect(_end_loading)
	if _loading_layer == null:
		_loading_layer = CanvasLayer.new()
		_loading_layer.layer = 90
		add_child(_loading_layer)
	_loading_layer.add_child(_loading)


## The loading screen goes: its black fades away over whatever is under it (the game, or the join screen).
func _end_loading() -> void:
	if _loading:
		_loading.dismiss()
		_loading = null
		_hud.backdrop.covered = false


## Play solo from the title menu: through the loading screen (the --solo flag and tests go straight in).
func _start_solo_from_menu(continue_save := false) -> void:
	if _loading or _in_game:
		return
	_begin_loading("Opening the store...")
	_loading.finish("")
	_loading.done.connect(_start_solo.bind(continue_save), CONNECT_ONE_SHOT)


## Endless Siege from the title (solo). The night opens a moment after my player stands in the world.
func _start_siege_from_menu() -> void:
	if _loading or _in_game:
		return
	_begin_loading("The barangay is under siege...")
	_loading.finish("")
	_loading.done.connect(_start_siege, CONNECT_ONE_SHOT)


func _start_siege() -> void:
	Net.solo()
	_enter_game("Endless Siege")
	_add_player(1)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if _in_game:   # not if they left within that second
			GameState.begin_siege())


func _start_join(text: String) -> void:
	var a := Net.parse_join(text)
	if not a.ok:
		_hud.set_menu_status(a.error)
		if _join_setup:
			_join_setup.failed(a.error)
		return
	if Net.join(a.host, a.port, a.secret) != OK:
		_hud.set_menu_status("Could not start connection")
		if _join_setup:
			_join_setup.failed("Could not start the connection. Is the game already joined?")
		return
	_hud.set_menu_status("Connecting to your partner..." if a.code else "Connecting to %s ..." % a.host)
	if _join_setup:   # the loading screen covers the wait for the host
		_join_setup.visible = false
		_begin_loading("Connecting to your partner...")


## The join screen (JoinSetup: your name, the host's address) before joining; one at a time.
var _join_setup: JoinSetup


func _open_join_setup() -> void:
	if _join_setup:
		return
	_join_setup = JoinSetup.new()
	_join_setup.player_name = Game.my_name
	_join_setup.address = Game.last_address
	_join_setup.join.connect(func(address: String, player_name: String) -> void:
		Game.my_name = player_name
		Game.last_address = address
		_start_join(address))
	_join_setup.back.connect(_close_join_setup)
	_hud.add_child(_join_setup)


func _close_join_setup() -> void:
	if _join_setup:
		_join_setup.queue_free()
		_join_setup = null


func _on_connected() -> void:
	_close_join_setup()
	if _reconnect_try > 0:
		print("NET reconnected after %d tries" % _reconnect_try)
		_reconnect_try = 0
		_reconnect_overlay.visible = false
		_enter_game("Reconnected to partner")
		return
	if _loading:   # joined from the join screen: the game opens when the loading screen is done
		_loading.finish("Connected! Opening the store...")
		_loading.done.connect(func() -> void: _enter_game("Connected to partner"), CONNECT_ONE_SHOT)
		return
	_enter_game("Connected to partner")


func _enter_game(status: String) -> void:
	_in_game = true
	_minimap.visible = _minimap_wanted()   # a partner joining at closing time walks into the summary already open
	_hud.show_game(status)
	if DevMode.on():
		var dev := DevPanel.new()
		dev.in_game = true
		dev.action.connect(dev_action)
		dev.shown.connect(func(open: bool) -> void:
			if multiplayer.multiplayer_peer is OfflineMultiplayerPeer and not _pause.is_open():
				get_tree().paused = open   # solo: the night waits while the command center is up, as in the pause menu
			_refresh_cursor())
		add_child(dev)
		_dev_game = dev


## The command center on the title (developer mode): open any December day on the dev save.
var _dev_title: DevPanel
## And in a game: open, it is a menu (the cursor free, no phone controls over it; Esc or Back closes it).
var _dev_game: DevPanel


func _dev_open() -> bool:
	return is_instance_valid(_dev_game) and _dev_game.is_open()



func _open_dev_title() -> void:
	if is_instance_valid(_dev_title) or _loading or _in_game:
		return
	_dev_title = DevPanel.new()
	_dev_title.jump.connect(func(day: int, night: bool, host: bool) -> void:
		_dev_title.queue_free()
		GameState.save_path = DevRules.SAVE
		GameState.dev_start = {"day": day, "night": night}
		if host:
			_open_host_setup(false)
			if _host_setup:
				_host_setup.back.connect(_dev_reset)
		else:
			_start_solo_from_menu(false))
	add_child(_dev_title)


func _dev_test(k: String) -> void:
	var dev := get_children().filter(func(c: Node) -> bool: return c is DevPanel)
	match k:
		"dev-open-at":
			if not dev.is_empty():
				dev[0].toggle()
		"dev-skip-at":
			dev_action("skip", "")
		"dev-boss-at":
			dev_action("boss", "boss_kapre")
		"dev-clear-at":
			dev_action("clear", "")
		"dev-damage-at":
			dev_action("damage", "")


func _dev_reset() -> void:
	GameState.dev_start = {}
	GameState.save_path = "user://save.dat"


## Test flag (solo or host): --hire=WHO,.. hires staff; --staff-off=WHO,.. puts them on a day off.
func _test_hire() -> void:
	if not _args.has("hire"):
		return
	if not GameState.s.has("staff"):
		GameState.s.staff = {}
	for who in str(_args["hire"]).split(","):
		GameState.s.staff[who] = true
	if _args.has("staff-off"):
		for who in str(_args["staff-off"]).split(","):
			StaffRules.set_day_off(GameState.s, who, true)
	GameState.touch()


## The command center's buttons in a game (DevPanel), host only: skip what is on screen, call a boss in, coins.
func dev_action(what: String, arg: String) -> void:
	if not multiplayer.is_server():
		return
	var s: Dictionary = GameState.s
	match what:
		"money":
			s.money = int(s.get("money", 0)) + 1000
			GameState.touch()
		"clear":
			if s.phase == "night":
				_night.dev_clear()
		"damage":
			GameState.dev_damage = not GameState.dev_damage
		"boss":
			if s.phase == "night":
				var lanes: Array = s.get("night", {}).get("lanes", [])
				_night.force_intro = true
				_night._spawn(arg, str(lanes[0]) if not lanes.is_empty() else "south_w")
		"skip":
			match str(s.phase):
				"day":
					# The line goes home first, as a day's end waits for it to (they stood at the counter all night).
					s.queue.clear()
					for k in s.get("lines", {}):
						s.lines[k].clear()
					s.phase = "summary"
					GameState.request("continue")
				"summary", "dawn":
					GameState.request("continue")
				"night":
					_night._finish()
				"memory":
					GameState.dev_skip_memory()
				"expedition":
					GameState.request("go_home")


func _add_player(id: int) -> void:
	if _players.has_node(str(id)):
		return
	var p := PLAYER_SCENE.instantiate()
	p.name = str(id)
	p.position = SPAWNS[_players.get_child_count() % SPAWNS.size()]
	_players.add_child(p, true)
	if id == Net.my_id() and _args.has("bot"):
		p.bot = true
	if id != Net.my_id():
		p.arrived_now.connect(func() -> void:
			print("BREAD partner arrived: %d" % id)
			_store_ui.toast("%s joined the game ♥" % NameRules.shown(p.display_name, "Your partner"), Color("ff9ad5")))


func _on_peer_joined(id: int) -> void:
	if not multiplayer.is_server():
		return
	_add_player(id)
	_dummy.send_state_to(id)


func _on_peer_left(id: int) -> void:
	_feed.forget(id)
	var p := _players.get_node_or_null(str(id)) as Player
	if p and multiplayer.is_server():
		if p.arrived:
			var who := NameRules.shown(p.display_name, "Your partner")
			print("BREAD partner left: %d on_purpose=%s" % [id, Net.left_on_purpose(id)])
			if Net.left_on_purpose(id):
				_store_ui.toast("%s left the game." % who, Color("ffb3a8"))
			else:
				_store_ui.toast("%s lost the connection. Their place is kept for %d minutes." \
						% [who, int(GameState.AWAY_KEEP_SEC / 60.0)], Color("ffb3a8"))
		p.queue_free()


# --- Reconnecting (guest) ---
# User test 2026-11-27 round 6: a relay stall of a few seconds threw her back to the title, mid-night, and the
# game was over for her. A dropped link now reconnects by itself to the same host: up to RECONNECT_TRIES joins,
# RECONNECT_GAP_SEC apart, about two minutes in all, inside the host's AWAY_KEEP_SEC (3 min) hold on her place
# (GameState._away), and longer than the host takes to notice the old link is gone (Net.PEER_TIMEOUT_MAX_MS),
# since until then the host's one guest slot is still taken. A host that quit on purpose says goodbye first, so
# that ends at once instead.
const RECONNECT_TRIES := 12
const RECONNECT_GAP_SEC := 3.0
var _reconnect_try := 0   # 0: not reconnecting; n: the nth try is under way
var _reconnect_overlay: Control
var _reconnect_label: Label


func _on_server_closed(on_purpose: bool) -> void:
	if on_purpose or not _in_game:
		_leave("Your partner closed the game.")
		return
	print("NET link lost: reconnecting")
	_reset_session()
	_show_reconnect()
	_reconnect_try = 0
	_reconnect_later()


func _on_host_back(who: String) -> void:
	_store_ui.toast("%s is back ♥" % who, Color("ff9ad5"))


## A minute without the host: the usual reconnect screen, with its Back to title.
func _on_host_gone_quiet() -> void:
	Net.cut_link()
	_on_server_closed(false)


## The next try, after a short gap; past the last one, back to the title saying what to do.
func _reconnect_later() -> void:
	if _reconnect_try >= RECONNECT_TRIES:
		_reconnect_try = 0
		_leave("Lost the connection to your partner. Ask them to host again, then Join.")
		return
	_reconnect_try += 1
	_reconnect_label.text = "Connection lost. Reconnecting... (try %d of %d)" % [_reconnect_try, RECONNECT_TRIES]
	var want := _reconnect_try
	get_tree().create_timer(RECONNECT_GAP_SEC).timeout.connect(func() -> void:
		if _reconnect_try != want:   # gave up, or connected, in the meantime
			return
		print("NET reconnect try %d" % want)
		if Net.rejoin() != OK:
			_reconnect_later())


func _show_reconnect() -> void:
	if _reconnect_overlay == null:
		var layer := CanvasLayer.new()
		layer.layer = 30
		add_child(layer)
		_reconnect_overlay = ColorRect.new()
		(_reconnect_overlay as ColorRect).color = Color(0, 0, 0, 0.55)
		_reconnect_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(_reconnect_overlay)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_CENTER)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH   # centred on the screen, not starting at its centre
		box.grow_vertical = Control.GROW_DIRECTION_BOTH
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 16)
		_reconnect_overlay.add_child(box)
		_reconnect_label = Label.new()
		_reconnect_label.add_theme_font_size_override("font_size", 28)
		_reconnect_label.add_theme_color_override("font_color", Color("fff4d6"))
		_reconnect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(_reconnect_label)
		var stop := Button.new()
		stop.text = "Back to title"
		stop.pressed.connect(func() -> void:
			_reconnect_try = 0
			_leave(""))
		box.add_child(stop)
	_reconnect_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _leave(message: String) -> void:
	print("NET back to the title: %s" % message)
	_reconnect_try = 0
	if _reconnect_overlay:
		_reconnect_overlay.visible = false
	_reset_session()
	# The whole world is built anew for the title. A session leaves too much behind to undo piece by piece: a
	# grown store had replaced the sari-sari's fittings for good (the next New game had no shelves at all), and
	# the finale's red sky, a memory scene, the pets and the staff of the last town all stayed.
	Game.set_meta("left", message)
	_show_closing()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().reload_current_scene()


## What stays on screen for the second or two the title takes to build.
func _show_closing() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	var bg := ColorRect.new()
	bg.color = Color("1d1426")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var l := UiKit.label("Closing the store...", 30, Color("ffd166"), false)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bg.add_child(l)
	add_child(layer)


## Out of the shared game: the connection, this side's copy of the state, and every player and bullet go; the
## world scene stays (the title screen, or a reconnect, comes next).
func _reset_session() -> void:
	Net.leave()
	_end_loading()
	_close_join_setup()
	GameState.s = StoreRules.new_game()
	_night.stop()
	if is_instance_valid(_final_scene):
		_final_scene.queue_free()
	_bosses_out = 0
	if _in_memory:
		_set_memory(false)
	_apply_night(0.0)
	_store_ui.show_store(false)
	_minimap.visible = false
	_fullmap.visible = false
	_me = null
	_fps_on = false
	_in_game = false
	for c in _players.get_children():
		c.process_mode = Node.PROCESS_MODE_DISABLED   # its last frame would read a state that is gone
		c.queue_free()
	for c in _bullets.get_children():
		c.queue_free()
	_rig.target = null


## Leave the network session cleanly, then quit (quitting while connected crashed the client on exit).
func safe_quit() -> void:
	Net.leave()
	for c in _players.get_children():
		c.queue_free()
	for c in _bullets.get_children():
		c.queue_free()
	_night.stop()
	await get_tree().create_timer(Net.BYE_GRACE_MS / 1000.0).timeout   # the goodbye reaches the partner
	Net.finish_parting()
	await get_tree().process_frame
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		safe_quit()


func _exit_tree() -> void:
	ModelTemplates.drain()   # never leave a model template half built on a worker when the world closes


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_ff = clampf(float(_args.get("ff", "1")), 1.0, 20.0)
	if _args.has("monkey") and not get_tree().root.has_node("Monkey") and ResourceLoader.exists("res://tests/qa_monkey.gd"):
		var m: Node = (load("res://tests/qa_monkey.gd") as GDScript).new()
		m.name = "Monkey"
		m.rng.seed = int(_args["monkey"])
		m.fuzz = _args.has("fuzz")
		get_tree().root.add_child.call_deferred(m)   # on the root: it outlives a reload of the title
		get_tree().create_timer(float(_args.get("real-quit", "120")), true, false, true).timeout.connect(get_tree().quit)
	if _args.has("monkey") and get_tree().root.has_node("Monkey"):
		get_tree().root.get_node("Monkey").world = self
	if GameState.save_path == DevRules.SAVE:   # back on the title after a command-center game: the real save again
		_dev_reset()
	if _args.has("testsave") or _args.has("storebot") or _args.has("shot"):
		GameState.save_path = "user://save_test.dat"
	# GPU safety (docs/LIMITS.md): automated test runs are capped and light unless --hq is given.
	var testing := false
	for k in ["shot", "storebot", "bot", "testsave", "quit-at", "log"]:
		if _args.has(k):
			testing = true
	if testing:
		# --max-fps=144: a net test at a real screen's rate (a 60 fps test once hid a 144 Hz packet flood).
		Engine.max_fps = clampi(int(_args.get("max-fps", "60")), 10, 240)
		if not _args.has("hq") and not _args.has("quality"):
			_args["quality"] = str(GraphicsQuality.MEDIUM)   # test runs: lighter, close to the old low mode
	# A test launch never asks the user's real router to open a port (--upnp-fake=open|cgnat|no_router|refused).
	if (testing or _args.has("host-setup")) and not _args.has("upnp-fake"):
		_args["upnp-fake"] = "no_router"


var _house_bars: Array[HpBar3D] = []
var _house_down := {}   # house index -> its HouseCrumble while it lies in ruins


## A big HP bar with numbers over each neighbor's roof all night (HpBar3D: name, "120/150", WRECKED once it
## falls), so it reads how long each house will last.
func _update_house_labels() -> void:
	var s: Dictionary = GameState.s
	var night: bool = s.get("phase", "") == "night" and s.has("houses")
	if _house_bars.is_empty():
		if not night:
			return
		for i in HouseRules.HOUSES.size():
			var bar := HpBar3D.new().setup(3.2, HouseRules.name_of(i), 0.009)
			bar.position = HouseRules.center(i) + Vector3(0, 5.0, 0)
			add_child(bar)
			_house_bars.append(bar)
	for i in _house_bars.size():
		_house_bars[i].visible = night
		if night:
			_house_bars[i].set_hp(int(s.houses[str(i)].hp), HouseRules.HP)
		# Wrecked: the house comes down brick by brick and lies in rubble until the dawn repair.
		var hp := int(s.houses.get(str(i), {}).get("hp", HouseRules.HP)) if night else HouseRules.HP
		_house_beaten(i, hp)
		var down: bool = night and hp <= 0
		if down != _house_down.has(i):
			_set_house_down(i, down)


var _house_hp := {}     # house index -> its health when last looked at
var _house_from := {}   # house index -> where its last blow came from
var _house_hurts := {}  # house index -> HouseHurt, made at its first hit


## House `i` has `hp` now: if that is less than before, show the blow (HouseHurt), from the nearest creature at it.
func _house_beaten(i: int, hp: int) -> void:
	var was := int(_house_hp.get(i, hp))
	_house_hp[i] = hp
	if hp == was:
		return
	if hp > was:
		if _house_hurts.has(i):
			_house_hurts[i].calm()
		return
	if not _house_hurts.has(i):
		var house := get_node_or_null("House_%d" % i) as Node3D
		if house == null:
			return
		var h := HouseHurt.new().setup(house, HouseRules.HOUSES[i].rect)
		add_child(h)
		_house_hurts[i] = h
	var c := HouseRules.center(i)
	var from := c
	var best := INF
	var en := get_node_or_null("Enemies")
	for e in en.get_children() if en else []:
		var d: float = (e.global_position as Vector3).distance_squared_to(c)
		if d < best:
			best = d
			from = e.global_position
	_house_from[i] = from
	_house_hurts[i].hit(was - hp, float(hp) / HouseRules.HP, from)
	if hp <= 0:
		_house_hurts[i].collapse()


var _shop_signs: Array[Label3D] = []
var _shop_fronts: Array[Node3D] = []
var _shop_signs_phase := ""


## A shop front on the wall of each walk-in shop (ShopRules): a door and over it a signboard with its name and
## OPEN or CLOSED, flat on the wall and facing out (a billboard swung into the wall and was cut off). The house
## walls are solid voxels, so the door is drawn on the wall and [F] at it opens the shop. Hidden while the
## house lies in ruins and away from town.
func _update_shop_signs() -> void:
	var phase := str(GameState.s.get("phase", ""))
	if _shop_signs.is_empty():
		var door_mat := StandardMaterial3D.new()
		door_mat.albedo_color = Color("5a3a22")
		for i in ShopRules.SHOPS.size():
			var f := ShopRules.facing(i)
			var front := Node3D.new()
			front.position = ShopRules.door(i) - f * (ShopRules.DOOR_OUT - 0.04)   # y 0: the houses stand on flat town ground
			front.rotation.y = atan2(f.x, f.z)   # local +Z points out of the wall (a Label3D reads from +Z)
			var door := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(ShopRules.DOOR_SIZE.x, ShopRules.DOOR_SIZE.y, 0.06)
			door.mesh = box
			door.material_override = door_mat
			door.position.y = ShopRules.DOOR_SIZE.y * 0.5
			front.add_child(door)
			var lb := Label3D.new()
			lb.font_size = 56
			lb.outline_size = 14
			lb.pixel_size = 0.0042
			lb.position = Vector3(0, ShopRules.SIGN_Y, 0.04)
			front.add_child(lb)
			add_child(front)
			_shop_fronts.append(front)
			_shop_signs.append(lb)
	if phase == _shop_signs_phase and phase != "night":
		return
	_shop_signs_phase = phase
	for i in _shop_signs.size():
		var lb := _shop_signs[i]
		_shop_fronts[i].visible = phase in ShopRules.TOWN_PHASES and not _house_down.has(int(ShopRules.SHOPS[i].house))
		lb.text = ShopRules.sign_text(i, phase)
		lb.modulate = Color("ffd166") if ShopRules.is_open(phase) else Color("ff8a7a")


## Walk-in shops: at a shop's door the prompt names it, and F opens it (StoreUI.open_shop) while it is open.
func _shop_frame() -> void:
	var phase := str(GameState.s.get("phase", ""))
	var i := -1
	if is_instance_valid(_me) and phase in ShopRules.TOWN_PHASES and not _store_ui.has_modal():
		i = ShopRules.near(_me.global_position)
	if i != _store_ui.shop_near:
		_store_ui.shop_near = i
		if i >= 0:
			_store_ui.set_hover("shop", str(i))
		elif is_instance_valid(_me):
			_store_ui.set_hover(_me.hovered_kind, _me.hovered_pid)   # back to what the player looks at
	if i >= 0 and ShopRules.is_open(phase) and Input.is_action_just_pressed("interact"):
		_store_ui.open_shop(i)


func _set_house_down(i: int, down: bool) -> void:
	var house := get_node_or_null("House_%d" % i) as Node3D
	if house == null:
		return
	house.visible = not down
	if down:
		var c := HouseCrumble.new().setup(house.get_meta("voxels", {}), TownBuilder.S, i * 7919)
		c.name = "HouseRubble_%d" % i
		add_child(c)
		# Sitan's blow smashes it away from him; a raider's lets it come down brick by brick.
		if is_instance_valid(_final_scene) and _house_from.has(i):
			var f: Vector3 = _house_from[i]
			var mid := HouseRules.center(i)
			c.blast(mid + (f - mid).normalized() * 4.0 + Vector3(0, 0.6, 0), 7.5, Vector3.ZERO, 0.0, i * 7919 + 1)
		_house_down[i] = c
		Snd.play(self, "thud", HouseRules.center(i), 2.0)
	else:
		var c = _house_down.get(i)
		if is_instance_valid(c):
			c.queue_free()
		_house_down.erase(i)


## The title's loading bar follows the outskirts terrain build (the last part of startup).
func _update_loading() -> void:
	if _hud == null or _hud.backdrop == null:
		return
	var o := get_node_or_null("Outskirts") as Outskirts
	if o == null or o.done:
		_hud.backdrop.progress = 1.0
		return
	_hud.backdrop.progress = o.progress()
	_hud.backdrop.status = "Preparing the barangay...  %d%%" % int(o.progress() * 100.0)


## Run `cb` once the outskirts terrain has finished building (right away when there is none).
func _after_terrain(cb: Callable) -> void:
	var o := get_node_or_null("Outskirts") as Outskirts
	if o == null or o.done:
		cb.call()
		return
	get_tree().create_timer(0.2).timeout.connect(func() -> void: _after_terrain(cb))


func _run_test_flags() -> void:
	if _args.has("capsule-sample"):  # test flag (any mode): use the sample capsule, never the real one
		CapsuleRules.dir = "user://capsule_sample"
	if _args.has("shop-door"):   # stand 2.5 m out from the door, facing it (the sign and the prompt in view)
		var si := int(_args["shop-door"])
		get_tree().create_timer(2.0).timeout.connect(func() -> void:
			if is_instance_valid(_me):
				var out := ShopRules.facing(si)
				var at := ShopRules.door(si) + out * (ShopRules.DOOR_RANGE - 0.6)   # still in [F] range
				_me.teleport(Vector3(at.x, TerrainRules.height(at.x, at.z) + 0.2, at.z))
				_me.set("_look_yaw", atan2(out.x, out.z))
				_me.set("_look_pitch", 0.35)   # up a little: the sign over the door
				_me.bot = false)
		if _args.has("shop-open-at"):
			get_tree().create_timer(float(_args["shop-open-at"])).timeout.connect(func() -> void: _store_ui.open_shop(si))
	if _args.has("tp-at"):
		get_tree().create_timer(float(_args["tp-at"])).timeout.connect(func() -> void:
			if is_instance_valid(_me):
				var xz: PackedStringArray = str(_args.get("tp2", "0,0")).split(",")
				_me.teleport(Vector3(float(xz[0]), TerrainRules.height(float(xz[0]), float(xz[1])) + 0.2, float(xz[1])))
				_me.bot = false)
	if _args.has("lock-at"):
		get_tree().create_timer(float(_args["lock-at"])).timeout.connect(func() -> void:
			if is_instance_valid(_me):
				var en := get_node_or_null("Enemies")
				if en and en.get_child_count() > 0:
					_me._lock_on(en.get_child(0))   # as Ctrl does: the chain is on
					_me.auto_fire = _args.has("hold-fire")
				var log := Timer.new()   # LOCKLOG 4 times a second: who is locked, the chain, the camera's distance
				log.wait_time = 0.25
				log.autostart = true
				add_child(log)
				log.timeout.connect(func() -> void:
					if is_instance_valid(_me):
						print("LOCKLOG t=%.2f target=%s chain=%s lost=%.2f cam_dist=%.2f aim=%.2f" % [Time.get_ticks_msec() / 1000.0,
							str(_me.lock_target.get_instance_id() % 10000) if is_instance_valid(_me.lock_target) else "-", _me.lock_chain, _me._lock_lost_t,
							_rig.distance, atan2(_me._aim.x, _me._aim.z)])))
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if _args.has("all-bp"):
			GameState.s.blueprints = {}
			for id in LootRules.BLUEPRINTS:
				GameState.s.blueprints[id] = true
			GameState.s.materials = {"scrap": 20, "moonstone": 2, "diwata_tear": 2}
			if not GameState.s.has("memories"):
				GameState.s.memories = []
			if not GameState.s.memories.has(1):
				GameState.s.memories.append(1)
			GameState.touch()
		if _args.has("ride"):
			GameState.s.vehicles = {str(_args["ride"]): true}
			GameState.s.riding = {"1": true}
			GameState.touch()
			if _args.has("ride-cycle") and _args.has("shot"):   # --ride-cycle: each ride in turn, a shot of each
				var t0 := float(_args.get("ride-from", "4"))   # --ride-from=S: start the cycle later (expeditions load first)
				var dt := float(_args.get("ride-step", "3"))   # --ride-step=S: seconds per ride
				for i in VehicleRules.ORDER.size():
					var id: String = VehicleRules.ORDER[i]
					get_tree().create_timer(t0 + i * dt).timeout.connect(func() -> void:
						GameState.s.vehicles = {id: true}
						GameState.touch())
					get_tree().create_timer(t0 + dt * 0.8 + i * dt).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_%s.png" % id)))
		pass)
	if _args.has("pat-at"):
		get_tree().create_timer(float(_args["pat-at"])).timeout.connect(func() -> void:
			for p2 in _players.get_children():
				if p2 != _me:
					_me.teleport(p2.global_position + Vector3(1.55, 0, 0))
					_me._look_yaw = PI * 0.5
					_me._look_pitch = 0.05
					_me.pat(p2))
	if _args.has("zoom") or _args.has("yaw") or _args.has("pitch"):
		_rig.set_view(float(_args.get("yaw", "0")), float(_args.get("pitch", "56")), float(_args.get("zoom", "23")))
	if _args.has("fastday"):
		GameState.speed = float(_args["fastday"])
	if _args.has("look"):
		Game.my_look = _args["look"]
	if _args.has("watch") and not Game.has_meta("watched"):   # test flag: --watch=5 the title's secret chapter preview; --watch-beat=I:S jumps to beat I at S s,
		# --watch-end=S ends it at S s (back to the title), shots with --shot/--shot-at as usual
		watch_chapter(int(_args["watch"]))
		if _args.has("watch-beat"):
			var wb: PackedStringArray = str(_args["watch-beat"]).split(":")
			get_tree().create_timer(float(wb[1])).timeout.connect(func() -> void:
				GameState.s.memory.beat = int(wb[0])
				GameState.s.memory.t = 0.0
				GameState.touch())
		if _args.has("watch-end"):
			get_tree().create_timer(float(_args["watch-end"])).timeout.connect(func() -> void:
				GameState.s.memory.step = "done")
	if _args.has("fit-check"):  # test flag (any mode): FIT lines for any visible control past the window's edges
		var seen := {}
		var tick := Timer.new()
		tick.wait_time = 1.0
		tick.autostart = true
		add_child(tick)
		tick.timeout.connect(func() -> void: _fit_check(get_tree().root, get_viewport().get_visible_rect().size, seen))
	if _args.has("host-setup"):  # test flag: --host-setup opens the host screen over the title menu
		get_tree().create_timer(1.5).timeout.connect(_open_host_setup.bind(false))
	if _args.has("join-setup"):  # test flag: --join-setup opens the join screen over the title menu
		get_tree().create_timer(1.5).timeout.connect(_open_join_setup)
	if _args.has("loading"):  # test flag: --loading (with --shot=P.png): the menu's solo start through the loading
		# screen, shots of the sunset and story (P_calm0/1/2), the turn (P_turn0), the lunge (P_lunge0/1) and the
		# iris opening on the game (P_game0/1)
		get_tree().create_timer(1.0).timeout.connect(_start_solo_from_menu)
		if _args.has("shot"):
			var p := str(_args["shot"])
			var turn := 1.0 + LoadingScreen.CALM_MIN
			var lunge := turn + LoadingScreen.REVEAL_SEC
			var game := lunge + LoadingScreen.LUNGE_SEC + LoadingScreen.BLACK_SEC
			var shots := []
			for i in LoadingScreen.STORY.size():   # the middle of each story shot
				shots.append(["calm%d" % i, 1.0 + LoadingScreen.line_start(i) + float(LoadingScreen.STORY_SPAN[i]) * 0.55])
			shots.append_array([["turn0", turn + 0.6], ["turn1", turn + 2.6], ["turn2", turn + 4.6], ["lunge0", lunge + 0.18],
					["lunge1", lunge + LoadingScreen.LUNGE_SEC - 0.08], ["game0", game + 0.5]])
			for k in shots:
				get_tree().create_timer(float(k[1])).timeout.connect(_save_shot.bind(p.replace(".png", "_%s.png" % k[0])))
	if _args.has("solo") or _args.has("siege"):   # --siege: the Endless Siege, solo, straight in (it takes --waves-at etc. like --solo)
		if _args.has("siege"):
			_start_siege()
		else:
			if _args.has("dev-day"):   # test: the command center's jump (--dev-day=N, --dev-night) on the test save
				GameState.dev_start = {"day": int(_args["dev-day"]), "night": _args.has("dev-night")}
			_start_solo(_args.has("continue"))   # --continue: the test save, as the Continue button opens it
			for k in ["dev-open-at", "dev-skip-at", "dev-boss-at", "dev-clear-at", "dev-damage-at"]:   # test: press the command center's buttons
				if _args.has(k):   # a comma list presses it again: --dev-clear-at=6,20
					for t in str(_args[k]).split(","):
						get_tree().create_timer(float(t)).timeout.connect(_dev_test.bind(k))
		if _args.has("carry-pet"):   # test: the pet to carry is ours even on day 1 (the chick is otherwise a day-4 rescue)
			if not GameState.s.has("pets"):
				GameState.s["pets"] = {}
			if not GameState.s.pets.has(str(_args["carry-pet"])):
				GameState.s.pets[str(_args["carry-pet"])] = {"bond": 0, "today": 0}
		if _args.has("day"):
			GameState.s.day = int(_args["day"])
			GameState.s.date.d = int(_args["day"])
			StoreRules.start_day(GameState.s)
			GameState.touch()
		if _args.has("tutorial"):
			get_tree().create_timer(1.0).timeout.connect(_open_tutorial.bind(int(_args["tutorial"]) - 1))
		if _args.has("tour"):
			_screen_tour(str(_args["tour"]))
		if _args.has("hotbar"):  # test flag: --hotbar=N presses hotbar key N in fight mode 4 s in (a locked gun: the where-to-buy toast)
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				set_build_mode(false)
				_hotbar_slot(int(_args["hotbar"]) - 1))
		if _args.has("gun"):  # test flag: --gun=rifle[:3] owns every gun at that level and holds this one
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				set_build_mode(false)   # nights open in build mode, where guns do not fire
				var parts: PackedStringArray = str(_args["gun"]).split(":")
				var lv := int(parts[1]) if parts.size() > 1 else 1
				for g in GunRules.ORDER:
					GameState.s.guns[g] = {"level": lv}
				GameState.touch()
				if is_instance_valid(_me):
					_me.switch_gun(parts[0]))
		if _args.has("recoil-log"):  # test flag: --recoil-log=S first person, trigger held from S s for 4 s; logs the view kick 4x a second
			var at := float(_args["recoil-log"])
			get_tree().create_timer(at).timeout.connect(func() -> void:
				set_build_mode(false)
				_set_fps_combat(true)
				if is_instance_valid(_me):
					_me.auto_fire = true)
			get_tree().create_timer(at + 4.0).timeout.connect(func() -> void:
				if is_instance_valid(_me):
					_me.auto_fire = false)
			for i in 26:
				get_tree().create_timer(at + 0.25 + i * 0.25).timeout.connect(func() -> void:
					if is_instance_valid(_me):
						print("RECOIL gun=%s kick=%.4f,%.4f look=%.4f ammo=%d" % [_me.gun, _me._kick.x, _me._kick.y, _me._look_pitch, _me.ammo]))
		if _args.has("fire-at"):  # test flag: --fire-at=S hold the trigger for 3 s from S in the current view (third person)
			get_tree().create_timer(float(_args["fire-at"])).timeout.connect(func() -> void:
				set_build_mode(false)
				if is_instance_valid(_me):
					_me.auto_fire = true)
			get_tree().create_timer(float(_args["fire-at"]) + 3.0).timeout.connect(func() -> void:
				if is_instance_valid(_me):
					_me.auto_fire = false)
		if _args.has("move-test"):  # test flag: --move-test=S walk, sprint (Shift) and jump (Space) in third person, then first person (use --night-now for both views); MOVE lines
			var t0 := float(_args["move-test"])
			for k in 2:
				var at := t0 + k * 5.0
				get_tree().create_timer(at - 0.5).timeout.connect(func() -> void:
					set_build_mode(false)
					if (k == 1) != bool(_me.fps):   # third person exists at night and on expeditions (by day the store is first person)
						toggle_view()
					_me.teleport(Vector3(6.0, TerrainRules.height(6.0, 14.0) + 0.2, 14.0)))   # open grass south of the store
				get_tree().create_timer(at).timeout.connect(func() -> void:
					_me.set_meta("p0", _me.global_position)
					Input.action_press("move_up"))
				get_tree().create_timer(at + 0.8).timeout.connect(func() -> void:
					var d: Vector3 = _me.global_position - _me.get_meta("p0")
					print("MOVE view=%s walk_mps=%.2f" % ["first" if _me.fps else "third", Vector2(d.x, d.z).length() / 0.8])
					_me.set_meta("p0", _me.global_position)
					Input.action_press("sprint"))
				get_tree().create_timer(at + 1.6).timeout.connect(func() -> void:
					var d: Vector3 = _me.global_position - _me.get_meta("p0")
					print("MOVE view=%s sprint_mps=%.2f sprinting=%s" % ["first" if _me.fps else "third", Vector2(d.x, d.z).length() / 0.8, _me.sprinting])
					Input.action_release("sprint")
					Input.action_release("move_up")
					_me.set_meta("y0", _me.global_position.y)
					Input.action_press("jump"))
				get_tree().create_timer(at + 1.65).timeout.connect(func() -> void: Input.action_release("jump"))
				get_tree().create_timer(at + 1.9).timeout.connect(func() -> void:
					print("MOVE view=%s jump_height=%.2f" % ["first" if _me.fps else "third", _me.global_position.y - float(_me.get_meta("y0"))]))
		if _args.has("bench"):  # test flag: --bench=S measures S s after a 2 s warm-up (--bench-at, --bench-label, --bench-out)
			get_tree().create_timer(float(_args.get("bench-at", "6"))).timeout.connect(func() -> void:
				var label := "%s %s" % [str(_args.get("bench-label", "run")), GraphicsQuality.NAMES[_quality]]
				add_child(Bench.new(float(_args["bench"]), label, str(_args.get("bench-out", "user://bench.txt")))))
		if _args.has("whirl-at"):  # test flag: --whirl-at=S1,S2,.. the Ipo-ipo (V) at those seconds
			for t in str(_args["whirl-at"]).split(","):
				get_tree().create_timer(float(t)).timeout.connect(func() -> void:
					if is_instance_valid(_me):
						print("WHIRL at ", _me.global_position)
						request_melee(_me.global_position, _me._aim))
		if _args.has("fp-at"):  # test flag: --fp-at=X,Z,YAW_DEG stand there in the store and look that way
			get_tree().create_timer(2.2).timeout.connect(func() -> void:
				var v: PackedStringArray = str(_args["fp-at"]).split(",")
				if is_instance_valid(_me) and v.size() >= 3:
					_me.teleport(Vector3(float(v[0]), 0, float(v[1])))
					_me._look_yaw = deg_to_rad(float(v[2]))
					_me._look_pitch = -0.2)
		if _args.has("tour") and _args.has("shot"):  # test flag: --tour="T:x,y,z:tx,ty,tz;..." each view held 4 s
			# (store tier T, a free camera at x,y,z looking at tx,ty,tz), then a shot <shot>_tour<i>.png; quits after.
			var tcam := Camera3D.new()
			tcam.fov = 55.0
			add_child(tcam)
			var views: PackedStringArray = str(_args["tour"]).split(";")
			for i in views.size():
				var parts: PackedStringArray = views[i].split(":")
				var at := 2.5 + i * 4.0
				get_tree().create_timer(at).timeout.connect(func() -> void:
					if int(parts[0]) != int(GameState.s.get("store_tier", 1)):
						GameState.s.store_tier = int(parts[0])
						GameState.touch()
					var a3: PackedStringArray = parts[1].split(",")
					var b3: PackedStringArray = parts[2].split(",")
					tcam.position = Vector3(float(a3[0]), float(a3[1]), float(a3[2]))
					tcam.look_at(Vector3(float(b3[0]), float(b3[1]), float(b3[2])))
					tcam.make_current())
				get_tree().create_timer(at + 3.6).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_tour%d.png" % i)))
			get_tree().create_timer(2.5 + views.size() * 4.0 + 0.5).timeout.connect(func() -> void: get_tree().quit())
		if _args.has("stand"):  # test flag: --stand=X,Z,YAW_DEG: stand there (in the store) looking that way
			get_tree().create_timer(2.5).timeout.connect(func() -> void:
				var v: PackedStringArray = str(_args["stand"]).split(",")
				if is_instance_valid(_me):
					_me.teleport(Vector3(float(v[0]), 0.0, float(v[1])))
					_me._look_yaw = deg_to_rad(float(v[2]))
					_me._look_pitch = -0.12)
		if _args.has("look-in"):  # test flag: in the store, turn round to look into the shop floor (pets)
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				if is_instance_valid(_me):
					_me._look_yaw = 0.0
					_me._look_pitch = -0.35)
		if _args.has("pet-acc"):  # test flag: pets at bond 5 wearing these accessories (a,b,c,d in PetRules.ORDER)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				var accs: PackedStringArray = str(_args["pet-acc"]).split(",")
				for pid in GameState.s.get("pets", {}):
					GameState.s.pets[pid].bond = 5
					GameState.s.pets[pid]["acc"] = accs[maxi(0, PetRules.ORDER.find(pid)) % accs.size()]
				GameState.touch())
		if _args.has("fx-gallery"):  # test flag: every combat effect on an empty stage, then a stress run (FxGallery)
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				var g := FxGallery.new()
				g.world = self
				g.shot = str(_args.get("shot", "user://fx.png"))
				add_child(g))
		if _args.has("pet-gallery"):  # test flag: every pet in every accessory, shot from the front and the side
			get_tree().create_timer(2.0).timeout.connect(_pet_gallery.bind(str(_args.get("shot", "user://pets.png"))))
		if _args.has("night-now"):  # test flag: skip the day and start the night right away
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				GameState.s.phase = "summary"
				GameState._advance_phase())
		if _args.has("morning-at"):  # test flag: --morning-at=S: sunrise S s in, then the store opens (towers sink)
			get_tree().create_timer(float(_args["morning-at"])).timeout.connect(func() -> void:
				_night._finish()
				get_tree().create_timer(1.5).timeout.connect(func() -> void: GameState.request("continue")))
		if _args.has("replay-at"):  # test flag: --replay-at=S replays tonight's paths rising and the towers coming up (shots)
			get_tree().create_timer(float(_args["replay-at"])).timeout.connect(func() -> void:
				_lane_paths.replay_rise()
				_towers.replay_lift())
		if _args.has("dawn-at"):  # test flag: --dawn-at=S brings the sunrise S s in (the dawn screen; --store-hp for repairs)
			get_tree().create_timer(float(_args["dawn-at"])).timeout.connect(func() -> void: _night._finish())
		if _args.has("ending-move"):  # test flag: --ending-move=S (with a finale's --dawn-at) presses the ending's
			# Continue then its Move button S s in (the real buttons), and opens the store 3 s later: a move end to end
			get_tree().create_timer(float(_args["ending-move"])).timeout.connect(func() -> void:
				for es in find_children("*", "EndingScreen", true, false):
					es._skip.pressed.emit()
					es._move_btn.pressed.emit()
				get_tree().create_timer(3.0).timeout.connect(func() -> void: GameState.request("continue")))
		if _args.has("waves-at"):  # test flag: --waves-at=S ends the build phase S s in (the waves start)
			get_tree().create_timer(float(_args["waves-at"])).timeout.connect(func() -> void: GameState.request("skip_prep"))
		if _args.has("watch-store"):  # test flag: STOREWATCH each second: creatures inside the store (must be 0), flyers, behind it
			var tick := Timer.new()
			tick.wait_time = 1.0
			tick.autostart = true
			add_child(tick)
			tick.timeout.connect(func() -> void:
				var en := get_node_or_null("Enemies")
				if en == null or GameState.s.phase != "night":
					return
				var fp := StoreLayout.footprint(int(GameState.s.get("store_tier", 1)))
				var inside := 0
				var behind := 0
				var fly := 0
				var fpos := []
				for e in en.get_children():
					if e.flyer and fpos.size() < 3:
						fpos.append("(%.0f,%.0f)" % [e.global_position.x, e.global_position.z])
					var q := Vector2(e.global_position.x, e.global_position.z)
					inside += int(fp.has_point(q))
					behind += int(q.y < fp.position.y + 0.5 * fp.size.y and q.x > fp.position.x - 3.0 and q.x < fp.end.x + 3.0)
					fly += int(e.flyer)
				print("STOREWATCH t=%d alive=%d inside=%d behind_half=%d flyers=%d %s store_hp=%d" % [int(Time.get_ticks_msec() / 1000), en.get_child_count(), inside, behind, fly, " ".join(fpos), int(GameState.s.get("store_hp", 0))]))
		if _args.has("roof-towers"):  # test flag: a tower on every open roof pad (use with --tier=N), waves start after S s
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				GameState.s.money = 99999
				var kinds := ["turret", "wizard", "cannon", "salt", "bomb", "turret"]
				for i in StoreLayout.ROOF_PADS.size():
					print("ROOF pad %d -> %s" % [TowerRules.roof_from + i, TowerRules.build(GameState.s, TowerRules.roof_from + i, kinds[i])])
				GameState.touch()
				get_tree().create_timer(float(_args["roof-towers"])).timeout.connect(func() -> void: GameState.request("skip_prep")))
		if _args.has("place"):  # test flag: --place=lechon:3,kampana:3:b [--place-near=X,Z] builds those on the pads nearest the point
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				GameState.s.money = 99999
				var bps: Dictionary = GameState.s.get("blueprints", {})
				for bp in LootRules.BLUEPRINTS:
					bps[bp] = true
				GameState.s["blueprints"] = bps
				var near := Vector3(-6.0, 0, 12.0)
				if _args.has("place-near"):
					var xz: PackedStringArray = str(_args["place-near"]).split(",")
					near = Vector3(float(xz[0]), 0, float(xz[1]))
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(near) < (_towers.pads[y] as Vector3).distance_to(near))
				var specs: PackedStringArray = str(_args["place"]).split(",")
				for k in mini(specs.size(), order.size()):
					var p: PackedStringArray = specs[k].split(":")
					var pad: int = order[k]
					var owned: Array = GameState.s.get("tower_owned", [])
					if not owned.has(p[0]):
						owned.append(p[0])
					GameState.s["tower_owned"] = owned
					print("PLACE %s on pad %d at %s: %s" % [p[0], pad, _towers.pads[pad], TowerRules.build(GameState.s, pad, p[0])])
					for lv in range(1, int(p[1]) if p.size() > 1 else 1):
						TowerRules.upgrade(GameState.s, pad, p[2] if p.size() > 2 else "a")
				GameState.touch())
		if _args.has("towers-evolved"):  # test flag: 8 evolved towers (both branches) by the store, waves start
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				GameState.s.money = 99999
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(Vector3(0, 0, 2)) < (_towers.pads[y] as Vector3).distance_to(Vector3(0, 0, 2)))
				var kinds := ["bomb", "bomb", "cannon", "cannon", "wizard", "wizard", "turret", "salt"]
				var bps: Dictionary = GameState.s.get("blueprints", {})
				for bp in LootRules.BLUEPRINTS:   # every evolution B available
					bps[bp] = true
				GameState.s["blueprints"] = bps
				for k in mini(8, order.size()):
					var pad: int = order[k]
					GameState.request("build", [pad, kinds[k]])
					_test_upgrade(pad, "a")
					_test_upgrade(pad, "a" if k % 2 == 0 else "b")
				GameState.request("skip_prep"))
		if _args.has("dawn-in"):  # test flag: --dawn-in=S: 6 s in, the clock jumps to S seconds before sunrise
			get_tree().create_timer(6.0).timeout.connect(func() -> void:
				if _night._waves:
					_night._waves.elapsed += _night._waves.time_left() - float(_args["dawn-in"]))
		if _args.has("night-clock"):  # test flag: jump the night clock to S seconds once the fight starts
			get_tree().create_timer(6.0).timeout.connect(func() -> void:
				if _night._waves:
					_night._waves.elapsed = float(_args["night-clock"]))
		if _args.has("fps-fight"):  # test flag: first person in the fight shortly after the night starts
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				set_build_mode(false)
				_set_fps_combat(true)
				if _args.has("ads") and is_instance_valid(_me):
					_me.test_ads = true
					if _args.has("ads-cycle") and _args.has("shot"):   # --ads-cycle: each gun in the sights, a shot of each
						var guns: Array = GunRules.ORDER
						for i in guns.size():
							get_tree().create_timer(1.0 + i * 2.5).timeout.connect(func() -> void:
								if is_instance_valid(_me):
									_me.gun = guns[i])
							get_tree().create_timer(3.0 + i * 2.5).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_%s.png" % guns[i])))
				if _args.has("fp-anim") and is_instance_valid(_me) and _me.fp_arms:   # --fp-anim=swipe|toss, 2 s later
					get_tree().create_timer(2.0).timeout.connect(Callable(_me.fp_arms, str(_args["fp-anim"]))))
		if _args.has("pause-at"):
			get_tree().create_timer(float(_args["pause-at"])).timeout.connect(func() -> void:
				_pause.open()
				if _args.has("pause-page"):  # test flag: open a pause page (credits, controls, settings, campaign)
					_pause.call("_%s_page" % str(_args["pause-page"])))
		if _args.has("map-rotate"):
			set_meta("map_rotate", true)  # test only: never saved to the player's settings
		if _args.has("carry"):
			get_tree().create_timer(float(_args.get("carry-at", "3"))).timeout.connect(func() -> void:
				GameState.request("grab", [str(_args["carry"])]))
		if _args.has("holo"):
			get_tree().create_timer(float(_args.get("holo-at", "29"))).timeout.connect(func() -> void:
				set_build_mode(true)
				_set_holo(str(_args["holo"])))
		if _args.has("aswang"):
			GameState.s.force_aswang = true
		if _args.has("scare-at"):   # test: play the aswang jumpscare (local effect only) at S seconds
			get_tree().create_timer(float(_args["scare-at"])).timeout.connect(func() -> void:
				print("SCARE at t=%.2f" % (Time.get_ticks_msec() / 1000.0))
				_store.reveal_fx()
				if _args.has("shot"):   # frames through the scare: <shot>_scare_<ms>.png
					for ms in [120, 280, 400, 470, 600]:
						get_tree().create_timer(ms / 1000.0).timeout.connect(func() -> void:
							var path := str(_args["shot"]).trim_suffix(".png") + "_scare_%d.png" % ms
							get_viewport().get_texture().get_image().save_png(path)
							print("SCARE SHOT ", path)))
		if _args.has("fake-ewallet"):
			GameState.s.force_fake = true
		if _args.has("capsule-edit"):
			get_tree().root.get_node("Game").open_capsule_editor()
		if _args.has("capsule-view"):
			get_tree().root.get_node("Game").open_capsule_view()
		if _args.has("cash"):
			GameState.s.force_cash = true
		if _args.has("test-peers"):   # test flag: --test-peers=N pretends N players (windows for each)
			GameState.s.test_peers = range(2, int(_args["test-peers"]) + 1)
		_test_hire()
		if _args.has("carry-pet") and _args.has("log"):  # test: where the pet ends up after the drop and its hop down
			for at in [6.0, 9.0, 17.0]:
				get_tree().create_timer(at).timeout.connect(func() -> void:
					var pet := find_child("Pet_" + str(_args["carry-pet"]), true, false) as Node3D
					if pet:
						print("PET %s at %s clear=%s" % [str(_args["carry-pet"]), str(pet.position.snapped(Vector3.ONE * 0.01)), str(StoreNav.clear_at(pet.position, StoreNav.PET_R))]))
		if _args.has("wreck-house"):  # test flag: --wreck-house=I (with --night-now): stand by house I, it falls at 6 s
			var hi := int(_args["wreck-house"])
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				if is_instance_valid(_me):
					_me.teleport(HouseRules.center(hi) + Vector3(0, 0, 5.0 if HouseRules.center(hi).z < 0 else -5.0))
					_me.bot = false)
			get_tree().create_timer(6.0).timeout.connect(func() -> void:
				GameState.s.houses[str(hi)].hp = 0
				GameState.touch())
		if _args.has("inv"):  # test flag: sample finds, the bag open at 3.5 s (bp_cluster NEW), a chest reveal at 7 s
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				GameState.s["materials"] = {"scrap": 4, "bamboo": 2, "anting": 1, "moonstone": 1, "diwata_tear": 1}
				GameState.s["blueprints"] = {"bp_cluster": true, "bp_rifle": true, "bp_motor": true, "bp_thorn": true}
				_store_ui.open_inventory("bp_cluster"))
			get_tree().create_timer(7.0).timeout.connect(func() -> void:
				_store_ui.toggle_inventory()
				_store_ui.show_find("diwata_tear"))
		if _args.has("carry-pet") and _args.has("shot"):  # test: pick up a pet, shot, put it on the counter, shot
			var cp := str(_args["carry-pet"])
			get_tree().create_timer(3.0).timeout.connect(func() -> void: GameState.request("pet_pick", [cp]))
			get_tree().create_timer(5.0).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_held.png")))
			var dp: PackedStringArray = str(_args.get("carry-drop", "0.6,1.02,-4.4")).split(",")   # --carry-drop=X,Y,Z
			get_tree().create_timer(5.5).timeout.connect(func() -> void: GameState.request("pet_drop", [float(dp[0]), float(dp[1]), float(dp[2])]))
			get_tree().create_timer(7.0).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_placed.png")))
			get_tree().create_timer(16.0).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_later.png")))   # after it hops down
		if _args.has("loadout"):  # test flag: --loadout=cannon[:STEP][,kampana:2,..] opens the tower loadout screen on that tower (step 0-3);
			# several: each gets 6 s, and with --shot a picture of each 5 s in (<shot>_<type><step>.png)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				var items: PackedStringArray = str(_args["loadout"]).split(",")
				# Through the real door (a StoreUI modal: the day's top lines hide behind it, as when O opens it),
				# so the pictures show what the player sees.
				_store_ui.open_loadout(str(_args.get("armory-page", "towers")))   # test flag: --armory-page=character
				var lp := _store_ui._modal as LoadoutPanel
				if lp == null:
					print("LOADOUT flag: the armory is shut now (StoreUI.loadout_open)")
					return
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				if lp.page == "character":   # --loadout=GUN[@LV][:fp][,armor,kidlat] picks on the Character page, 6 s each
					for k in items.size():
						get_tree().create_timer(6.0 * k).timeout.connect(func() -> void:
							var it: PackedStringArray = items[k].trim_suffix(":fp").split("@")
							lp._char._pick = it[0]   # a gun, armor, bolo or skill:ID
							if it.size() > 1:
								lp._char._preview_lv = int(it[1])   # the gun level the range previews
							lp._char._first_person = items[k].ends_with(":fp")
							lp._char.refresh())
						if items.size() > 1 and _args.has("shot"):
							for j in 4:   # four frames 0.04 s apart: the rounds reach the dummy in under 0.1 s
								get_tree().create_timer(6.0 * k + 5.0 + 0.04 * j).timeout.connect(_save_shot.bind(
									str(_args["shot"]).replace(".png", "_%s_%d.png" % [items[k].replace(":", "").replace("@", "L"), j])))
					return
				for k in items.size():
					var parts: PackedStringArray = items[k].split(":")
					get_tree().create_timer(6.0 * k).timeout.connect(func() -> void:
						lp._pick = parts[0]
						lp._step = int(parts[1]) if parts.size() > 1 else 0
						lp._refresh())
					if items.size() > 1 and _args.has("shot"):
						get_tree().create_timer(6.0 * k + 5.0).timeout.connect(_save_shot.bind(
							str(_args["shot"]).replace(".png", "_%s%s.png" % [parts[0], parts[1] if parts.size() > 1 else "0"]))))
		if _args.has("staff-panel"):  # test flag: --staff-panel=WHO opens the staff screen on WHO (--tier=N first)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				var layer := CanvasLayer.new()
				layer.layer = 60
				add_child(layer)
				var sp := StaffPanel.new()
				sp.pick = str(_args["staff-panel"])
				layer.add_child(sp)
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
		if _args.has("pet-panel"):  # test flag: open a pet's panel (--pet-tab=acc|pose|talent|tricks|groom)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				var pp := str(_args["pet-panel"])
				if GameState.s.get("pets", {}).has(pp):
					GameState.s.pets[pp].bond = 5
				_store_ui.open_pet_panel(pp)
				if _args.has("pet-coat"):   # test flag: --pet-coat=snow|cocoa|sunkissed|berry
					GameState.request("pet_coat", [pp, str(_args["pet-coat"])])
				if _args.has("pet-acc"):   # test flag: --pet-acc=heart_band|bow|bandana|sunnies|party_hat|crown
					GameState.request("pet_acc", [pp, str(_args["pet-acc"])])
				if _args.has("pet-tab") and _store_ui._modal is PetPanel:
					_store_ui._modal._tab = str(_args["pet-tab"])
					_store_ui._modal._refresh())
		if _args.has("hold-treat"):  # test flag: buy dog treats and hold one up (the dogs come over)
			get_tree().create_timer(3.0).timeout.connect(func() -> void:
				GameState.s.money = int(GameState.s.money) + 100
				GameState.request("buy_treat", [PetRules.new_buy_id(Net.my_id()), "dog_treat", 5])
				GameState.request("hold_treat", ["dog_treat"]))
		if _args.has("arms"):  # test flag: own the bolo, the tsinelas and Kidlat; --throw-at=S throws a slipper, --kidlat-at=S calls lightning
			GameState.s["melee_owned"] = ["bolo", "tsinelas", "kidlat"]
			if _args.has("skill-lv"):   # --skill-lv=kidlat:3,whirl:2 : skill levels for the test
				GameState.s["skill_lv"] = {}
				for pair in str(_args["skill-lv"]).split(","):
					var kv := pair.split(":")
					if kv.size() == 2 and SkillRules.SKILLS.has(kv[0]):
						GameState.s.skill_lv[kv[0]] = clampi(kv[1].to_int(), 1, SkillRules.MAX_LEVEL)
			if _args.has("kidlat-at"):
				get_tree().create_timer(float(_args["kidlat-at"])).timeout.connect(_kidlat_test.bind(40))
			if _args.has("throw-at"):
				get_tree().create_timer(float(_args["throw-at"])).timeout.connect(func() -> void:
					var en := get_node_or_null("Enemies")
					if en and en.get_child_count() > 0 and is_instance_valid(_me):
						var e: Node3D = en.get_child(0)
						var d := e.global_position - _me.global_position
						request_throw(_me.global_position + Vector3(0, 1.1, 0), d.normalized()))
		if _args.has("bakod"):  # test flag: own the Bakod at level N (b = Thorn Fence) right beside the south lane
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("bakod")
				var spec := str(_args["bakod"])
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_thorn"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return RamRules.dist_to_path(LaneMap.path("south_w"), _towers.pads[x]) + (_towers.pads[x] as Vector3).distance_to(Vector3(-6, 0, 13)) * 0.3 < RamRules.dist_to_path(LaneMap.path("south_w"), _towers.pads[y]) + (_towers.pads[y] as Vector3).distance_to(Vector3(-6, 0, 13)) * 0.3)
				GameState.request("build", [order[0], "bakod"])
				for k in clampi(int(spec.substr(0, 1)), 1, 3) - 1:
					_test_upgrade(order[0], "b" if spec.ends_with("b") else "a")
				GameState.request("skip_prep"))
		if _args.has("lechon"):  # test flag: own the Lechon Pit at level N (b = Mayon Pit) right beside the south lane
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("lechon")
				var spec := str(_args["lechon"])
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_mayon"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return RamRules.dist_to_path(LaneMap.path("south_w"), _towers.pads[x]) + (_towers.pads[x] as Vector3).distance_to(Vector3(-6, 0, 13)) * 0.3 < RamRules.dist_to_path(LaneMap.path("south_w"), _towers.pads[y]) + (_towers.pads[y] as Vector3).distance_to(Vector3(-6, 0, 13)) * 0.3)
				GameState.request("build", [order[0], "lechon"])
				for k in clampi(int(spec.substr(0, 1)), 1, 3) - 1:
					_test_upgrade(order[0], "b" if spec.ends_with("b") else "a")
				GameState.request("skip_prep"))
		if _args.has("purify-test"):  # test flag: a Kampana, a Parol and two turrets at level N by the south lane; every 8 s the final boss's Gaze or Blight lands on them
			get_tree().create_timer(3.5).timeout.connect(_purify_test.bind(clampi(int(str(_args["purify-test"])) if str(_args["purify-test"]).is_valid_int() else 1, 1, 3)))
		if _args.has("kampana"):  # test flag: own the Kampanaryo at level N (b = Bells of Balangiga) right beside the south lane
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("kampana")
				var spec := str(_args["kampana"])
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_balangiga"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return RamRules.dist_to_path(LaneMap.path("south_w"), _towers.pads[x]) + (_towers.pads[x] as Vector3).distance_to(Vector3(-6, 0, 13)) * 0.3 < RamRules.dist_to_path(LaneMap.path("south_w"), _towers.pads[y]) + (_towers.pads[y] as Vector3).distance_to(Vector3(-6, 0, 13)) * 0.3)
				GameState.request("build", [order[0], "kampana"])
				for k in clampi(int(spec.substr(0, 1)), 1, 3) - 1:
					_test_upgrade(order[0], "b" if spec.ends_with("b") else "a")
				GameState.request("skip_prep"))
		if _args.has("parol"):  # test flag: own the Parol Beacon at level N (b = Star of Bethlehem) near the store, plus a turret beside it
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("parol")
				var spec := str(_args["parol"])
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_star"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(Vector3(-3, 0, 9)) < (_towers.pads[y] as Vector3).distance_to(Vector3(-3, 0, 9)))
				GameState.request("build", [order[0], "parol"])
				for k in clampi(int(spec.substr(0, 1)), 1, 3) - 1:
					_test_upgrade(order[0], "b" if spec.ends_with("b") else "a")
				GameState.request("build", [order[1], "turret"])
				GameState.request("skip_prep"))
		if _args.has("barracks"):  # test flag: own the Tanod Outpost at level N (b = Bayanihan Brigade) by the south lane
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("barracks")
				var spec := str(_args["barracks"])
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_brigade"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(Vector3(-3, 0, 9)) < (_towers.pads[y] as Vector3).distance_to(Vector3(-3, 0, 9)))
				var pad: int = order[0]
				GameState.request("build", [pad, "barracks"])
				for k in clampi(int(spec.substr(0, 1)), 1, 3) - 1:
					_test_upgrade(pad, "b" if spec.ends_with("b") else "a")
				if _args.has("near-pad") and is_instance_valid(_me):   # stand by its tanods (on the lane) so the shots frame them
					_me.teleport(_towers.pads[pad] + Vector3(3.5, 0, -3.5))
					get_tree().create_timer(1.0).timeout.connect(func() -> void:
						var tw := _towers.tower_at(pad)
						if tw and tw._rally != Vector3.INF and is_instance_valid(_me):
							_me.teleport(tw._rally - tw._rally_dir * 3.5 + Vector3(1.5, 0, 0)))
				if _args.has("build-sel"):   # test flag: build mode with the barracks picked (pointer, grey range square)
					set_build_mode(true)
					_towers.select(pad)
				if not _args.has("keep-prep"):   # wave 1 ends build mode: keep the build phase to see it
					GameState.request("skip_prep"))
		if _args.has("airfield"):  # test flag: own the Air Base at level N (b = Bomber Wing) by the store front
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("airfield")
				var spec := str(_args["airfield"])
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_bomber"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(Vector3(3, 0, 6)) < (_towers.pads[y] as Vector3).distance_to(Vector3(3, 0, 6)))
				order = order.filter(func(i: int) -> bool: return TowerRules.fits(i, "airfield") and TowerRules.pad_usable(s, i))   # its strip needs room
				var pad: int = order[0]
				GameState.request("build", [pad, "airfield"])
				for k in clampi(int(spec.substr(0, 1)), 1, 3) - 1:
					_test_upgrade(pad, "b" if spec.ends_with("b") else "a")
				if _args.has("air-select"):   # and select it (build mode: leaving it drops the pick) with the wave
					# under way: each jet's reach follows under it
					GameState.request("skip_prep")
					get_tree().create_timer(2.0).timeout.connect(func() -> void:
						set_build_mode(true)
						_towers.select(pad))
				else:
					GameState.request("skip_prep"))
		if _args.has("garage"):  # test flag: own the Jeepney Garage at level N (b = Monster Jeep) beside the south lane
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("garage")
				var spec := str(_args["garage"])
				var lvl := clampi(int(spec.substr(0, 1)), 1, 3)
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_monster"] = true
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(Vector3(-4, 0, 12)) < (_towers.pads[y] as Vector3).distance_to(Vector3(-4, 0, 12)))
				var pad: int = order[0]
				GameState.request("build", [pad, "garage"])
				for k in lvl - 1:
					_test_upgrade(pad, "b" if spec.ends_with("b") else "a")
				GameState.request("skip_prep"))
		if _args.has("railgun"):  # test flag: own the railgun at level N (1-3, b = Forked Kulog) on the pad nearest the store
			get_tree().create_timer(3.5).timeout.connect(func() -> void:
				var s := GameState.s
				s.money = 99999
				if not s.has("tower_owned"):
					s["tower_owned"] = []
				s.tower_owned.append("railgun")
				var spec := str(_args["railgun"])
				var lvl := clampi(int(spec.substr(0, 1)), 1, 3)
				var order: Array = range(_towers.pads.size())
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(Vector3(0, 0, 4)) < (_towers.pads[y] as Vector3).distance_to(Vector3(0, 0, 4)))
				var pad: int = order[0]
				GameState.request("build", [pad, "railgun"])
				for k in lvl - 1:
					_test_upgrade(pad, "b" if spec.ends_with("b") else "a")
				if spec.ends_with("b"):
					s["blueprints"] = s.get("blueprints", {})
					s.blueprints["bp_prism"] = true
				GameState.request("skip_prep"))
		if _args.has("starter"):  # test flag: a typical night-1 defense: build N turrets (real prices) by the trunk junction
			get_tree().create_timer(2.5).timeout.connect(func() -> void:
				var order: Array = range(_towers.pads.size())
				var j := Vector3(0.4, 0, 8.5)   # LaneMap J0, where the lanes join the trunk
				order.sort_custom(func(x, y): return (_towers.pads[x] as Vector3).distance_to(j) < (_towers.pads[y] as Vector3).distance_to(j))
				var built := 0
				var spec: PackedStringArray = str(_args["starter"]).split(":")   # --starter=N[:LEVEL]
				for i in order:
					if built >= int(spec[0]) or int(GameState.s.money) < TowerRules.build_cost("turret"):
						break
					GameState.request("build", [i, "turret"])
					for u in (int(spec[1]) - 1 if spec.size() > 1 else 0):
						_test_upgrade(i, "a")
					built += 1
				print("STARTER built %d turrets, money left %d" % [built, int(GameState.s.money)]))
		if _args.has("fast"):  # test flag: fight at 2x once the night starts
			get_tree().create_timer(3.0).timeout.connect(func() -> void: GameState.request("speed", [int(GameState.s.get("night", {}).get("speed", 1))]))
		if _args.has("call-next"):  # test flag: call the next wave early at S seconds (game time)
			get_tree().create_timer(float(_args["call-next"])).timeout.connect(func() -> void: GameState.request("skip_prep"))
		if _args.has("throw-ball"):  # test flag: throw a ball for the pets at --throw-ball=S seconds (outside)
			get_tree().create_timer(float(_args["throw-ball"])).timeout.connect(func() -> void:
				if is_instance_valid(_me):
					var f := -_rig.camera.global_transform.basis.z   # away from the camera, so the shot sees it fly
					_me.set("aim_yaw", atan2(f.x, f.z))
					_throw_ball())
		if _args.has("full-shelves"):  # test flag: every shelf as full as the tier allows (wing racks show the extra)
			get_tree().create_timer(1.5).timeout.connect(func() -> void:
				for pid in GameState.s.shelf:
					GameState.s.shelf[pid] = StoreTiers.shelf_max(GameState.s)
				GameState.touch())
		if _args.has("low-shelves"):  # test flag: every shelf nearly empty (the restocker has work)
			for pid in GameState.s.shelf:
				GameState.s.shelf[pid] = mini(int(GameState.s.shelf[pid]), 1)
			GameState.touch()
		if _args.has("chapter"):
			CampaignRules.data(GameState.s).done = int(_args["chapter"]) - 1
			GameState.touch()
		if _args.has("town"):  # test flag: --town=harbor puts the save in that town from day 1 (its night = the day)
			GameState.s.town = str(_args["town"])
			GameState.s.town_day0 = 1
			GameState.touch()
		if _args.has("act"):  # test flag: --act=N (1-5: 4 the finale, 5 after it) puts the campaign in that act
			CampaignRules.data(GameState.s).act = int(_args["act"]) - 1
			GameState.touch()
		if _args.has("upgrades"):  # test flag: --upgrades=grills:3,fan:1 (or all) sets store upgrade levels
			var ups := {}
			for part in str(_args["upgrades"]).split(","):
				if part == "all":
					for id in StoreUpgrades.ORDER:
						ups[id] = StoreUpgrades.MAX_LEVEL
				elif part.contains(":"):
					ups[part.get_slice(":", 0)] = clampi(int(part.get_slice(":", 1)), 0, StoreUpgrades.MAX_LEVEL)
			GameState.s.upgrades = ups
			GameState.touch()
		if _args.has("pause-page"):
			get_tree().create_timer(float(_args.get("pause-at", "4")) + 0.2).timeout.connect(func() -> void:
				_pause.call("_" + str(_args["pause-page"]) + "_page"))
		if _args.has("money"):
			GameState.s.money = int(_args["money"])
			GameState.touch()
		if _args.has("tier"):
			GameState.s.store_tier = int(_args["tier"])
			GameState.touch()
		if _args.has("expedition"):
			get_tree().create_timer(2.0).timeout.connect(func() -> void:
				GameState.s.phase = "dawn"
				GameState.request("expedition")
				if _args.has("exp-warp"):   # test flag: after buying a lot (--exp-lot --buy-lots), stand on its warp stone
					get_tree().create_timer(6.0).timeout.connect(func() -> void:
						var bl := BranchRules.list(GameState.s)
						if is_instance_valid(_me) and not bl.is_empty():
							_me.teleport(_exp.position + BranchRules.warp_spot(bl[0]) + Vector3(0, 0.2, 0))
							_me.bot = false)
				if _args.has("exp-stray"):   # test flag: stand by a lost pet (--exp-stray=cat)
					get_tree().create_timer(1.5).timeout.connect(func() -> void:
						if is_instance_valid(_me):
							_me.teleport(ExpeditionRules.ORIGIN + ExpeditionRules.stray_pos(str(_args["exp-stray"])) + Vector3(0, 0.2, -2.0))
							_me.bot = false)
				if _args.has("exp-clock"):   # test flag: start the forest clock at S seconds (dusk/sunset tests)
					GameState.s.expedition["t"] = float(_args["exp-clock"])
				if _args.has("exp-lot") or _args.has("exp-chest") or _args.has("exp-feature"):
					get_tree().create_timer(1.5).timeout.connect(_tp_to_lot)
				if _args.has("exp-walk"):
					get_tree().create_timer(1.5).timeout.connect(func() -> void:
						if is_instance_valid(_me):
							_me.teleport(_me.global_position + Vector3(0, 0, -float(_args["exp-walk"])))))
		if _args.has("chapter"):  # test flag: --chapter=N [--mem-beat=I] plays memory chapter N (2+)
			get_tree().create_timer(2.5).timeout.connect(func() -> void:
				GameState.start_chapter(int(_args["chapter"]))
				if _args.has("mem-beat"):
					GameState.s.memory.beat = int(_args["mem-beat"])
					GameState.touch())
			# --ch-tour=0,4,6 --shot=P.png : jump to each beat in turn, 4 s apart, and save P_<i>.png of each.
			if _args.has("ch-tour") and _args.has("shot"):
				var beats: PackedStringArray = str(_args["ch-tour"]).split(",")
				for i in beats.size():
					get_tree().create_timer(3.5 + i * 4.0).timeout.connect(func() -> void:
						GameState.s.memory.beat = int(beats[i])
						GameState.s.memory.t = 0.0
						GameState.s.memory.meter = 0.0
						GameState.s.memory.line = 0
						GameState.touch())
					get_tree().create_timer(5.0 + i * 4.0).timeout.connect(_save_shot.bind(str(_args["shot"]).replace(".png", "_%d.png" % i)))
		if _args.has("memory"):
			get_tree().create_timer(2.5).timeout.connect(func() -> void:
				GameState.debug_memory()
				if _args.has("mem-step"):  # test flag: jump to a memory step (e.g. montage, bike, ending)
					GameState.s.memory.step = str(_args["mem-step"])
					GameState.s.memory.t = 0.0
					GameState.touch())
	elif _args.has("host"):
		_start_host()
		_test_hire()
		if _args.has("tier"):   # online test: a grown store (the partner joins into it: windows, spawn spots)
			GameState.s.store_tier = int(_args["tier"])
			GameState.touch()
		if _args.has("money"):
			GameState.s.money = int(_args["money"])
			GameState.touch()
		if _args.has("memory"):
			get_tree().create_timer(8.0).timeout.connect(GameState.debug_memory)
		if _args.has("chapter"):  # online test: the host starts chapter N once the partner has joined
			get_tree().create_timer(8.0).timeout.connect(GameState.start_chapter.bind(int(_args["chapter"])))
		if _args.has("host-phase"):  # online test: at 7 s (partner in) go to the night or into the forest (--exp-feature too)
			get_tree().create_timer(7.0).timeout.connect(func() -> void:
				if str(_args["host-phase"]) == "night":
					GameState.s.phase = "summary"
					GameState._advance_phase()
					if _args.has("skip-prep"):   # online test: the waves start 2 s into the night
						get_tree().create_timer(2.0).timeout.connect(func() -> void: GameState.request("skip_prep"))
				else:
					GameState.s.phase = "dawn"
					GameState.request("expedition")
					if _args.has("exp-feature"):
						get_tree().create_timer(1.5).timeout.connect(_tp_to_lot))
	elif _args.has("join"):
		_start_join(_args["join"])
	if _args.has("close-at"):  # test flag (host or solo): closing time S s in (the clock runs out, the line goes home)
		get_tree().create_timer(float(_args["close-at"])).timeout.connect(func() -> void:
			if multiplayer.is_server() and GameState.s.phase == "day":
				GameState.s.clock = 1.0
				GameState.s.queue.clear()
				for k in GameState.s.get("lines", {}):
					GameState.s.lines[k].clear())
	if _args.has("frame-log"):  # test flag (any mode): FRAME lines (frame and script ms, creatures, bullets)
		add_child(FrameLog.new())
	if _args.has("guns-all"):  # online test (host): --guns-all=LV owns every gun at level LV from 8 s
		get_tree().create_timer(8.0).timeout.connect(func() -> void:
			for g in GunRules.ORDER:
				GameState.s.guns[g] = {"level": int(_args["guns-all"])}
			GameState.touch())
	if _args.has("shut-at"):  # online test: --shut-at=S1[,S2] presses G (my window's shutter) at those seconds
		for t in str(_args["shut-at"]).split(","):
			get_tree().create_timer(float(t)).timeout.connect(func() -> void:
				if _args.has("log"):
					print("WINDOWS before main %d %s" % [GameState.s.queue.size(), str(GameState.s.get("lines", {}).keys().map(
						func(k): return "%s:%d" % [k, GameState.s.lines[k].size()]))])
				_store_ui.request_shutter())
	if _args.has("give-pets"):  # online test (host): --give-pets=a,b,.. those pets live in the store from 3 s
		get_tree().create_timer(3.0).timeout.connect(func() -> void:
			if multiplayer.is_server():
				for pid in str(_args["give-pets"]).split(","):
					if not GameState.s.pets.has(pid):
						GameState.s.pets[pid] = {"bond": 0, "today": 0}
				GameState.touch())
	if _args.has("fight-at"):  # online test: --fight-at=S[:GUN] leaves build mode at S s and holds GUN
		var fa: PackedStringArray = str(_args["fight-at"]).split(":")
		get_tree().create_timer(float(fa[0])).timeout.connect(func() -> void:
			set_build_mode(false)
			if fa.size() > 1 and is_instance_valid(_me):
				_me.switch_gun(fa[1]))
	if _args.has("fps-at"):  # test flag (any mode): --fps-at=S presses T at S s (first person in a fight)
		get_tree().create_timer(float(_args["fps-at"])).timeout.connect(toggle_view)
	if _args.has("down-at"):  # online test: --down-at=S knocks my player down at S s (team-wipe checks)
		get_tree().create_timer(float(_args["down-at"])).timeout.connect(func() -> void:
			if is_instance_valid(_me):
				_me._hurt(Player.HP_MAX * 10))
	if _args.has("home-at"):  # online test (host): --home-at=S leaves the forest at S s (the portal home)
		get_tree().create_timer(float(_args["home-at"])).timeout.connect(func() -> void: GameState.request("go_home"))
	if _args.has("open-loadout-at"):  # test flag (any mode): --open-loadout-at=S opens the armory the way O does
		get_tree().create_timer(float(_args["open-loadout-at"])).timeout.connect(func() -> void:
			print("LOADOUT allowed=%s" % _store_ui.loadout_open())
			_store_ui.open_loadout())
	if _args.has("follow-at") or _args.has("angkas-at"):  # online test: stand beside the partner at S s (--angkas-at: and press X)
		get_tree().create_timer(float(_args.get("follow-at", _args.get("angkas-at")))).timeout.connect(func() -> void:
			for p in _players.get_children():
				if is_instance_valid(_me) and p != _me:
					_me.teleport(p.global_position + Vector3(0.8, 0, 0))
					_me.bot = false
					if _args.has("angkas-at"):
						get_tree().create_timer(0.3).timeout.connect(func() -> void: GameState.request("ride")))
	if _args.has("pos-log"):  # online test: every physics frame, each player's drawn position and net_pos (POS lines,
		# wall-clock ms so two processes on one PC line up): how far behind and how smooth the partner is drawn
		get_tree().physics_frame.connect(func() -> void:
			for p: Player in _players.get_children():
				print("POS %d %s %.3f %.3f %.3f %.3f" % [int(Time.get_unix_time_from_system() * 1000.0) % 100000000, p.name,
					p.global_position.x, p.global_position.z, p.net_pos.x, p.net_pos.z]))
	if _args.has("snap-log"):  # online test: each second, snapshots seen (urgent/soft) and the night counters on this peer
		var st := Timer.new()
		st.wait_time = 1.0
		st.autostart = true
		add_child(st)
		st.timeout.connect(func() -> void:
			var g := GameState.s
			var nt: Dictionary = g.get("night", {}) if g.get("night") is Dictionary else {}
			print("SNAPLOG t=%.0f host=%s urgent=%d soft=%d phase=%s money=%d store=%d prep=%s left=%s next=%s bytes=%d" % [Time.get_ticks_msec() / 1000.0,
				multiplayer.is_server(), GameState.snaps_urgent, GameState.snaps_soft, g.get("phase", ""), int(g.get("money", 0)),
				int(g.get("store_hp", 0)), str(nt.get("prep", "-")), str(nt.get("left", "-")), str(nt.get("next_in", "-")),
				var_to_bytes(g).size()])
			if not Zombie.by_net_id.is_empty():   # creatures in the network tick: ids known here, the first one's place
				var ids := Zombie.by_net_id.keys()
				ids.sort()
				var z: Zombie = Zombie.by_net_id[ids[0]]
				print("CREATURES n=%d first=%d at %.1f,%.1f" % [ids.size(), ids[0], z.position.x, z.position.z])
			if not multiplayer.is_server() and is_instance_valid(_me):   # netcode step 4: corrections from the host (--net-auth)
				print("NETFIX fixes=%d pending=%d auth=%s" % [_me.net_fixes, _me._rec.pending.size(), Player.net_auth()])
			if multiplayer.is_server():   # netcode step 1: the joined players' inputs reaching the host
				for p in _players.get_children():
					if p is Player and p != _me:
						print("NETIN peer=%s packets=%d taken=%d seq=%d move=%s buttons=%d" % [p.name, p.in_packets, p.in_taken,
							p.in_last_seq, str(PlayerInput.move_of(p.in_latest)) if not p.in_latest.is_empty() else "-",
							PlayerInput.buttons_of(p.in_latest) if not p.in_latest.is_empty() else 0]))
	if _args.has("ride-log"):  # online test: each second, who rides, who sits behind whom, where, and HP
		var tm := Timer.new()
		tm.wait_time = 1.0
		tm.autostart = true
		add_child(tm)
		tm.timeout.connect(func() -> void:
			if is_instance_valid(_me):
				var drv := _me._driver_node()
				print("RIDELOG t=%.0f me=%s riding=%s angkas=%s drv=%s pos=%s hp=%d veh=%s" % [Time.get_ticks_msec() / 1000.0, _me.name,
					GameState.s.get("riding", {}), GameState.s.get("angkas", {}), (str(drv.name) + "@" + str(drv.global_position.snapped(Vector3.ONE * 0.1))) if drv else "-",
					_me.global_position.snapped(Vector3.ONE * 0.1), int(_me.hp), _me._vehicle_node != null]))
	if _args.has("pat-at"):  # test flag: at S seconds stand beside the partner and pat them (combat pat)
		get_tree().create_timer(float(_args["pat-at"])).timeout.connect(func() -> void:
			if not is_instance_valid(_me):
				return
			for p in _players.get_children():
				if p != _me:
					_me.teleport(p.global_position + Vector3(0.8, 0, 0))
					get_tree().create_timer(0.3).timeout.connect(_me._combat_pat_try)
					return)
	if _args.has("bot"):
		Net.connected.connect(func() -> void: _bot_client_wait())
	if _args.has("shots") and _args.has("shot"):   # --shots=T1,T2,..: a shot at each time, as <shot>_<i>.png
		var ts: PackedStringArray = str(_args["shots"]).split(",")
		for i in ts.size():
			get_tree().create_timer(float(ts[i])).timeout.connect(_save_shot.bind(_args["shot"].replace(".png", "_%d.png" % i)))
	elif _args.has("shot") and not _args.has("burst") and not _args.has("ch-tour") and not _args.has("carry-pet"):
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
		get_tree().create_timer(float(_args["quit-at"])).timeout.connect(safe_quit)


var _storebot_t := 0.0
const SOAK_FOREST_SEC := 90.0


## Test helper (--storebot): serves the front customer's order through the normal request path.
## With --autopay it also pays correctly, so whole days can run unattended.
func _storebot(delta: float) -> void:
	_storebot_t -= delta
	if _storebot_t > 0.0:
		return
	_storebot_t = 0.7 / maxf(1.0, GameState.speed * 0.5)
	var s := GameState.s
	if s.phase == "summary" and _args.has("autopay") and not _args.has("hold"):
		GameState.request("continue")
		return
	# Test flags for the closing screen: --summary-tab=<restock|store|garage>, --summary-buy (one box).
	if s.phase == "summary" and _store_ui._modal is SummaryScreen:
		var sc: SummaryScreen = _store_ui._modal
		if _args.has("summary-tab") and sc._tab != str(_args["summary-tab"]):
			sc._tab = str(_args["summary-tab"])
			sc.refresh()
		if _args.has("summary-buy") and not has_meta("summary_bought"):
			set_meta("summary_bought", true)
			GameState.request("buy", ["kape", 1])
	if s.phase == "dawn" and _args.has("soak") and not has_meta("soak_forest"):
		# --soak (host, with --autopay): the first dawn goes to the forest for SOAK_FOREST_SEC, then home (the
		# memory and the next day follow), so one long online run passes through every phase.
		set_meta("soak_forest", true)
		GameState.request("expedition")
		get_tree().create_timer(SOAK_FOREST_SEC).timeout.connect(func() -> void:
			if GameState.s.phase == "expedition":
				GameState.request("go_home"))
		return
	if s.phase == "dawn" and _args.has("autopay") and not _args.has("hold-dawn"):
		GameState.request("continue")
		return
	if s.phase == "night" and _args.has("autopay") and int(s.night.get("prep", 0)) > 0:
		# Test bot: spend money on towers (build on free pads, then upgrade), then start the waves.
		var kinds := ["turret", "wizard", "cannon", "salt"]
		for i in _towers.pads.size():
			if not s.towers.has(str(i)):
				var t: String = kinds[i % kinds.size()]
				if not _args.has("no-towers") and int(s.money) >= TowerRules.build_cost(t) + 200:
					GameState.request("build", [i, t])
					return
		for key in s.towers:
			var tw: Dictionary = s.towers[key]
			var c := TowerRules.upgrade_cost(tw.type, int(tw.level))
			if c > 0 and int(s.money) >= c + 200 and int(tw.level) < int(_args.get("tower-cap", "3")):
				_test_upgrade(int(key), "b" if int(key) % 2 == 1 or _args.has("branch-b") else "a")
				return
		if _args.has("select"):
			_towers.select(int(_args["select"]))
			if _args.has("near-pad") and is_instance_valid(_me):
				_me.teleport(_towers.pads[int(_args["select"])] + Vector3(4.5, 0, 4.5))
				_me.bot = false
		if not _args.has("keep-prep") and int(s.get("night", {}).get("prep", 1)) > 0:
			GameState.request("skip_prep")   # build phase only (in the fight N calls the next wave)
		return
	var c := StoreRules.front(s)
	if bool(s.get("shutter", false)) and (c.is_empty() or not c.get("disguised", false)):
		GameState.request("shutter", [true])  # the aswang left: open up again
		return
	if c.is_empty():
		return
	if c.get("disguised", false) and not _args.has("serve-aswang"):
		if not bool(s.get("shutter", false)):
			GameState.request("shutter", [false])
		return
	if c.state == "waiting":
		for pid in c.order:
			if int(s.tray.get(pid, 0)) < int(c.order[pid]):
				if int(s.shelf.get(pid, 0)) == 0:
					GameState.request("grab", [pid])
					GameState.request("stock", [pid])
				GameState.request("take", [pid])
				return
		GameState.request("handover")
	elif c.state == "paying" and _args.has("autopay") and int(s.cashier) == Net.my_id():
		match c.pay:
			"cash": GameState.request("cash", [int(c.paid) - int(c.total)])
			"ewallet": GameState.request("ewallet", [Receipts.is_legit(c.receipt, int(c.total), s.date)])
			"utang": GameState.request("utang", [true])


func _bot_client_wait() -> void:
	for i in 60:
		await get_tree().create_timer(0.1).timeout
		var me := _players.get_node_or_null(str(Net.my_id()))
		if me:
			me.bot = true
			return


## QA for #33 I ("QA that every accessory sits on every pet (no floating)"): one row a pet, one column an
## accessory (the first bare), worn through PetActor._show_acc itself, on a stage high over the town so nothing
## stands in front. Each pet's row is shot close from the front (`<shot>_<pet>_front.png`), then side-on
## (`_side`), then from above and behind (`_back`).
func _pet_gallery(shot: String) -> void:
	var stage := Node3D.new()
	add_child(stage)
	stage.global_position = Vector3(0, 120, 0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("6b8f4e")
	pm.material = gm
	ground.mesh = pm
	stage.add_child(ground)
	pm.size = Vector2(60, 12)
	var accs: Array = [""] + PetRules.ACC_ORDER
	var rows: Array = []   # [pet id, its six actors, the row's centre]
	for row in PetRules.ORDER.size():
		var centre := Vector3((row - 1.5) * 12.0, 0, 0)   # far apart: no other row behind the one shot
		var actors: Array[PetActor] = []
		for col in accs.size():
			var p := PetActor.new()
			p.showroom = true
			stage.add_child(p)
			p.setup(str(PetRules.ORDER[row]))
			p.set_process(false)   # it would put back the accessory the save says
			p.position = centre + Vector3((col - (accs.size() - 1) * 0.5) * 0.72, 0, 0)
			if PetRules.COAT_PETS.has(p.pid):   # the model PetActor._process would build for this accessory
				p._recoat("natural")
			p._show_acc(str(accs[col]))
			actors.append(p)
		rows.append([str(PetRules.ORDER[row]), actors, centre])
	var cam := Camera3D.new()
	cam.fov = 40
	stage.add_child(cam)
	cam.make_current()
	for c in get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var t := 1.0
	for r in rows:
		for view in [["front", 0.0, Vector3(0, 0.9, 3.4)], ["side", PI * 0.5, Vector3(0, 0.9, 3.4)], ["back", PI, Vector3(0, 2.2, 2.6)]]:
			get_tree().create_timer(t).timeout.connect(func() -> void:
				for p in r[1]:
					(p as PetActor).rotation.y = float(view[1])
				cam.position = (r[2] as Vector3) + (view[2] as Vector3)
				cam.look_at(stage.global_position + (r[2] as Vector3) + Vector3(0, 0.4, 0)))
			get_tree().create_timer(t + 0.4).timeout.connect(_save_shot.bind(shot.replace(".png", "_%s_%s.png" % [r[0], view[0]])))
			t += 0.6


func _save_shot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	var en := get_node_or_null("Enemies")
	print("SHOT saved ", path, " t=%.2f" % (Time.get_ticks_msec() / 1000.0), " fps=", Engine.get_frames_per_second(), " hud=", _store_ui.combat.visible, " ", _store_ui.combat.size, " ", _store_ui.combat.player, " step=", GameState.s.get("memory", {}).get("step", ""), " line=", GameState.s.get("memory", {}).get("line", 0), " mouse_mode=", Input.mouse_mode, " cam=", get_viewport().get_camera_3d().get_path(), " fps=", _fps_on, " me_vis=", _me.visible if is_instance_valid(_me) else false, " me_scale=", _me.scale if is_instance_valid(_me) else Vector3.ZERO, " players=", _players.get_child_count(), " dummy_hp=", _dummy.health.hp, " enemies=", en.get_child_count() if en else -1, " me=", _me.global_position if is_instance_valid(_me) else Vector3.ZERO, " e0=", en.get_child(0).global_position if en and en.get_child_count() > 0 else Vector3.ZERO)
