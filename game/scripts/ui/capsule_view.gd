class_name CapsuleView
extends Control
## The opened memory capsule (chapter 5, and the editor's preview): a warm night-sky backdrop with drifting
## hearts, the title, a wall of pixel-art polaroids of their photos that sway gently, and the letter typing
## itself out on a paper card. Videos play in a frame below the letter (Ogg Theora). Esc or Close leaves.

signal closed

const PAPER := Color("fbf6e4")
const INK := Color("3a2a3f")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const CREAM := Color("fff4d6")

var data: Dictionary = {}
var _t := 0.0
var _polaroids: Array[Control] = []
var _letter: Label
var _video: VideoStreamPlayer
var _video_i := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if data.is_empty():
		data = CapsuleRules.load_data()
	var title := SummaryScreen.text_label(str(data.get("title", "Happy Monthsarry!")), 54, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-500, 26)
	title.custom_minimum_size = Vector2(1000, 0)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	title.add_theme_constant_override("outline_size", 10)
	add_child(title)
	# Photo wall on the left two thirds.
	var photos: Array = data.get("photos", [])
	var cols := 4
	for i in photos.size():
		var p := _polaroid(str(photos[i]), i)
		p.position = Vector2(60 + (i % cols) * 205, 130 + (i / cols) * 230)
		p.rotation = deg_to_rad([-6.0, 4.0, -2.0, 7.0, -5.0, 3.0][i % 6])
		add_child(p)
		_polaroids.append(p)
		p.modulate.a = 0.0
		p.create_tween().tween_property(p, "modulate:a", 1.0, 0.5).set_delay(0.3 + i * 0.12)
	# The letter on a paper card on the right.
	var card := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = PAPER
	cs.set_corner_radius_all(10)
	cs.set_content_margin_all(28)
	cs.shadow_color = Color(0, 0, 0, 0.35)
	cs.shadow_size = 12
	card.add_theme_stylebox_override("panel", cs)
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	card.position = Vector2(-640, 130)
	card.custom_minimum_size = Vector2(580, 0)
	card.rotation = deg_to_rad(-1.5)
	_letter = SummaryScreen.text_label(str(data.get("letter", "")), 20, INK, true)
	_letter.custom_minimum_size = Vector2(524, 0)
	_letter.visible_ratio = 0.0
	card.add_child(_letter)
	add_child(card)
	var n := str(data.get("letter", "")).length()
	create_tween().tween_property(_letter, "visible_ratio", 1.0, clampf(n * 0.035, 1.5, 40.0)).set_delay(1.2)
	# Videos.
	if not (data.get("videos", []) as Array).is_empty():
		_video = VideoStreamPlayer.new()
		_video.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_video.position = Vector2(-640, -330)
		_video.size = Vector2(480, 270)
		_video.expand = true
		_video.finished.connect(_next_video)
		add_child(_video)
		_play_video(0)
	var close := UiKit.button("Close", CREAM, "md")
	close.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	close.position = Vector2(40, -80)
	close.pressed.connect(_close)
	add_child(close)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.6)


func _polaroid(name: String, i: int) -> Control:
	var frame := PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("fffdf6")
	fs.content_margin_left = 10
	fs.content_margin_right = 10
	fs.content_margin_top = 10
	fs.content_margin_bottom = 34
	fs.shadow_color = Color(0, 0, 0, 0.3)
	fs.shadow_size = 8
	frame.add_theme_stylebox_override("panel", fs)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(170, 170)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # chunky pixels: the game's look
	var img := Image.load_from_file(ProjectSettings.globalize_path(CapsuleRules.dir + "/" + name))
	if img:
		tr.texture = ImageTexture.create_from_image(CapsuleRules.pixelate(img, 80))
	frame.add_child(tr)
	frame.pivot_offset = Vector2(95, 107)
	frame.set_meta("phase", float(i) * 0.9)
	return frame


func _play_video(i: int) -> void:
	var vids: Array = data.get("videos", [])
	if vids.is_empty():
		return
	_video_i = i % vids.size()
	var path := ProjectSettings.globalize_path(CapsuleRules.dir + "/" + str(vids[_video_i]))
	if not FileAccess.file_exists(path) or CapsuleRules.ext(path) != "ogv":
		return
	var st := VideoStreamTheora.new()
	st.file = path
	_video.stream = st
	_video.play()


func _next_video() -> void:
	_play_video(_video_i + 1)


func _process(delta: float) -> void:
	_t += delta
	for p in _polaroids:
		p.rotation += sin(_t * 0.8 + float(p.get_meta("phase"))) * 0.0006
	queue_redraw()


func _draw() -> void:
	# Night sky gradient with a warm horizon and drifting hearts.
	var h := size.y
	var top := Color("1b1530")
	var bottom := Color("6b2f4a")
	for i in 24:
		var a := float(i) / 24.0
		draw_rect(Rect2(0, a * h, size.x, h / 24.0 + 1.0), top.lerp(bottom, a))
	for k in 18:
		var x := fmod(float(k) * 97.0 + _t * (12.0 + k % 5 * 4.0), size.x)
		var y := h - fmod(_t * (18.0 + k % 4 * 6.0) + k * 61.0, h + 40.0)
		var s := 5.0 + float(k % 3) * 3.0
		var c := Color(ROSE, 0.25 + 0.1 * float(k % 3))
		draw_circle(Vector2(x - s * 0.5, y), s * 0.55, c)
		draw_circle(Vector2(x + s * 0.5, y), s * 0.55, c)
		draw_colored_polygon(PackedVector2Array([Vector2(x - s * 1.05, y + s * 0.15), Vector2(x + s * 1.05, y + s * 0.15), Vector2(x, y + s * 1.25)]), c)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	closed.emit()
	queue_free()
