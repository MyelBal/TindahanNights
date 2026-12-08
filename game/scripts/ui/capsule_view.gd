class_name CapsuleView
extends Control
## The memory capsule (chapter 5, and the editor's preview), shown as a 3D scene (CapsuleScene, in its own
## world through a SubViewport) with the letter over it.
##
## First the opening: on a rooftop at night he finds a ribboned tin under the bench where she sits, opens
## it, light pours out while blurred scenes from the chapters flash by, and the camera falls into the light
## (a white-gold flash). Click, Space or F skips it. Then the memory wall: the title, the letter typing
## itself onto a paper card in the middle (LetterPaper: it scrolls), and their photos and videos hanging on strings of fairy lights
## to both sides. Hovering a card lifts it; clicking opens it big (CapsuleLightbox). Esc or Close leaves.

signal closed
var _prev_mouse := Input.MOUSE_MODE_VISIBLE

const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const CREAM := Color("fff4d6")

const LETTER_Y := 124.0
const LETTER_FOOT := 118.0   # under the paper: the photo tip and the bottom row

var data: Dictionary = {}
## Shown inside memory chapter 5: no Close button or Esc; a hint to press F appears `hint_after` seconds
## after the memory wall appears.
var embedded := false
var hint_after := 12.0
var scene: CapsuleScene
var _view: SubViewport
var _box: SubViewportContainer
var _white: ColorRect
var _flash: TextureRect
var _flash_tex: Array = []
var _flash_i := -1
var _skip: Label
var _wall_ui: Control
var _letter: LetterPaper
var _hint: Label
var _tip: Label
## This player has said they read it; the partner is still reading (World).
var waiting := false
## Phones, inside chapter 5: the capsule covers the touch controls (its layer is over theirs), so "Press F" had
## no F to press (user 2026-12-03). This button holds USE ("interact") while the finger is on it.
var _go_on: Button
var _lightbox: CapsuleLightbox
var _wall_t := -1.0
var _sounds := {}
var _args := PackedStringArray()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_args = OS.get_cmdline_user_args()
	if data.is_empty():
		data = CapsuleRules.load_data()
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_view.audio_listener_enable_3d = false
	_box.add_child(_view)
	scene = CapsuleScene.new()
	scene.data = data
	scene.flash_peak.connect(_on_flash_peak)
	_view.add_child(scene)
	# the opening's overlays: chapter flashes, the white-gold flash, the skip hint
	_flash_tex = CapsuleScene.flash_textures(48)
	_flash = TextureRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate = Color(1.0, 0.92, 0.8, 0.0)
	add_child(_flash)
	_white = ColorRect.new()
	_white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_white.color = Color(1.0, 0.95, 0.84, 0.0)
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_white)
	_skip = SummaryScreen.text_label("Tap to skip" if Touch.active else "Click or Space to skip", 16, Color(CREAM, 0.55))
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.position = Vector2(-230, -48)
	_skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_skip)
	_build_wall_ui()
	_wall_ui.visible = false
	if _args.has("--capsule-wall"):   # test: straight to the wall
		scene.show_wall()
		_on_flash_peak()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


func _build_wall_ui() -> void:
	_wall_ui = Control.new()
	_wall_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wall_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wall_ui)
	var title := SummaryScreen.text_label(str(data.get("title", "Happy Monthsary!")), 50, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-500, 18)
	title.custom_minimum_size = Vector2(1000, 0)
	title.add_theme_color_override("font_outline_color", Color("2a1430"))
	title.add_theme_constant_override("outline_size", 12)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_ui.add_child(title)
	var sub := "%s%s" % [("for " + str(data.to) + "  ·  ") if str(data.get("to", "")) != "" else "",
		"%d %s together" % [int(data.get("months", 1)), "month" if int(data.get("months", 1)) == 1 else "months"]]
	var subl := SummaryScreen.text_label(sub, 18, Color(CREAM, 0.85))
	subl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	subl.position = Vector2(-300, 82)
	subl.custom_minimum_size = Vector2(600, 0)
	subl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_ui.add_child(subl)
	# the letter: a paper card in the middle, a rose heart seal at the top
	_letter = LetterPaper.new()
	_letter.text = str(data.get("letter", "")).replace("\r", "").strip_edges()
	_letter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_letter.position = Vector2(-LetterPaper.WIDTH * 0.5, LETTER_Y)
	_wall_ui.add_child(_letter)
	var seal := TextureRect.new()
	seal.texture = CapsuleScene.heart_texture()
	seal.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	seal.modulate = Color("e8433d")
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.custom_minimum_size = Vector2(44, 44)   # (a size alone is lost to the anchor preset: the seal was never drawn)
	seal.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	seal.position = Vector2(-22, 102)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_ui.add_child(seal)
	var tip := SummaryScreen.text_label("%s a photo or video to see it bigger" % ("Tap" if Touch.active else "Click"),
			15, Color(CREAM, 0.6))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	tip.custom_minimum_size = Vector2(600, 0)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.visible = not CapsuleRules.wall_items(data).is_empty()
	_wall_ui.add_child(tip)
	_tip = tip
	resized.connect(_fit_letter)
	_fit_letter()
	if embedded and Touch.active:
		_go_on = UiKit.button("Go on", GOLD, "lg")
		_go_on.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_go_on.position = Vector2(-220, -96)
		_go_on.custom_minimum_size = Vector2(180, 0)
		_go_on.focus_mode = Control.FOCUS_NONE
		_go_on.visible = false
		_go_on.button_down.connect(func() -> void: Touch.press("interact", true))
		_go_on.button_up.connect(func() -> void: Touch.press("interact", false))
		_wall_ui.add_child(_go_on)
	elif embedded:
		_hint = SummaryScreen.text_label("Press F to go on", 22, CREAM)
		_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_hint.position = Vector2(40, -70)
		_hint.modulate.a = 0.0
		_wall_ui.add_child(_hint)
	else:
		var close := UiKit.button("Close", CREAM, "md")
		close.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		close.position = Vector2(40, -80)
		close.custom_minimum_size = Vector2(140, 0)
		close.pressed.connect(_close)
		_wall_ui.add_child(close)


## The paper may be as tall as the screen lets it, and the photo tip sits under it.
func _fit_letter() -> void:
	var h := size.y if size.y > 0.0 else get_viewport_rect().size.y
	_letter.fit(h - LETTER_Y - LETTER_FOOT)
	_tip.offset_left = -300.0   # (offsets, not position: the parent may not have its size yet)
	_tip.offset_right = 300.0
	_tip.offset_top = LETTER_Y + _letter.size.y + 10.0
	_tip.offset_bottom = _tip.offset_top + 24.0


func _on_flash_peak() -> void:
	if _wall_t >= 0.0:
		return
	_wall_t = 0.0
	_skip.visible = false
	_flash.modulate.a = 0.0
	_wall_ui.visible = true
	_wall_ui.modulate.a = 0.0
	_white.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_white, "color:a", 0.0, CapsuleRules.FLASH_OUT).set_ease(Tween.EASE_OUT)
	var tw2 := create_tween()
	tw2.tween_interval(0.5)
	tw2.tween_property(_wall_ui, "modulate:a", 1.0, 0.8)
	_letter.start()
	_play_once("chime", "chime", -2.0)
	if _arg("--capsule-open", "") != "":   # test: open card N big after a moment
		var k := 0   # --capsule-open=3,0: card 3 big, then card 0 (each 3.5 s)
		for c in _arg("--capsule-open", "0").split(","):
			get_tree().create_timer(2.0 + k * 3.5).timeout.connect(func() -> void:
				if _lightbox:
					_lightbox.close()
					_lightbox = null
				open_card(int(c)))
			k += 1


## Open card `i` of the wall big.
func open_card(i: int) -> void:
	var items := CapsuleRules.wall_items(data)
	if i < 0 or i >= items.size() or _lightbox:
		return
	_lightbox = CapsuleLightbox.new()
	_lightbox.items = items
	_lightbox.index = i
	var lb := _lightbox
	_lightbox.closed.connect(func() -> void:
		if _lightbox == lb:
			_lightbox = null)
	add_child(_lightbox)
	Snd.play(self, "magic", null, -8.0)


func _arg(key: String, def: String) -> String:
	for a in _args:
		if a.begins_with(key + "="):
			return a.split("=", true, 1)[1]
	return def


func _play_once(key: String, sound: String, db := 0.0) -> void:
	if not _sounds.has(key):
		_sounds[key] = true
		Snd.play(self, sound, null, db)


func _process(delta: float) -> void:
	var visible_now := is_visible_in_tree()
	# The capsule owns the cursor while it is open: the first-person camera (or a click that reaches the
	# player) captures it again, and then nothing on the wall could be clicked.
	if visible_now and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible_now else SubViewport.UPDATE_DISABLED
	if size.x > 0.0:
		var m := get_local_mouse_position() / size * 2.0 - Vector2.ONE
		scene.set_mouse(m.clamp(Vector2(-1, -1), Vector2(1, 1)))
	if _wall_t < 0.0:
		_opening_overlays()
		return
	_wall_t += delta
	if _lightbox == null:
		var hit := scene.card_at(get_local_mouse_position() * (Vector2(_view.size) / size))
		scene.hovered = hit
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hit >= 0 else Control.CURSOR_ARROW
	else:
		scene.hovered = -1
	if _go_on and _wall_t > hint_after:
		_go_on.visible = true
		_go_on.text = "Waiting..." if waiting else "Go on"
	if _hint and _wall_t > hint_after:
		_hint.text = "Waiting for your partner to finish reading..." if waiting else "Press F to go on"
		_hint.modulate.a = minf(1.0, _hint.modulate.a + delta) * (0.75 + 0.25 * sin(_wall_t * 3.0))


## During the opening: sounds on the beats, blurred chapter scenes flashing by while the light pours out,
## and the white-gold flash building as the camera falls in.
func _opening_overlays() -> void:
	var t := scene.t
	var total := CapsuleRules.opening_length()
	if t > CapsuleRules.beat_start("kneel") + 0.9:
		_play_once("pull", "take", -4.0)
	if t > CapsuleRules.beat_start("ribbon") + 0.4:
		_play_once("ribbon", "magic", -10.0)
	if t > CapsuleRules.beat_start("lid"):
		_play_once("lid", "evolve", -6.0)
	var w := CapsuleRules.flash_window()
	if t >= w.x and t < w.y and not _flash_tex.is_empty():
		var u := (t - w.x) / 0.34
		var i := int(u)
		if i != _flash_i:
			_flash_i = i
			_flash.texture = _flash_tex[(i * 5 + 3) % _flash_tex.size()]
		var f := fmod(u, 1.0)
		var depth := (t - w.x) / maxf(0.01, w.y - w.x)
		_flash.modulate.a = sin(f * PI) * lerpf(0.28, 0.6, depth)
		_flash.pivot_offset = size * 0.5
		_flash.scale = Vector2.ONE * (1.06 - f * 0.06)
	else:
		_flash.modulate.a = 0.0
	_white.color.a = smoothstep(total - 0.75, total, t)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _wall_t >= 0.0 and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_letter.scroll_by(LetterPaper.WHEEL if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -LetterPaper.WHEEL)
		accept_event()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if _wall_t < 0.0:
			scene.skip()
			accept_event()
		elif _lightbox == null and scene.hovered >= 0:
			open_card(scene.hovered)
			accept_event()


## The keys that turn the letter's page.
func _scroll_key(key: Key) -> bool:
	match key:
		KEY_DOWN:
			_letter.scroll_by(LetterPaper.WHEEL)
		KEY_UP:
			_letter.scroll_by(-LetterPaper.WHEEL)
		KEY_PAGEDOWN:
			_letter.scroll_page(1.0)
		KEY_PAGEUP:
			_letter.scroll_page(-1.0)
		_:
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed):
		return
	if _wall_t >= 0.0 and _lightbox == null and _scroll_key(event.keycode):
		get_viewport().set_input_as_handled()
		return
	if event.echo:
		return
	if _wall_t < 0.0 and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_F]:
		scene.skip()
		if event.keycode != KEY_F:
			get_viewport().set_input_as_handled()
	elif not embedded and event.keycode == KEY_ESCAPE and _lightbox == null:
		_close()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _go_on and _go_on.button_pressed:
		Touch.press("interact", false)   # never leave USE held when the capsule closes under the finger
	Input.mouse_mode = _prev_mouse   # hand the cursor back as it was (captured in first person)


func _close() -> void:
	closed.emit()
	queue_free()
