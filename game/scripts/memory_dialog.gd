extends CanvasLayer
## Memory moment dialogue box. UI is built in code.
## Usage:
##   var d = preload("res://scripts/memory_dialog.gd").new()
##   add_child(d)
##   d.show_memory(entry, Memories.voice_path(entry.id), Memories.photo_path(entry))
##   await d.closed
## Any key / click / pad button skips the typewriter; once the text is fully
## shown, the next press closes the box and emits `closed`.

signal closed

const CHARS_PER_SEC := 32.0
const MIN_OPEN_TIME := 0.2 # ignore the press that opened the box

const COL_PANEL := Color("3a1f3d")      # dark plum
const COL_BORDER := Color("d9a86c")     # warm gold
const COL_TEXT := Color("f6ead2")       # cream
const COL_SPEAKER := Color("ffc98b")    # soft amber
const COL_HINT := Color(0.965, 0.918, 0.824, 0.55)

var _root: Control
var _panel: PanelContainer
var _speaker: Label
var _text: Label
var _hint: Label
var _photo_frame: PanelContainer
var _photo: TextureRect
var _player: AudioStreamPlayer

var _active := false
var _shown := 0.0
var _open_time := 0.0


func _init() -> void:
	layer = 20
	_build()
	visible = false


## Shows a memory entry. voice_path / photo_path may be "".
func show_memory(entry: Dictionary, voice_path: String, photo_path: String) -> void:
	_speaker.text = String(entry.get("speaker", ""))
	_speaker.visible = _speaker.text != ""
	_text.text = String(entry.get("text", ""))
	_text.visible_characters = 0
	_shown = 0.0
	_open_time = 0.0
	_hint.visible = false

	var tex := load_texture(photo_path)
	_photo.texture = tex
	_photo_frame.visible = tex != null

	_player.stop()
	# A real recording plays as is; without one (or only the robot placeholder) the speaker babbles the
	# line in the same voice the memory chapters use.
	if voice_path != "" and not voice_path.contains("/placeholder/"):
		_player.stream = load_audio(voice_path)
		if _player.stream != null and is_inside_tree():
			_player.play()
	elif is_inside_tree():
		Cine.say("her" if _speaker.text.to_lower() == "her" else "him", _text.text)

	_active = true
	visible = true
	set_process(true)


func is_text_done() -> bool:
	return _text.visible_characters < 0 or _text.visible_characters >= _text.get_total_character_count()


func close() -> void:
	if not _active:
		return
	_active = false
	_player.stop()
	visible = false
	set_process(false)
	closed.emit()


func _process(delta: float) -> void:
	if not _active:
		return
	_open_time += delta
	if not is_text_done():
		_shown += delta * CHARS_PER_SEC
		_text.visible_characters = mini(int(_shown), _text.get_total_character_count())
	_hint.visible = is_text_done()


func _input(event: InputEvent) -> void:
	if not _active or _open_time < MIN_OPEN_TIME:
		return
	var pressed := false
	if event is InputEventKey:
		pressed = event.pressed and not event.echo
	# (No InputEventScreenTouch: a tap also arrives as a mouse click, so it would skip and close at once.)
	elif event is InputEventMouseButton or event is InputEventJoypadButton:
		pressed = event.pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if is_text_done():
		close()
	else:
		_text.visible_characters = -1


## Loads an AudioStream from an imported resource or a raw .wav/.ogg file.
static func load_audio(path: String) -> AudioStream:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			return res
	if not FileAccess.file_exists(path):
		return null
	match path.get_extension().to_lower():
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
	return null


## Loads a Texture2D from an imported resource or a raw image file.
static func load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			return res
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Dialogue panel along the bottom.
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.12
	_panel.anchor_right = 0.88
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = -220
	_panel.offset_bottom = -36
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.add_theme_stylebox_override("panel", _style(COL_PANEL, 18, 3, 28))
	_root.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)

	_speaker = Label.new()
	_speaker.add_theme_color_override("font_color", COL_SPEAKER)
	_speaker.add_theme_font_size_override("font_size", 24)
	vb.add_child(_speaker)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_color_override("font_color", COL_TEXT)
	_text.add_theme_font_size_override("font_size", 28)
	_text.add_theme_constant_override("line_spacing", 6)
	vb.add_child(_text)

	_hint = Label.new()
	_hint.text = "press any key"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_color_override("font_color", COL_HINT)
	_hint.add_theme_font_size_override("font_size", 16)
	vb.add_child(_hint)

	# Optional photo, centred above the panel.
	_photo_frame = PanelContainer.new()
	_photo_frame.anchor_left = 0.5
	_photo_frame.anchor_right = 0.5
	_photo_frame.anchor_top = 1.0
	_photo_frame.anchor_bottom = 1.0
	_photo_frame.offset_left = -200
	_photo_frame.offset_right = 200
	_photo_frame.offset_top = -540
	_photo_frame.offset_bottom = -240
	_photo_frame.add_theme_stylebox_override("panel", _style(COL_TEXT, 14, 0, 10))
	_photo_frame.visible = false
	_root.add_child(_photo_frame)

	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_frame.add_child(_photo)

	_player = AudioStreamPlayer.new()
	add_child(_player)


func _style(bg: Color, radius: int, border: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = COL_BORDER
	s.set_content_margin_all(pad)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	s.anti_aliasing = true
	return s
