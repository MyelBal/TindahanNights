extends Node
## Phones (Android): the touch controls, and everything a phone does differently from a PC.
##
## * Fingers: every touch comes here first. One that lands on an on-screen control (TouchHud: the sticks,
##   the fire button, the look pad) belongs to it until lifted, and never reaches the game as a mouse click.
##   Any other single finger acts as the mouse, so every menu, panel and button works unchanged (Godot's own
##   mouse emulation is off: it turned the finger on the move stick into a left click, which is "shoot").
## * The Android back gesture is Esc (closes the open panel or pauses); it never quits the game.
## * Leaving the app (a call, the home button) lets go of everything held, so nothing keeps firing.
## * The UI is drawn bigger on a small screen (TouchRules.ui_scale), inside the notch-free area.
## * Its settings (control size, opacity, look speed, vibration, frame cap, UI size) live in settings.cfg.
##
## On a PC it is off, unless the test flags ask: --touch (the controls, fed by --touch-script or a real
## touchscreen) and --phone=2400x1080@420 (a window drawn like that phone, at half size).

signal changed

const SETTINGS_PATH := "user://settings.cfg"
## Test runs (--testsave) keep their touch settings apart, so a test never moves the player's own buttons.
const TEST_SETTINGS_PATH := "user://test_touch_settings.cfg"
var _settings_path := SETTINGS_PATH
const DEVICE_EMU := InputEvent.DEVICE_ID_EMULATION

## The touch controls are on (a phone, or --touch).
var active := false
## Last place the mouse-finger touched (viewport coordinates): the build hologram follows it.
var pointer_pos := Vector2(-1, -1)
## A gamepad or keyboard was used last: the controls hide until a finger touches the screen again.
var device_in_use := false

var control_size := 1.0:
	set(v):
		control_size = clampf(v, 0.7, 1.5)
		_save("control_size", control_size)
var opacity := 0.75:
	set(v):
		opacity = clampf(v, 0.25, 1.0)
		_save("opacity", opacity)
var look_sens := 1.0:
	set(v):
		look_sens = clampf(v, 0.3, 3.0)
		_save("look_sens", look_sens)
var vibration := true:
	set(v):
		vibration = v
		_save("vibration", v)
## Frames per second cap on a phone (30 saves battery and heat, 60 is smoother).
var fps_cap := 60:
	set(v):
		fps_cap = 30 if v <= 30 else 60
		_save("fps_cap", fps_cap)
		_apply_fps()
## 0 small, 1 medium, 2 large (TouchRules.UI_PER_INCH).
var ui_size := 1:
	set(v):
		ui_size = clampi(v, 0, 2)
		_save("ui_size", ui_size)
		apply_ui_scale()

## Left-handed: the move stick on the right, the fire button and the rest on the left, and the HUD that keeps
## clear of them with it (TouchRules.hand).
var left_handed := false:
	set(v):
		left_handed = v
		_save("left_handed", v)

## Buttons the player moved or resized (TouchLayoutEditor): layout key -> TouchRules.layout_entry().
var layout := {}

var hud: TouchHud
var _editor: Node                # the layout editor while it is open
var _pointer := -1            # which finger is the mouse (-1: none)
var _owned := {}              # finger index -> true while a control holds it
var _queue: Array[InputEvent] = []   # mouse events to send at the end of this frame
var _dpi_override := 0.0
var _kb_layer: CanvasLayer    # the layer moved up so the on-screen keyboard does not hide a text box
var _kb_shift := 0.0
var _loading := true
var _force_left := false
var _script: Array = []        # --touch-script: [{t, kind, i, at}] still to play
var _script_t := 0.0
var _script_last := {}         # finger -> its last scripted position (for the drag's `relative`)
var _controls: Array[Control] = []   # every Control on the screen's own canvas (gui_at, the relabel pass)
var _controls_dirty := true
## _controls without the capsule's: its letter and captions are the couple's own words, never reworded.
var _worded: Array[Control] = []
# Drag-to-scroll (the mouse-finger on a list or page): Godot scrolls by drag only when it sees a touchscreen,
# and never when the drag starts on a button, so the finger scrolls the container here instead.
var _press_at := Vector2.ZERO          # where the mouse-finger landed
var _scroll: ScrollContainer           # the container it is scrolling (null: not scrolling)
var _scroll_vel := Vector2.ZERO        # px/s, for the fling after the finger lifts
const SCROLL_SLOP := 0.09              # inches the finger travels before a press becomes a scroll


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the back gesture and the pause menu work while paused
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	active = OS.has_feature("mobile") or args.has("--touch")
	if args.has("--testsave"):
		_settings_path = TEST_SETTINGS_PATH
	for a in args:
		if a.begins_with("--phone="):
			_simulate_phone(a.trim_prefix("--phone="))
		elif a == "--left-handed":
			_force_left = true
		elif a.begins_with("--touch-script="):
			_script = TouchRules.parse_script(a.trim_prefix("--touch-script="))
	_load()
	if _force_left:
		left_handed = true   # (still loading: a test flag never writes the setting)
	_loading = false
	if not active:
		return
	Input.emulate_mouse_from_touch = false
	Input.emulate_touch_from_mouse = false
	# A finger on a menu or the ground is the mouse here: it must not also fire (left button = "shoot") or
	# aim (right button = "aim"). The fire stick and the AIM button press those.
	for pair in [["shoot", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		if InputMap.has_action(pair[0]):
			for ev in InputMap.action_get_events(pair[0]):
				if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == pair[1]:
					InputMap.action_erase_event(pair[0], ev)
	get_tree().root.size_changed.connect(apply_ui_scale)
	var mark := func(n: Node) -> void:
		if n is Control:
			_controls_dirty = true   # (removed too: the list never holds a freed control)
	get_tree().node_added.connect(mark)
	get_tree().node_removed.connect(mark)
	# Every button of every panel, one rule. Deferred: panels set their own sizes right after adding a button.
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is BaseButton:
			_fit_tap.call_deferred(n.get_instance_id()))
	# After every other node each frame, so the relabel pass has the last word on a label's text.
	process_priority = 1000
	apply_ui_scale()
	_apply_fps()
	hud = TouchHud.new()
	add_child(hud)
	var state := get_node_or_null("/root/GameState")
	if state != null:
		state.event.connect(_on_game_event)


## By id: a panel rebuilt in the same frame may have freed the button already.
func _fit_tap(id: int) -> void:
	var b := instance_from_id(id) as BaseButton
	if b != null:
		TouchRules.fit_tap(b)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_settings_path) != OK:
		return
	control_size = float(cfg.get_value("touch", "control_size", 1.0))
	opacity = float(cfg.get_value("touch", "opacity", 0.75))
	look_sens = float(cfg.get_value("touch", "look_sens", 1.0))
	vibration = bool(cfg.get_value("touch", "vibration", true))
	fps_cap = int(cfg.get_value("touch", "fps_cap", 60))
	ui_size = int(cfg.get_value("touch", "ui_size", 1))
	left_handed = bool(cfg.get_value("touch", "left_handed", false))
	if cfg.has_section("touch_layout"):
		for k in cfg.get_section_keys("touch_layout"):
			var e: Variant = cfg.get_value("touch_layout", k, {})
			if e is Dictionary:
				layout[k] = e


func _save(key: String, value: Variant) -> void:
	if _loading:
		return
	var cfg := ConfigFile.new()
	cfg.load(_settings_path)
	cfg.set_value("touch", key, value)
	cfg.save(_settings_path)
	changed.emit()


## The layout editor moved or resized a button (kept in memory while a finger drags it; save_layout writes).
func set_layout(key: String, entry: Dictionary) -> void:
	layout[key] = entry


func save_layout() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_settings_path)
	if cfg.has_section("touch_layout"):
		cfg.erase_section("touch_layout")
	for k in layout:
		cfg.set_value("touch_layout", k, layout[k])
	cfg.save(_settings_path)
	changed.emit()


## Every button back where it was designed to be.
func reset_layout() -> void:
	layout.clear()
	save_layout()


## Settings > Edit touch controls. `on_close` runs when the player presses Done (or Back).
func open_layout_editor(on_close: Callable) -> void:
	if _editor != null or hud == null:
		return
	_editor = TouchLayoutEditor.new()
	_editor.hud = hud
	_editor.closed.connect(func() -> void:
		_editor = null
		on_close.call())
	add_child(_editor)


## --phone=WxH@DPI: a desktop window shaped like that phone at half size (half the pixels, half the
## density), so the UI scale, the safe margins and the touch layout come out as on the phone.
func _simulate_phone(spec: String) -> void:
	var parts := spec.split("@")
	var wh := parts[0].split("x")
	if wh.size() != 2:
		return
	var win := Vector2i(int(wh[0]) / 2, int(wh[1]) / 2)
	_dpi_override = (float(parts[1]) if parts.size() > 1 else 420.0) / 2.0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(win)


## The screen's density (dots per inch); a PC reports 96-ish, a phone 300-560.
func dpi() -> float:
	if _dpi_override > 0.0:
		return _dpi_override
	var d := float(DisplayServer.screen_get_dpi())
	return d if d > 0.0 else 160.0


## Draw the UI at a size that reads well on this screen (only with the touch controls on).
func apply_ui_scale() -> void:
	if not active or not is_inside_tree():
		return
	var root := get_tree().root
	root.content_scale_factor = TouchRules.ui_scale(Vector2(root.size), dpi(), ui_size)


## UI pixels per inch of screen (viewport coordinates): how big a finger is on the canvas.
func ui_per_inch() -> float:
	var root := get_tree().root
	var canvas_h := root.get_visible_rect().size.y
	return dpi() * canvas_h / maxf(1.0, float(root.size.y))


## Whether the HUD is drawn for the left hand (never on a PC, which has no controls to keep clear of).
func mirrored() -> bool:
	return active and left_handed


## `r`, placed for the right hand, where it goes for the hand in use.
func hand_rect(r: Rect2) -> Rect2:
	return TouchRules.hand_rect(r, safe_rect(), mirrored())


## The part of the screen free of the notch, the rounded corners and the gesture bar, in viewport
## coordinates (the whole viewport on a PC).
func safe_rect() -> Rect2:
	var vis := get_tree().root.get_visible_rect()
	if not OS.has_feature("mobile"):
		return vis
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var win := Rect2(Vector2.ZERO, Vector2(get_tree().root.size))
	var inner := safe.intersection(win)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return vis
	var k := vis.size / win.size
	return Rect2(inner.position * k, inner.size * k)


## Calm: a store, closing or dawn moment with no finger on the screen for CALM_SEC. Nothing there needs 60 frames a
## second while you only watch, and a phone kept at 60 all session ran hot (user 2026-12-09). The next touch is
## back at the full rate on that very frame.
const CALM_SEC := 3.0
const CALM_PHASES := ["day", "summary", "dawn"]
var _fingers := {}           # index -> true while that finger is down
var _last_touch_ms := 0
## Drops a phone that cannot hold 60 to a steady 30 (FpsGovernor); _frame_us times each frame for it.
var _governor := FpsGovernor.new()
var _frame_us := 0


func _calm() -> bool:
	if not _fingers.is_empty() or Time.get_ticks_msec() - _last_touch_ms < int(CALM_SEC * 1000.0):
		return false
	var gs := get_node_or_null("/root/GameState")
	return gs != null and CALM_PHASES.has(str(gs.s.get("phase", ""))) and _still_scene()


## `idle`: a still menu is up, or a calm moment (_calm): drawing it 60 times a second only heats the phone.
func _apply_fps(idle := false) -> void:
	if active and OS.has_feature("mobile"):
		var want := 30 if idle else _governor.cap(fps_cap)
		if Engine.max_fps != want:
			Engine.max_fps = want


## Once a frame: shows the governor how long the last frame took, if it was drawn at the 60 cap.
func _govern() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _frame_us) / 1000.0 if _frame_us > 0 else 0.0
	_frame_us = now
	if ms <= 0.0:
		return
	var was := _governor.steady
	if Engine.max_fps == 60:
		_governor.feed(ms)
	else:
		_governor.reset_window()
		_governor.wait(ms / 1000.0)
	if _governor.steady != was:
		print("FPS %s" % ("steady 30: this phone is not keeping 60" if _governor.steady else "trying 60 again"))


## Inside a game with no controls up. A loading screen, the capsule and a memory move, so they keep the full rate.
func _still_menu() -> bool:
	return hud != null and hud.is_idle() and not device_in_use and _still_scene()


## In a game, with no loading screen, capsule or memory playing (those move).
func _still_scene() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get("_in_game") == true and scene.get("_loading") == null \
		and scene.get("_cap_layer") == null and scene.get("_in_memory") != true


# ---------------------------------------------------------------- long press: tooltips without a mouse

const HOLD_SEC := 0.45
const TIP_STAY_SEC := 2.5
const TIP_WIDTH := 520.0
var _hold: Control          # the control with a tooltip under the mouse-finger
var _hold_t := 0.0
var _tipped := false        # this press became a tooltip: lifting must not click
var _tip: CanvasLayer


## The innermost visible control at `p` that has something to say on hover.
func _tooltip_at(p: Vector2) -> Control:
	var found: Control = null
	for c in _all_controls():
		if c.tooltip_text != "" and c.is_visible_in_tree() \
				and (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).has_point(p):
			found = c
	return found


func _hold_tick(delta: float) -> void:
	if _hold == null:
		return
	if _pointer < 0 or _scroll != null or not is_instance_valid(_hold) \
			or pointer_pos.distance_to(_press_at) > SCROLL_SLOP * ui_per_inch():
		_hold = null
		return
	_hold_t += delta
	if _hold_t >= HOLD_SEC:
		_show_tip(_hold)
		_hold = null
		_tipped = true
		_mouse_button(pointer_pos, false, true)   # reading about a button must not press it


func _show_tip(on: Control) -> void:
	_hide_tip()
	_tip = CanvasLayer.new()
	_tip.layer = 120
	var panel := UiKit.panel(UiKit.GOLD, UiKit.PLUM, 14)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := UiKit.label(TouchRules.touchify(on.tooltip_text), 20, UiKit.CREAM, false)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = TIP_WIDTH - 40.0
	panel.add_child(label)
	_tip.add_child(panel)
	add_child(_tip)
	var view := get_tree().root.get_visible_rect().size
	var r := on.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, on.size)
	panel.reset_size()
	# Above the finger, or below the control when there is no room above; always on the screen.
	var y := r.position.y - panel.size.y - 12.0
	panel.position = Vector2(clampf(r.get_center().x - panel.size.x * 0.5, 8.0, view.x - panel.size.x - 8.0),
			y if y > 8.0 else minf(r.end.y + 12.0, view.y - panel.size.y - 8.0))


func _hide_tip() -> void:
	if is_instance_valid(_tip):
		_tip.queue_free()
	_tip = null


var _felt_ms := {}   # pattern name -> when it last played
var _last_felt_ms := -HapticRules.GAP_MS


## The pattern of a moment (HapticRules). `force`: it plays even right on top of another one.
func feel(name: String, force := false) -> void:
	var now := Time.get_ticks_msec()
	var gap := HapticRules.STORE_HIT_GAP_MS if name == "store_hit" else 0
	if not force and (now - _last_felt_ms < HapticRules.GAP_MS or now - int(_felt_ms.get(name, -gap)) < gap):
		return
	var pulses := HapticRules.pattern(name)
	if pulses.is_empty():
		return
	_last_felt_ms = now
	_felt_ms[name] = now
	for pulse: Array in pulses:
		if int(pulse[0]) == 0:
			buzz(pulse[1], pulse[2])
		else:
			get_tree().create_timer(int(pulse[0]) / 1000.0, true).timeout.connect(buzz.bind(pulse[1], pulse[2]))


func _on_game_event(name: String, data: Dictionary) -> void:
	var what := HapticRules.for_event(name, data, multiplayer.get_unique_id())
	if what != "":
		feel(what)


## A short buzz (a hit taken, a tower built), if the phone has a motor and vibration is on.
func buzz(ms: int, strength := 0.6) -> void:
	if active and vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, strength)


# ---------------------------------------------------------------- fingers

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch_ms = Time.get_ticks_msec()
	if event is InputEventScreenTouch:
		if event.pressed:
			_fingers[event.index] = true
		else:
			_fingers.erase(event.index)
		_touch(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_drag(event)
		get_viewport().set_input_as_handled()
	elif event.device != DEVICE_EMU and (event is InputEventJoypadButton or event is InputEventKey \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)):
		# A real gamepad or keyboard on the phone: it plays as on a PC, the on-screen controls step aside.
		if not device_in_use:
			device_in_use = true
			print("TOUCH controls hidden: %s" % event.as_text())   # the log says which device took over
			_release_all()


func _touch(e: InputEventScreenTouch) -> void:
	device_in_use = false
	if e.pressed:
		if hud != null and hud.claim(e.index, e.position):
			_owned[e.index] = true
		elif _pointer >= 0 and hud != null and hud.pinch_from_pointer(_pointer, pointer_pos, e.index, e.position):
			# Two fingers on the ground in build mode: a pinch on the view, not a tap to build.
			_owned[_pointer] = true
			_owned[e.index] = true
			_mouse_button(pointer_pos, false, true)
			_pointer = -1
		elif _pointer < 0:
			_pointer = e.index
			_press_at = e.position
			_scroll = null
			_scroll_vel = Vector2.ZERO
			_hide_tip()
			_tipped = false
			_hold = _tooltip_at(e.position)
			_hold_t = 0.0
			_mouse_move(e.position, 0)
			_mouse_button(e.position, true)
		return
	# Lifted, or cancelled by the system (a call, the notification shade).
	if _owned.has(e.index):
		_owned.erase(e.index)
		if hud != null:
			hud.release(e.index, e.position)
	elif e.index == _pointer:
		_pointer = -1
		_hold = null
		if _tipped:
			var tip := _tip
			get_tree().create_timer(TIP_STAY_SEC, true).timeout.connect(func() -> void:
				if is_instance_valid(tip) and tip == _tip:
					_hide_tip())
			return   # the press was cancelled when the tooltip opened
		if _scroll != null:
			return   # the press was cancelled when the scroll began: no click at the end of a scroll
		_mouse_button(e.position, false, e.canceled)


func _drag(e: InputEventScreenDrag) -> void:
	if _owned.has(e.index):
		if hud != null:
			hud.drag(e.index, e.position, e.relative)
	elif e.index == _pointer:
		if _scroll == null and e.position.distance_to(_press_at) > SCROLL_SLOP * ui_per_inch():
			_scroll = _scroller_at(_press_at, e.position - _press_at)
			if _scroll != null:
				_mouse_button(e.position, false, true)   # cancel the press: the button under it must not fire
		if _scroll != null and is_instance_valid(_scroll):
			_scroll_by(-e.relative)
			_scroll_vel = _scroll_vel.lerp(-e.relative / maxf(get_process_delta_time(), 0.001), 0.5)
			return
		_mouse_move(e.position, MOUSE_BUTTON_MASK_LEFT, e.relative)


## The mouse-finger's events go out at the end of the frame, in window pixels (the viewport turns them
## back into its own coordinates on the way in, as it did with the touch).
func _mouse_button(at: Vector2, down: bool, canceled := false) -> void:
	pointer_pos = at
	var m := InputEventMouseButton.new()
	m.device = DEVICE_EMU
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = down
	m.canceled = canceled
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_send(m, at)


func _mouse_move(at: Vector2, mask: int, rel := Vector2.ZERO) -> void:
	pointer_pos = at
	var m := InputEventMouseMotion.new()
	m.device = DEVICE_EMU
	m.button_mask = mask
	var k := _to_window()
	m.relative = k.basis_xform(rel)
	m.screen_relative = m.relative
	_send(m, at)


func _send(m: InputEventMouse, at: Vector2) -> void:
	var p := _to_window() * at
	m.position = p
	m.global_position = p
	_queue.append(m)
	if _queue.size() == 1:
		_flush.call_deferred()


func _flush() -> void:
	var q := _queue.duplicate()
	_queue.clear()
	for m in q:
		Input.parse_input_event(m)


## A tap at `at` (viewport coordinates) as the mouse: TouchHud passes on a quick tap its move zone took.
func click_at(at: Vector2) -> void:
	if _pointer >= 0:
		return   # another finger is the mouse right now: never two at once
	_mouse_move(at, 0)
	_mouse_button(at, true)
	_mouse_button(at, false)


func _to_window() -> Transform2D:
	return get_tree().root.get_final_transform()


## Let go of every finger and every action the controls hold (leaving the app, a gamepad taking over).
func _release_all() -> void:
	for i in _owned.keys():
		if hud != null:
			hud.release(i, Vector2.ZERO)
	_owned.clear()
	if hud != null:
		hud.release_all()
	if _pointer >= 0:
		_pointer = -1
		_mouse_button(pointer_pos, false, true)


## Press `action` once (pressed now, released next frame), through the event path so both the polling
## code (is_action_just_pressed) and the event code (_input's is_action_pressed) see it.
func tap(action: String) -> void:
	press(action, true)
	(func() -> void: press(action, false)).call_deferred()


func press(action: String, down: bool, strength := 1.0) -> void:
	var a := InputEventAction.new()
	a.action = action
	a.pressed = down
	a.strength = strength if down else 0.0
	a.device = DEVICE_EMU
	Input.parse_input_event(a)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# The Android back gesture or button: Esc (close the panel, end building, pause). Never quits.
			if _editor != null:
				_editor.close()   # Back in the layout editor is Done (the pause menu under it stays open)
				return
			if _leave_setup_screen():
				return
			for down in [true, false]:
				var k := InputEventKey.new()
				k.device = DEVICE_EMU
				k.keycode = KEY_ESCAPE
				k.physical_keycode = KEY_ESCAPE
				k.pressed = down
				Input.parse_input_event(k)
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			if active:
				_release_all()
				# A solo game must not run on behind a call or Home. Not on FOCUS_OUT (the notification
				# shade sends it), and never in co-op: the partner is still playing.
				var scene := get_tree().current_scene
				if what == NOTIFICATION_APPLICATION_PAUSED and multiplayer.multiplayer_peer is OfflineMultiplayerPeer \
						and scene != null and scene.has_method("open_pause"):
					scene.open_pause()


## Back on the Host or Join screen is their own Back button (neither listens for Esc).
func _leave_setup_screen() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	for key in ["_join_setup", "_host_setup"]:
		var screen: Variant = scene.get(key)
		if screen != null and is_instance_valid(screen) and screen.is_visible_in_tree() \
				and not (key == "_host_setup" and screen.get("_started")):
			screen.back.emit()
			return true
	return false


func _process(delta: float) -> void:
	if not _script.is_empty():
		_play_script(delta)
	if active:
		if OS.has_feature("mobile"):
			_govern()
		_apply_fps(_still_menu() or _calm())
		_hold_tick(delta)
		# No pointer to capture or hide on a phone (the game captures the mouse for first person on a PC).
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not device_in_use:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_keyboard_avoid()
		_relabel()
		_fit_screens()
		# A flung list keeps going a little and slows to a stop.
		if _pointer < 0 and _scroll != null and is_instance_valid(_scroll) and _scroll_vel.length() > 20.0:
			_scroll_by(_scroll_vel * delta)
			_scroll_vel *= pow(0.02, delta)
		elif _pointer < 0:
			_scroll = null


## Every full-screen panel fits the screen (UiFit): a panel's filling container, directly on a CanvasLayer or
## one level under the panel's root, is drawn smaller when its content needs more than the screen has.
func _fit_screens() -> void:
	var root := get_tree().root
	var view := root.get_visible_rect().size
	for c in _all_controls():
		if not c.visible:
			continue
		var p := c.get_parent()
		if p is CanvasLayer or p == root:
			UiFit.fit(c, view)
		elif p is Control and (p as Control).visible and (p.get_parent() is CanvasLayer or p.get_parent() == root):
			UiFit.fit(c, (p as Control).size)


## A visible menu, panel or button of the game (not the touch controls) under `p` (viewport coordinates):
## a finger there is the mouse's. Only controls that stop the mouse count (MOUSE_FILTER_STOP: buttons,
## panels, the hotbar, the minimap); the full-screen HUD layers let clicks through to the world.
func gui_at(p: Vector2) -> bool:
	var root := get_tree().root
	for c in _all_controls():
		if c.mouse_filter != Control.MOUSE_FILTER_STOP or not c.is_visible_in_tree() or c.get_viewport() != root:
			continue
		if (c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)).has_point(p):
			return true
	return false


func _all_controls() -> Array[Control]:
	if _controls_dirty:
		_controls_dirty = false
		_controls.clear()
		_worded.clear()
		var root := get_tree().root
		for n in root.find_children("*", "Control", true, false):
			if (n as Control).get_viewport() == root:
				_controls.append(n)
				if not _in_capsule(n):
					_worded.append(n)
	return _controls


static func _in_capsule(n: Node) -> bool:
	while n != null:
		if n is CapsuleView or n is CapsuleLightbox or n is CapsuleEditor:
			return true
		n = n.get_parent()
	return false


## The innermost visible ScrollContainer at `p` that can scroll the way the finger went (`dir`), unless the
## finger landed on a slider (it drags the slider) or a text box.
func _scroller_at(p: Vector2, dir: Vector2) -> ScrollContainer:
	var best: ScrollContainer = null
	var root := get_tree().root
	for c in _all_controls():
		if not c.is_visible_in_tree() or c.get_viewport() != root:
			continue
		var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
		if not r.has_point(p):
			continue
		if (c is Range and not c is ScrollBar) or c is LineEdit or c is TextEdit:
			if c.mouse_filter == Control.MOUSE_FILTER_STOP:
				return null
		if c is ScrollContainer:
			var sc := c as ScrollContainer
			var vertical := absf(dir.y) >= absf(dir.x)
			var bar: ScrollBar = sc.get_v_scroll_bar() if vertical else sc.get_h_scroll_bar()
			if bar.max_value - bar.page > 1.0 and (best == null or best.is_ancestor_of(sc)):
				best = sc
	return best


func _scroll_by(d: Vector2) -> void:
	_scroll.scroll_vertical += int(round(d.y))
	_scroll.scroll_horizontal += int(round(d.x))


## The game's text names keys ("Shutter  [G]", "[F] Talk"); on a phone it names the buttons instead. One
## pass over the visible labels and buttons each frame (after the game set them) rather than a branch at each
## of the hundreds of places that write such text: a button drops its key ("Shutter"), a label reads as the
## buttons ("[USE] Talk"). Text only changes when it differs, so a label is reshaped only when the game
## rewrote it.
func _relabel() -> void:
	_all_controls()   # refreshes _worded too
	for c in _worded:
		if not (c is Label or c is Button or c is RichTextLabel) or not c.is_visible_in_tree():
			continue
		var t: String = c.text
		var want := TouchRules.strip_keys(t) if c is Button else TouchRules.touchify(t)
		if want != t:
			c.text = want


## The on-screen keyboard covers the bottom of the screen: lift the panel holding the text box being typed
## in until the box shows above it, and put it back when the keyboard closes.
func _keyboard_avoid() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var kb_px := DisplayServer.virtual_keyboard_get_height() if OS.has_feature("mobile") else 0
	var layer: CanvasLayer = null
	if kb_px > 0 and (focus is LineEdit or focus is TextEdit):
		layer = _layer_of(focus)
	if _kb_layer != layer:
		# Put the layer lifted before back where it was (if it is still there).
		if _kb_layer != null and is_instance_valid(_kb_layer):
			_kb_layer.offset.y += _kb_shift
		_kb_layer = null
		_kb_shift = 0.0
	if layer == null:
		return
	var root := get_tree().root
	var kb_top := root.get_visible_rect().size.y * (1.0 - float(kb_px) / maxf(1.0, float(root.size.y)))
	var base := layer.offset.y + _kb_shift   # where the layer sits without the lift
	var bottom := (focus as Control).get_global_rect().end.y + base
	var want := maxf(0.0, bottom + 16.0 - kb_top)
	layer.offset.y = base - want
	_kb_layer = layer
	_kb_shift = want


## Test flag --touch-script: fingers down, dragged and lifted at set times, as a phone would send them
## (through Input, in window pixels), so a test run can hold the move stick or the fire button.
func _play_script(delta: float) -> void:
	_script_t += delta
	var win := Vector2(get_tree().root.size)
	while not _script.is_empty() and float(_script[0].t) <= _script_t:
		var s: Dictionary = _script.pop_front()
		var at: Vector2 = s.at * win
		var e: InputEvent
		if s.kind == "drag":
			var d := InputEventScreenDrag.new()
			d.index = s.i
			d.position = at
			d.relative = at - _script_last.get(s.i, at)
			d.screen_relative = d.relative
			e = d
		else:
			var t := InputEventScreenTouch.new()
			t.index = s.i
			t.position = at
			t.pressed = s.kind == "down"
			e = t
		_script_last[s.i] = at
		print("TOUCH ", s.kind, " ", s.i, " ", at, " t=%.2f" % _script_t)
		Input.parse_input_event(e)


static func _layer_of(n: Node) -> CanvasLayer:
	var p := n.get_parent()
	while p != null:
		if p is CanvasLayer:
			return p
		p = p.get_parent()
	return null
