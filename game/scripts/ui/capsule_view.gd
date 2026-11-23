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
## Shown inside memory chapter 5: no Close button or Esc; a hint to press F appears after `hint_after` s.
var embedded := false
var hint_after := 12.0
var _hint: Label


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
	if embedded:
		_hint = SummaryScreen.text_label("Press F to go on", 22, CREAM)
		_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_hint.position = Vector2(40, -70)
		_hint.modulate.a = 0.0
		add_child(_hint)
	else:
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
	if _hint and _t > hint_after:
		_hint.modulate.a = minf(1.0, _hint.modulate.a + delta) * (0.75 + 0.25 * sin(_t * 3.0))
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
	# Queenchie and Queenie play along the bottom: run, stop, sit and pant, run back.
	_pup(_t, h - 46.0, Color("d9a35b"), Color("a8642e"), Color("f6ead2"), true)
	_pup(_t + 3.7, h - 40.0, Color("1d1a1e"), Color("4a3a30"), Color("9a9aa2"), false)


## A fluffy shih tzu drawn in code. Its x follows a run-and-rest cycle along the bottom-left of the screen.
func _pup(t: float, ground: float, coat: Color, ears: Color, muzzle: Color, heart: bool) -> void:
	var span := minf(size.x * 0.52, 900.0)
	var cycle := fmod(t, 10.0)
	var u := 0.0
	var running := true
	if cycle < 4.0:
		u = cycle / 4.0
	elif cycle < 5.5:
		u = 1.0
		running = false
	elif cycle < 9.0:
		u = 1.0 - (cycle - 5.5) / 3.5
	else:
		running = false
	var dir := 1.0 if cycle < 5.5 else -1.0
	var x := 300.0 + u * span  # clear of the Close button
	var bounce := absf(sin(t * 14.0)) * 7.0 if running else 0.0
	var c := Vector2(x, ground - 30.0 - bounce)
	var zoom := 1.7  # drawn bigger, scaled about the paws
	draw_set_transform(Vector2(x, ground) * (1.0 - zoom), 0.0, Vector2(zoom, zoom))
	# Legs (paddle while running).
	for k in 4:
		var lx := c.x + (-16.0 + k * 11.0) * dir
		var sw := sin(t * 14.0 + k * 1.6) * 6.0 if running else 0.0
		draw_rect(Rect2(lx - 4.0 + sw, c.y + 10.0, 8.0, 18.0 + bounce * 0.3), coat.darkened(0.1))
	# Fluffy body and tail.
	for k in 7:
		draw_circle(c + Vector2((-20.0 + k * 6.0) * dir, sin(k * 1.9) * 3.0), 15.0, coat)
	draw_circle(c + Vector2(-30.0 * dir, -12.0 + sin(t * 9.0) * 3.0), 10.0, coat.lightened(0.08))
	# Head: a fur ball with a fringe, hanging ears, cream muzzle, nose, eyes, tongue.
	var hc := c + Vector2(26.0 * dir, -18.0)
	for k in 10:
		var a := TAU * k / 10.0
		draw_circle(hc + Vector2(cos(a), sin(a)) * 13.0, 9.0, coat)
	draw_circle(hc, 17.0, coat)
	for side in [-1.0, 1.0]:
		draw_circle(hc + Vector2(side * 15.0, 8.0), 9.0, ears)
	draw_circle(hc + Vector2(6.0 * dir, 6.0), 10.0, muzzle)
	draw_circle(hc + Vector2(9.0 * dir, 2.0), 3.6, Color("120d0c"))
	for side in [-1.0, 1.0]:
		draw_circle(hc + Vector2(dir * 2.0 + side * 7.0, -4.0), 3.0, Color("120d0c"))
		draw_circle(hc + Vector2(dir * 2.0 + side * 7.0 + 1.0, -5.0), 1.0, Color.WHITE)
	if not running or fmod(t, 1.2) < 0.6:
		draw_circle(hc + Vector2(8.0 * dir, 13.0 + absf(sin(t * 10.0)) * 2.0), 4.0, Color("ff8fa8"))  # tongue out, panting
	if heart:
		var hp := hc + Vector2(-6.0 * dir, -20.0)
		draw_circle(hp + Vector2(-4, 0), 5.0, Color("e8433d"))
		draw_circle(hp + Vector2(4, 0), 5.0, Color("e8433d"))
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-9, 1), hp + Vector2(9, 1), hp + Vector2(0, 11)]), Color("e8433d"))
		draw_rect(Rect2(c + Vector2(-8.0, -4.0), Vector2(18.0, 10.0)), Color("c7362f"))  # red harness
	# Sitting: a little heart pops up.
	if not running:
		var rise := fmod(t * 0.9, 1.0)
		var hp2 := hc + Vector2(0, -36.0 - rise * 26.0)
		var col := Color(ROSE, 1.0 - rise)
		draw_circle(hp2 + Vector2(-3, 0), 4.0, col)
		draw_circle(hp2 + Vector2(3, 0), 4.0, col)
		draw_colored_polygon(PackedVector2Array([hp2 + Vector2(-7, 1), hp2 + Vector2(7, 1), hp2 + Vector2(0, 9)]), col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _unhandled_input(event: InputEvent) -> void:
	if not embedded and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	closed.emit()
	queue_free()
