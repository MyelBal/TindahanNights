class_name Hud
extends CanvasLayer
## Main menu (Solo / Host / Join) over the live town, plus in-game status and aim reticle.

signal solo_pressed
signal siege_pressed
signal host_pressed
signal continue_solo_pressed
signal continue_host_pressed
signal join_pressed(address: String)
signal leave_pressed
signal pause_pressed
signal tutorial_pressed
signal dev_pressed

const CREAM := Color("fff4d6")
const PLUM := Color("2b1d2e")
const ROSE := Color("ff7aa8")
const GOLD := Color("ffd166")

var _menu: Control
var backdrop: TitleBackdrop
var _status: Label
var _menu_status: Label
var _ingame: Label
var _reticle: Control
var _logo: Control
var _dev_btn: Button
var _press: Label
var _fade: ColorRect
var _intro_waiting := false
var _panel_box: Control


func _ready() -> void:
	_build_logo()
	_build_menu()
	_ingame = _label("", 22)
	_ingame.position = Vector2(24, 18)
	_ingame.visible = false
	add_child(_ingame)
	# The aim crosshair is the mouse cursor outside, so it draws above every in-game panel.
	var top := CanvasLayer.new()
	top.layer = 15
	add_child(top)
	_reticle = Reticle.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.visible = false
	top.add_child(_reticle)


## Title intro: fade from black while the camera sweeps in, the logo stamps down, "Press any key".
func play_intro(rig: CameraRig) -> void:
	_menu.visible = true
	_panel_box.visible = false
	_logo.visible = false
	_fade.visible = true
	_fade.color.a = 1.0
	rig.distance = 60.0
	rig.pitch = 70.0
	if backdrop:
		backdrop.intro()   # the title diorama's camera glides down too
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_fade, "color:a", 0.0, 2.2).set_ease(Tween.EASE_IN)
	tw.tween_property(rig, "distance", 26.0, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(rig, "pitch", 44.0, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(_stamp_logo)


func _stamp_logo() -> void:
	_fade.visible = false
	_logo.visible = true
	_logo.scale = Vector2(2.2, 2.2) * _logo_k()
	_logo.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_logo, "scale", Vector2.ONE * _logo_k(), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo, "modulate:a", 1.0, 0.2)
	tw.chain().tween_callback(func() -> void:
		_press.visible = true
		_intro_waiting = true)


func _end_intro() -> void:
	_intro_waiting = false
	_press.visible = false
	_panel_box.visible = true
	_panel_box.modulate.a = 0.0
	_panel_box.position.x -= 40
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel_box, "modulate:a", 1.0, 0.3)
	tw.tween_property(_panel_box, "position:x", _panel_box.position.x + 40, 0.3).set_ease(Tween.EASE_OUT)


func _process(_d: float) -> void:
	if _press and _press.visible:
		_press.modulate.a = 0.55 + sin(Time.get_ticks_msec() * 0.005) * 0.45


func _build_logo() -> void:
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.02, 0.05, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.visible = false
	_logo = Control.new()
	_logo.pivot_offset = Vector2(260, 90)
	_logo.scale = Vector2.ONE * _logo_k()
	# (Scaled round its pivot: on a phone, placed so the smaller logo still starts at the top-left corner.)
	_logo.position = Vector2(16, 6) - _logo.pivot_offset * (1.0 - _logo_k()) if _phone() else Vector2(64, 40)
	var top := _label("TINDAHAN", 96, GOLD)
	top.add_theme_constant_override("outline_size", 22)
	top.rotation = -0.04
	_logo.add_child(top)
	_dev_word(top)
	var bottom := _label("NIGHTS", 70, CREAM)
	bottom.add_theme_constant_override("outline_size", 20)
	bottom.position = Vector2(150, 96)
	bottom.rotation = -0.04
	_logo.add_child(bottom)
	var heart := _label("♥", 64, ROSE)
	heart.position = Vector2(430, 92)
	_logo.add_child(heart)
	_secret_heart(heart)
	var touch := get_node_or_null("/root/Touch")
	_press = _label("Tap to start" if touch != null and touch.active else "Press any key", 26, CREAM)
	_press.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_press.position = Vector2(-90, -90)
	_press.visible = false


func _input(event: InputEvent) -> void:
	if _intro_waiting and (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
		_end_intro()
		get_viewport().set_input_as_handled()


func show_menu(message := "") -> void:
	_menu.visible = true
	_logo.visible = true
	if not _intro_waiting and not _fade.visible:
		_panel_box.visible = true
	_ingame.visible = false
	_reticle.visible = false
	_menu_status.text = message
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().disable_3d = true  # the painted backdrop covers the world: don't render 3D behind it


func show_game(status: String) -> void:
	_menu.visible = false
	get_viewport().disable_3d = false
	_logo.visible = false
	_ingame.visible = false
	_reticle.visible = true
	_ingame.text = status + "\n[Esc] leave"
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## Crosshair cursor on (third person aiming) or off (the normal mouse pointer comes back).
func set_reticle(on: bool) -> void:
	_reticle.visible = on and not _menu.visible
	if not on:
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func set_menu_status(text: String) -> void:
	_menu_status.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not _menu.visible:
		pause_pressed.emit()


func _phone() -> bool:
	var t := get_node_or_null("/root/Touch")
	return t != null and bool(t.active)


## The logo's size: smaller on a phone, where the menu needs the height.
func _logo_k() -> float:
	return 0.62 if _phone() else 1.0


## The logo's heart is a secret button: three taps (or clicks) in a row open the memory-capsule setup
## (Game.open_capsule_editor, also Ctrl+Shift+L on a PC). Each tap only makes the heart beat, so it reads as
## a decoration to anyone who taps it once.
const SECRET_TAPS := 3
const SECRET_WINDOW_MS := 1400


func _secret_heart(heart: Label) -> void:
	heart.mouse_filter = Control.MOUSE_FILTER_STOP
	heart.pivot_offset = Vector2(26, 44)
	var taps: Array[int] = []
	heart.gui_input.connect(func(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			return
		heart.accept_event()
		var now := Time.get_ticks_msec()
		taps.append(now)
		while not taps.is_empty() and now - taps[0] > SECRET_WINDOW_MS:
			taps.pop_front()
		var beat := heart.create_tween()
		beat.tween_property(heart, "scale", Vector2(1.25, 1.25), 0.08)
		beat.tween_property(heart, "scale", Vector2.ONE, 0.16)
		if taps.size() >= SECRET_TAPS:
			taps.clear()
			get_node("/root/Game").open_capsule_editor())


## Developer mode (DevMode): five quick taps on the word TINDAHAN turn it on or off on this device.
func _dev_word(word: Label) -> void:
	word.mouse_filter = Control.MOUSE_FILTER_STOP
	var taps: Array = []
	word.gui_input.connect(func(e: InputEvent) -> void:
		if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			return
		word.accept_event()
		if not DevMode.available():
			return
		taps.append(Time.get_ticks_msec() / 1000.0)
		if not DevMode.unlocks(taps):
			return
		taps.clear()
		DevMode.set_on(not DevMode.on())
		if is_instance_valid(_dev_btn):
			_dev_btn.visible = DevMode.on()
		if is_instance_valid(_menu_status):
			_menu_status.text = "Developer mode on: Command center is in the menu." if DevMode.on() else "Developer mode off.")


func _label(text: String, size: int, color := CREAM) -> Label:
	return UiKit.label(text, size, color)


func _button(text: String, color: Color) -> Button:
	return UiKit.button(text, color, "lg")


func _build_menu() -> void:
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_menu)
	# The start screen is its own painted scene (not the 3D world): light, and it hides loading.
	backdrop = TitleBackdrop.new()
	_menu.add_child(backdrop)
	var phone := _phone()
	var panel := UiKit.panel(GOLD, Color(PLUM, 0.9), 18 if phone else 28)
	panel.custom_minimum_size = Vector2(440, 0)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24 if phone else 64)
	_menu.add_child(margin)
	var center := VBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(center)
	var row := HBoxContainer.new()
	center.add_child(row)
	row.add_child(panel)
	_panel_box = margin
	margin.add_theme_constant_override("margin_top", 128 if phone else 170)
	if phone:
		# Under the smaller logo to the bottom of the short screen; the buttons scroll (drag) inside it.
		margin.add_theme_constant_override("margin_bottom", 10)
		center.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_menu.add_child(_logo)
	_menu.add_child(_press)
	add_child(_fade)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10 if phone else 9)   # 9: the Endless Siege button must not push the column past a 900-high window
	if phone:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(col)
		panel.add_child(sc)
	else:
		panel.add_child(col)
	col.add_child(_label("a little store, two of us, and the long nights", 18, CREAM.darkened(0.1)))
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 10)
	pick.add_child(_label("I'm playing as", 18))
	var group := ButtonGroup.new()
	for id in ["him", "her"]:
		var b := _button("Him" if id == "him" else "Her", Color("9fc3ff") if id == "him" else ROSE)
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(90, 40)
		var on := (b.get_theme_stylebox("pressed") as TactileBox).duplicate() as TactileBox
		on.line = GOLD
		on.line_width = 4
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_stylebox_override("hover_pressed", on)
		b.button_pressed = Game.my_look == id
		b.pressed.connect(func() -> void: Game.my_look = id)
		pick.add_child(b)
	col.add_child(pick)
	var gs := get_tree().root.get_node_or_null("GameState")
	var day: int = gs.save_day() if gs else 0
	MonthsaryTitle.dress(self, backdrop, col)   # the ninth of the month: hearts, parols and "To the hill"
	if day > 0:
		var cont := _button("Continue  (Day %d)" % day, Color("7ee081"))
		if "--hold-btn" in OS.get_cmdline_user_args():   # test: show this button held down
			cont.ready.connect(func() -> void: cont.button_down.emit())
		cont.pressed.connect(func() -> void: continue_solo_pressed.emit())
		col.add_child(cont)
		var conth := _button("Continue and host", Color("a8d5a2"))
		conth.pressed.connect(func() -> void: continue_host_pressed.emit())
		col.add_child(conth)
	var solo := _button("New game (solo)" if day > 0 else "Play solo", CREAM)
	solo.pressed.connect(func() -> void: solo_pressed.emit())
	col.add_child(solo)
	var siege := _button("Endless Siege (solo)", Color("c58bff"))
	siege.pressed.connect(func() -> void: siege_pressed.emit())
	col.add_child(siege)
	var host := _button("Host a new game" if day > 0 else "Host a game", GOLD)
	host.pressed.connect(func() -> void: host_pressed.emit())
	col.add_child(host)
	# Join opens the join screen (JoinSetup: your name and the host's address).
	var join := _button("Join partner", ROSE)
	join.pressed.connect(func() -> void: join_pressed.emit(""))
	col.add_child(join)
	_menu_status = _label("", 18, ROSE)
	_menu_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	col.add_child(_menu_status)
	var how := _button("How to play", Color("8fd3c7"))
	how.pressed.connect(func() -> void: tutorial_pressed.emit())
	col.add_child(how)
	_dev_btn = _button("Command center (dev)", Color("c58bff"))
	_dev_btn.visible = DevMode.on()
	_dev_btn.pressed.connect(func() -> void: dev_pressed.emit())
	col.add_child(_dev_btn)
	var ips := Net.local_addresses()
	var hint := "Your address: %s   (Host shows it with a Copy button)" % (Net.describe_addresses(ips.slice(0, 1)) if not ips.is_empty() else "no network")
	col.add_child(_label(hint, 16))


class Reticle:
	extends Control

	var _gap_shown := 4.0

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		# Never in a story scene or while building (user: "why the crosshair is here remove it its story mode",
		# "in build mode ... only use the normal cursor"), whatever turned the reticle on.
		var sc := get_tree().current_scene
		if sc and (bool(sc.get("_in_memory")) or bool(sc.get("_build_mode"))):
			return
		# First person shoots at the centre of the view; third person at the mouse. A phone has no captured
		# mouse, so the "mouse" there is wherever a finger last lifted: the first-person crosshair went off the
		# centre or off the screen, and overhead it hung where the last tap was (user, tablet, 2026-12-03). The
		# phone's overhead view has no crosshair at all: its fire button aims by itself.
		var fp: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (sc != null and sc.has_method("is_first_person") and sc.is_first_person())
		if not fp and Touch.active:
			return
		var p := size * 0.5 if fp else get_viewport().get_mouse_position()
		var me = get_tree().current_scene.get("_me") if get_tree().current_scene else null
		var gap := 4.0
		var gun := "pistol"
		var aimed := false
		if me and is_instance_valid(me) and me.has_method("spread_cone"):
			gun = str(me.gun)
			aimed = me.is_aimed()
			# A compact crosshair: a tight gap that grows a little with the spread, blooms out on each shot
			# and settles back; aiming pulls it in.
			var kick = me.get("_kick")   # the view kick: blooms a little and settles
			var bloom := absf(float(kick.x)) / GunRules.RECOIL_CAP.x if kick != null else 0.0
			_gap_shown = lerpf(_gap_shown, 3.0 + me.spread_cone() * 1.3 + bloom * 3.0, 0.35)
			gap = _gap_shown
		var c := Color(1, 1, 1, 0.9)
		# Lines only, no rings: aiming pulls them in; the shotgun's lines sit out at the edge of its pellet
		# cone (longer, with notches) so the gap shows where the pellets land.
		if aimed:
			gap = maxf(2.0, gap * 0.6)
		var length := 8.0
		if gun == "shotgun":
			gap = 12.0 + gap * 1.5
			length = 10.0
		if me and is_instance_valid(me) and me.get("marker_kind") != null and str(me.marker_kind) != "":
			me.marker_age = float(me.marker_age) + get_process_delta_time()
			var ma := HitMarker.alpha(me.marker_age)
			if ma > 0.0:   # four short diagonal ticks just outside the crosshair gap
				var mk := HitMarker.scale_of(str(me.marker_kind))
				var mc := HitMarker.color_of(str(me.marker_kind))
				mc.a = ma
				for q in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
					var md := Vector2.from_angle(q)
					draw_line(p + md * (gap + length + 3.0), p + md * (gap + length + 3.0 + 6.0 * mk), mc, 2.0 * mk)
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var d := Vector2.from_angle(a)
			draw_line(p + d * gap + Vector2(1, 1), p + d * (gap + length) + Vector2(1, 1), Color(0, 0, 0, 0.45), 2.0)
			draw_line(p + d * gap, p + d * (gap + length), c, 2.0)
			if gun == "shotgun":   # a short cross-tick at the inner end marks the cone's edge
				var n := d.orthogonal() * 3.0
				draw_line(p + d * gap - n, p + d * gap + n, c, 1.5)
		draw_circle(p, 1.6, Color("ff7aa8"))
