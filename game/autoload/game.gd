extends Node
## Global game setup: input map (defined in code so it stays readable in diffs).

const KEYS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_F],
	"cam_left": [KEY_Q],
	"cam_right": [KEY_E],
	"jump": [KEY_SPACE],
	"reload": [KEY_R],
	"melee": [KEY_V],
	"sprint": [KEY_SHIFT],   # user: "shift is dedicated only on Run"
	"dash": [KEY_C],        # user: "make the dash different key like C"
	"heal": [KEY_H],
	"throw": [KEY_G],
	"kidlat": [KEY_L],
	# One action per move (World._input, Player): the touch controls press the same actions as the keys.
	"build": [KEY_B],
	"view": [KEY_T],
	"map": [KEY_M],
	"ride": [KEY_X],
	"lock": [KEY_CTRL],       # first person: lock on / let go
	"lock_next": [KEY_TAB],
	"skip": [KEY_N],
	"speed": [KEY_J],
	"loadout": [KEY_O],
	"bag": [KEY_I],
	"treat": [KEY_K],
	"ball": [KEY_Z],
	"pets": [KEY_Y],
	"shutter": [KEY_G],       # by day G closes the shutter (at night it throws the tsinelas)
	"pet_carry": [KEY_P],
	"slot_1": [KEY_1],        # build mode: the hotbar slots; in a fight: the guns
	"slot_2": [KEY_2],
	"slot_3": [KEY_3],
	"slot_4": [KEY_4],
	"slot_5": [KEY_5],
}


const SETTINGS_PATH := "user://settings.cfg"
## Test runs (--testsave) keep their own settings, started once from a copy of the real ones (the name, the
## look), so a test that changes a setting never changes the player's.
const TEST_SETTINGS_PATH := "user://test_settings.cfg"
var _settings_path := ""


func _path() -> String:
	if _settings_path == "":
		_settings_path = SETTINGS_PATH
		if (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--testsave"):
			_settings_path = TEST_SETTINGS_PATH
			if not FileAccess.file_exists(TEST_SETTINGS_PATH) and FileAccess.file_exists(SETTINGS_PATH):
				DirAccess.copy_absolute(ProjectSettings.globalize_path(SETTINGS_PATH),
					ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
	return _settings_path


## Which character this player picked in the menu: "him" or "her". Remembered between launches.
var my_look := "him":
	set(v):
		my_look = v
		var cfg := ConfigFile.new()
		cfg.load(_path())
		cfg.set_value("player", "look", v)
		cfg.save(_path())


## The name this player typed on the Host or Join screen (NameRules), shown to the partner. Remembered.
var my_name := "":
	set(v):
		my_name = NameRules.clean(v)
		_save("player", "name", my_name)
## The host address typed on the Join screen last time (this PC's settings only), so a rejoin is one click.
var last_address := "":
	set(v):
		last_address = v.strip_edges().substr(0, 64)
		_save("net", "last_address", last_address)


var volume := 0.8:
	set(v):
		volume = v
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
		_save("audio", "volume", v)
var music_volume := 0.7:
	set(v):
		music_volume = v
		_bus_volume("Music", v)
		_save("audio", "music", v)
var sfx_volume := 0.9:
	set(v):
		sfx_volume = v
		_bus_volume("SFX", v)
		_save("audio", "sfx", v)
var minimap_rotate := false:
	set(v):
		minimap_rotate = v
		_save("video", "minimap_rotate", v)
## Camera shake on hits, blasts and bosses (CameraRig).
var screen_shake := true:
	set(v):
		screen_shake = v
		CameraRig.shake_on = v
		_save("video", "screen_shake", v)
var mouse_sens := 1.0:
	set(v):
		mouse_sens = v
		_save("input", "mouse_sens", v)
## The store by point and click (user: "tap anywhere ... it will interact to the product being tapped not cursor
## dependent ... in the pc they have choice"): the mouse stays free and clicks what it is on; the right button
## held turns the view. Off: the mouse turns the view and the centre dot picks (as before).
var store_click := false:
	set(v):
		store_click = v
		_save("input", "store_click", v)
## Graphics level (GraphicsQuality: Smooth, Medium, High, Ultra). First run picks one from the graphics card.
var quality := GraphicsQuality.HIGH:
	set(v):
		quality = GraphicsQuality.clamp_level(v)
		_save("video", "quality", quality)
var fullscreen := false:
	set(v):
		fullscreen = v
		if DisplayServer.get_name() != "headless":   # a headless "fullscreen" window is 64 px wide
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED)
		_save("video", "fullscreen", v)


## True once the player has opened "How to play" (it opens by itself before the very first game).
var tutorial_seen := false:
	set(v):
		tutorial_seen = v
		_save("player", "tutorial_seen", v)


func _bus_volume(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))


func _save(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_path())
	cfg.set_value(section, key, value)
	cfg.save(_path())


func _ready() -> void:
	_pc_fps(true)
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# Root-window themes do not pass through CanvasLayers, so brand the default theme itself.
	var base := ThemeDB.get_project_theme() if ThemeDB.get_project_theme() else ThemeDB.get_default_theme()
	base.merge_with(UiKit.theme())
	var cfg := ConfigFile.new()
	if cfg.load(_path()) != OK:
		quality = GraphicsQuality.default_level()   # first run: pick from the graphics card
	else:
		my_look = cfg.get_value("player", "look", "him")
		my_name = str(cfg.get_value("player", "name", ""))
		last_address = str(cfg.get_value("net", "last_address", ""))
		volume = cfg.get_value("audio", "volume", 0.8)
		music_volume = cfg.get_value("audio", "music", 0.7)
		sfx_volume = cfg.get_value("audio", "sfx", 0.9)
		mouse_sens = cfg.get_value("input", "mouse_sens", 1.0)
		store_click = cfg.get_value("input", "store_click", false)
		if cfg.has_section_key("video", "quality"):
			quality = int(cfg.get_value("video", "quality", GraphicsQuality.HIGH))
		elif cfg.has_section_key("video", "high_quality"):   # the old on/off switch
			quality = GraphicsQuality.from_legacy(bool(cfg.get_value("video", "high_quality", true)))
		else:
			quality = GraphicsQuality.default_level()
		tutorial_seen = cfg.get_value("player", "tutorial_seen", false)
		minimap_rotate = cfg.get_value("video", "minimap_rotate", false)
		screen_shake = cfg.get_value("video", "screen_shake", true)
		if cfg.get_value("video", "fullscreen", false):
			fullscreen = true
	# Every scene, the title and memories included, starts at the saved level (the world re-applies it).
	GraphicsQuality.apply_global(quality)
	GraphicsQuality.apply_viewport(get_viewport(), quality)
	GfxGlobals.set_level(quality)
	for action in KEYS:
		_ensure(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	_ensure("shoot")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("shoot", mb)
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	InputMap.action_add_event("shoot", rt)
	# Aim: the right mouse button (first person: down the sights; third person: lock on), the left trigger.
	_ensure("aim")
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("aim", rmb)
	var lt := InputEventJoypadMotion.new()
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 1.0
	InputMap.action_add_event("aim", lt)
	_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	for a in ["aim_left", "aim_right", "aim_up", "aim_down"]:
		_ensure(a)
	_joy_axis("aim_left", JOY_AXIS_RIGHT_X, -1.0)
	_joy_axis("aim_right", JOY_AXIS_RIGHT_X, 1.0)
	_joy_axis("aim_up", JOY_AXIS_RIGHT_Y, -1.0)
	_joy_axis("aim_down", JOY_AXIS_RIGHT_Y, 1.0)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	InputMap.action_add_event("interact", jb)
	for pair in [["cam_left", JOY_BUTTON_LEFT_SHOULDER], ["cam_right", JOY_BUTTON_RIGHT_SHOULDER]]:
		var b := InputEventJoypadButton.new()
		b.button_index = pair[1]
		InputMap.action_add_event(pair[0], b)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


func _joy_axis(action: String, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


# ------------------------------------------------------------------ memory capsule (secret)

var _capsule_layer: CanvasLayer


## Ctrl+Shift+L anywhere (title screen or in game): the host's secret memory-capsule setup.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L \
			and event.ctrl_pressed and event.shift_pressed:
		open_capsule_editor()
		get_viewport().set_input_as_handled()


func open_capsule_editor() -> void:
	if _capsule_layer and is_instance_valid(_capsule_layer):
		return
	_capsule_layer = CanvasLayer.new()
	_capsule_layer.layer = 90
	add_child(_capsule_layer)
	var ed := CapsuleEditor.new()
	ed.closed.connect(func() -> void: _capsule_layer.queue_free())
	_capsule_layer.add_child(ed)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## The opened capsule (chapter 5 and test flag --capsule-view).
func open_capsule_view() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var v := CapsuleView.new()
	v.closed.connect(layer.queue_free)
	layer.add_child(v)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A PC draws at GraphicsQuality.pc_fps, and at BACKGROUND_FPS while the window is in the background (a laptop
## left on the game kept heating at full rate). Test runs set their own rate (World --max-fps) and are left alone.
const BACKGROUND_FPS := 15


func _pc_fps(focused: bool) -> void:
	if OS.has_feature("mobile") or not OS.get_cmdline_user_args().is_empty():
		return
	Engine.max_fps = GraphicsQuality.pc_fps(DisplayServer.screen_get_refresh_rate()) if focused else BACKGROUND_FPS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pc_fps(what == NOTIFICATION_APPLICATION_FOCUS_IN)
