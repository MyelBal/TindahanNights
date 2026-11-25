class_name CapsuleLightbox
extends Control
## A photo or video from the memory wall, opened big. The world behind softens (blurred and dimmed); the
## picture sits in a keepsake frame: a gold edge, a cream mat with a thin rose line, little gold hearts on
## the corners and a caption strip ("Photo 3 of 12"). Round buttons on the sides step to the previous and
## next card; videos get a control bar (previous, play / pause, next, a progress line with the time, sound
## on / off). Keys: Left / Right (A / D), Space, M, Esc. Clicking outside the frame closes it.

signal closed

const GOLD := Color("ffd166")
const GOLD_DARK := Color("b8862e")
const CREAM := Color("fff8e8")
const ROSE := Color("ff7aa8")
const INK := Color("3a2a3f")
const MAT := 22.0       # the cream mat around the picture
const EDGE := 8.0       # the gold edge
const CAPTION := 46.0   # the strip under the picture
const BAR := 64.0       # the video control bar
const VIDEO_MIN_W := 560.0   # a portrait video sits letterboxed in a wider screen, so its controls have room
var _screen := Rect2()   # where the picture or video sits inside the mat

var items: Array = []   # CapsuleRules.wall_items
var index := 0
var _shade: ColorRect
var _frame: Control
var _pic: TextureRect
var _video: VideoStreamPlayer
var _pic_size := Vector2(800, 600)
var _btns := {}
var _progress: Control
var _time: Label
var _caption: Label
var _muted := false
var _duck := 0.0
var _heart: ImageTexture
var _fade := 0.0
var _video_len := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_heart = CapsuleScene.heart_texture()
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float fade = 0.0;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 3.5 * fade).rgb;
	vec3 tint = vec3(0.08, 0.05, 0.12);
	float vig = smoothstep(0.95, 0.25, distance(UV, vec2(0.5)));
	COLOR = vec4(mix(c, tint, 0.62 * fade) * mix(1.0, vig, 0.5 * fade), 1.0);
}"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_shade.material = sm
	add_child(_shade)
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_pic)
	_video = VideoStreamPlayer.new()
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_video.bus = "SFX"
	_video.finished.connect(func() -> void: _sync_buttons())
	_frame.add_child(_video)
	_caption = SummaryScreen.text_label("", 18, INK, false)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_caption)
	_time = SummaryScreen.text_label("", 16, INK, false)
	_time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_time)
	_progress = Control.new()
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.draw.connect(_draw_progress)
	_frame.add_child(_progress)
	for k in ["prev", "next", "close"]:
		_btns[k] = _round(k, 54.0 if k != "close" else 40.0)
		add_child(_btns[k])
	for k in ["vprev", "play", "vnext", "sound"]:
		_btns[k] = _round(k, 44.0)
		_frame.add_child(_btns[k])
	_btns.prev.pressed.connect(func() -> void: show_item(CapsuleRules.step(index, -1, items.size())))
	_btns.next.pressed.connect(func() -> void: show_item(CapsuleRules.step(index, 1, items.size())))
	_btns.vprev.pressed.connect(func() -> void: _step_video(-1))
	_btns.vnext.pressed.connect(func() -> void: _step_video(1))
	_btns.close.pressed.connect(close)
	_btns.play.pressed.connect(toggle_play)
	_btns.sound.pressed.connect(func() -> void:
		_muted = not _muted
		_video.volume_db = -80.0 if _muted else 0.0
		_sync_buttons())
	resized.connect(_layout)
	show_item(index)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		_fade = v
		sm.set_shader_parameter("fade", v), 0.0, 1.0, 0.35)


## Show card `i` (photo or video), with a soft pop.
func show_item(i: int) -> void:
	if items.is_empty():
		return
	index = clampi(i, 0, items.size() - 1)
	var kind: String = items[index][0]
	var file: String = items[index][1]
	_video.stop()
	_video.stream = null
	var path := ProjectSettings.globalize_path(CapsuleRules.dir + "/" + file)
	_pic.visible = kind == "photo"
	_video.visible = kind == "video"
	if kind == "photo":
		var img := Image.load_from_file(path)
		if img and not img.is_empty():
			var big := maxi(img.get_width(), img.get_height())
			if big > 1800:   # plenty for the screen, and quick to upload
				var k := 1800.0 / big
				img.resize(int(img.get_width() * k), int(img.get_height() * k), Image.INTERPOLATE_LANCZOS)
			_pic.texture = ImageTexture.create_from_image(img)
			_pic_size = Vector2(img.get_width(), img.get_height())
	else:
		_pic_size = Vector2(16, 9)
		var poster := Image.load_from_file(path + ".jpg") if FileAccess.file_exists(path + ".jpg") else null
		if poster and not poster.is_empty():
			_pic_size = Vector2(poster.get_width(), poster.get_height())
		if FileAccess.file_exists(path) and CapsuleRules.ext(path) == "ogv":
			var st := VideoStreamTheora.new()
			st.file = path
			_video.stream = st
			_video.volume_db = -80.0 if _muted else 0.0
			_video.play()
			_video_len = _video.get_stream_length()
	var photos := 0
	var videos := 0
	var nth := 0
	for j in items.size():
		if items[j][0] == "photo":
			photos += 1
		else:
			videos += 1
		if j == index:
			nth = photos if kind == "photo" else videos
	_caption.text = ("Photo %d of %d" % [nth, photos]) if kind == "photo" else ("Video %d of %d" % [nth, videos])
	_layout()
	_sync_buttons()
	_frame.pivot_offset = _frame.size * 0.5
	_frame.scale = Vector2.ONE * 0.94
	_frame.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_frame, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_frame, "modulate:a", 1.0, 0.2)


func toggle_play() -> void:
	if not _video.visible or _video.stream == null:
		return
	if not _video.is_playing():
		_video.play()   # ended: from the start
		_video.paused = false
	else:
		_video.paused = not _video.paused
	_sync_buttons()


func close() -> void:
	_video.stop()
	_set_duck(false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_frame, "modulate:a", 0.0, 0.18)
	tw.tween_method(func(v: float) -> void: (_shade.material as ShaderMaterial).set_shader_parameter("fade", v), _fade, 0.0, 0.25)
	tw.chain().tween_callback(func() -> void:
		closed.emit()
		queue_free())


func _step_video(d: int) -> void:
	var n := items.size()
	for k in range(1, n + 1):
		var j := CapsuleRules.step(index, d * k, n)
		if items[j][0] == "video":
			show_item(j)
			return


func _layout() -> void:
	var vid := _video.visible
	var avail := Vector2(size.x * 0.74, size.y * 0.74 - (BAR if vid else 0.0))
	var k := minf(avail.x / maxf(1.0, _pic_size.x), avail.y / maxf(1.0, _pic_size.y))
	var ps := (_pic_size * k).floor()
	var inner := Vector2(EDGE + MAT, EDGE + MAT)
	var sw := maxf(ps.x, minf(VIDEO_MIN_W, avail.x)) if vid else ps.x
	_screen = Rect2(inner, Vector2(sw, ps.y))
	var fs := Vector2(sw, ps.y) + inner * 2.0 + Vector2(0, CAPTION + (BAR if vid else 0.0))
	_frame.size = fs
	_frame.position = ((size - fs) * 0.5).floor()
	var at := inner + Vector2(floorf((sw - ps.x) * 0.5), 0)
	_pic.position = at
	_pic.size = ps
	_video.position = at
	_video.size = ps
	ps.x = sw   # the controls span the whole screen width
	var below := inner.y + ps.y
	if vid:
		var cy := below + 12.0
		var cx := inner.x
		for k2 in ["vprev", "play", "vnext"]:
			var b: Control = _btns[k2]
			b.position = Vector2(cx, cy)
			cx += 52.0
		_progress.position = Vector2(cx + 10.0, cy + 18.0)
		_progress.size = Vector2(maxf(40.0, ps.x - (cx - inner.x) - 190.0), 8.0)
		_time.position = Vector2(_progress.position.x + _progress.size.x + 14.0, cy + 10.0)
		(_btns.sound as Control).position = Vector2(inner.x + ps.x - 44.0, cy)
		below += BAR
	_caption.position = Vector2(inner.x + 4.0, below + 10.0)
	for k2 in ["vprev", "play", "vnext", "sound"]:
		(_btns[k2] as Control).visible = vid
	_progress.visible = vid
	_time.visible = vid
	(_btns.prev as Control).position = Vector2(_frame.position.x - 84.0, _frame.position.y + fs.y * 0.5 - 27.0)
	(_btns.next as Control).position = Vector2(_frame.position.x + fs.x + 30.0, _frame.position.y + fs.y * 0.5 - 27.0)
	(_btns.close as Control).position = _frame.position + Vector2(fs.x - 22.0, -18.0)
	var many := items.size() > 1
	(_btns.prev as Control).visible = many
	(_btns.next as Control).visible = many
	_frame.queue_redraw()


func _sync_buttons() -> void:
	var playing := _video.is_playing() and not _video.paused
	(_btns.play as RoundButton).kind = "pause" if playing else ("replay" if not _video.is_playing() and _video.stream != null and _video_len > 0.0 and _video.stream_position >= _video_len - 0.2 else "play")
	(_btns.sound as RoundButton).kind = "mute" if _muted else "sound"
	var many_videos := 0
	for it in items:
		if it[0] == "video":
			many_videos += 1
	(_btns.vprev as Control).modulate.a = 1.0 if many_videos > 1 else 0.35
	(_btns.vnext as Control).modulate.a = 1.0 if many_videos > 1 else 0.35
	for b in _btns.values():
		(b as Control).queue_redraw()
	_set_duck(playing and not _muted)


## The music steps back while a video plays with sound.
func _set_duck(on: bool) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0:
		return
	var want := -14.0 if on else 0.0
	if is_equal_approx(want, _duck):
		return
	AudioServer.set_bus_volume_db(bus, AudioServer.get_bus_volume_db(bus) - _duck + want)
	_duck = want


func _process(_d: float) -> void:
	if _video.visible:
		if _video_len <= 0.0:
			_video_len = _video.get_stream_length()
		var pos := _video.stream_position
		_time.text = CapsuleRules.time_text(pos) + ((" / " + CapsuleRules.time_text(_video_len)) if _video_len > 0.0 else "")
		_progress.queue_redraw()
		if not _video.is_playing() and (_btns.play as RoundButton).kind == "pause":
			_sync_buttons()


func _draw_progress() -> void:
	var r := Rect2(Vector2.ZERO, _progress.size)
	_progress.draw_rect(r, Color(INK, 0.15))
	var k := clampf(_video.stream_position / _video_len, 0.0, 1.0) if _video_len > 0.0 else 0.0
	_progress.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), ROSE)
	_progress.draw_circle(Vector2(r.size.x * k, r.size.y * 0.5), 7.0, ROSE)
	_progress.draw_circle(Vector2(r.size.x * k, r.size.y * 0.5), 3.0, CREAM)


## The keepsake frame: shadow, gold edge with a light top line, cream mat, rose hairline, corner hearts.
func _draw_frame() -> void:
	var r := Rect2(Vector2.ZERO, _frame.size)
	for i in 6:   # a soft layered shadow
		var g := float(6 - i) * 4.0
		_frame.draw_style_box(_flat(Color(0, 0, 0, 0.06), 14.0 + g), Rect2(r.position + Vector2(-g, -g + 10.0), r.size + Vector2(g, g) * 2.0))
	_frame.draw_style_box(_flat(GOLD_DARK, 12.0), Rect2(r.position + Vector2(0, 3), r.size))
	_frame.draw_style_box(_flat(GOLD, 12.0), r)
	_frame.draw_rect(Rect2(r.position + Vector2(12, 2), Vector2(r.size.x - 24, 2)), Color(1, 1, 1, 0.55))
	var mat := r.grow(-EDGE)
	_frame.draw_style_box(_flat(CREAM, 6.0), mat)
	var line := mat.grow(-MAT * 0.45)
	_frame.draw_rect(line, Color(ROSE, 0.55), false, 1.5)
	for c in [line.position, Vector2(line.end.x, line.position.y), Vector2(line.position.x, line.end.y), line.end]:
		_frame.draw_texture_rect(_heart, Rect2(c - Vector2(9, 9), Vector2(18, 18)), false, GOLD_DARK)
	# the picture sits on a thin dark inset
	_frame.draw_rect(_screen.grow(2), Color(INK, 0.6))
	if _video.visible:   # a dark screen behind a letterboxed video
		_frame.draw_rect(_screen, Color(0.06, 0.04, 0.08))
	# caption strip hearts
	var cy := _frame.size.y - EDGE - MAT * 0.5 - CAPTION * 0.5 + 4.0
	for j in 3:
		_frame.draw_texture_rect(_heart, Rect2(Vector2(_frame.size.x - EDGE - MAT - 22.0 - j * 22.0, cy - 2.0), Vector2(14, 14)), false, Color(ROSE, 0.5 + 0.25 * j))


static func _flat(c: Color, rad: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(int(rad))
	s.anti_aliasing = true
	return s


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not Rect2(_frame.position, _frame.size).has_point(e.position):
			close()
		accept_event()


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.keycode:
		KEY_ESCAPE:
			close()
		KEY_LEFT, KEY_A:
			show_item(CapsuleRules.step(index, -1, items.size()))
		KEY_RIGHT, KEY_D:
			show_item(CapsuleRules.step(index, 1, items.size()))
		KEY_SPACE:
			toggle_play()
		KEY_M:
			(_btns.sound as RoundButton).pressed.emit()
		_:
			return
	get_viewport().set_input_as_handled()


func _round(kind: String, d: float) -> RoundButton:
	var b := RoundButton.new()
	b.kind = kind
	b.custom_minimum_size = Vector2(d, d)
	b.size = Vector2(d, d)
	b.focus_mode = Control.FOCUS_NONE
	return b


## A round tactile button with a drawn icon: a cream disc on a gold lip, lit from above; it sinks while held.
class RoundButton extends BaseButton:
	var kind := "play"
	var _held := false

	func _ready() -> void:
		button_down.connect(func() -> void:
			_held = true
			queue_redraw())
		button_up.connect(func() -> void:
			_held = false
			queue_redraw())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		var d := size.x
		var rr := d * 0.5 - 3.0
		var lip := 4.0
		var down := lip - 1.0 if _held else 0.0
		var c := Vector2(d * 0.5, d * 0.5 - lip * 0.5)
		draw_circle(c + Vector2(0, lip + 3.0), rr + 3.0, Color(0, 0, 0, 0.18 if not _held else 0.08))   # soft shadow
		draw_circle(c + Vector2(0, lip), rr, Color("b8862e"))                                          # the lip
		var face := Color("fff8e8").lightened(0.0) if not is_hovered() else Color("ffffff")
		var fc := c + Vector2(0, down)
		draw_circle(fc, rr, face)
		draw_arc(fc, rr - 1.0, 0, TAU, 40, Color("ffd166"), 2.0, true)
		draw_arc(fc + Vector2(0, -rr * 0.2), rr * 0.7, PI * 1.15, PI * 1.85, 16, Color(1, 1, 1, 0.8 if not _held else 0.3), 2.0, true)
		var ink := Color("3a2a3f")
		var s := rr * 0.42
		match kind:
			"play":
				draw_colored_polygon(PackedVector2Array([fc + Vector2(-s * 0.6, -s), fc + Vector2(s, 0), fc + Vector2(-s * 0.6, s)]), ink)
			"pause":
				draw_rect(Rect2(fc + Vector2(-s * 0.75, -s), Vector2(s * 0.55, s * 2.0)), ink)
				draw_rect(Rect2(fc + Vector2(s * 0.2, -s), Vector2(s * 0.55, s * 2.0)), ink)
			"replay":
				draw_arc(fc, s, PI * 0.3, PI * 1.9, 20, ink, 3.0, true)
				draw_colored_polygon(PackedVector2Array([fc + Vector2(s * 0.6, -s * 1.15), fc + Vector2(s * 1.35, -s * 0.3), fc + Vector2(s * 0.35, -s * 0.2)]), ink)
			"next", "vnext":
				var w := s * (0.9 if kind == "next" else 0.75)
				draw_colored_polygon(PackedVector2Array([fc + Vector2(-w * 0.7, -w), fc + Vector2(w * 0.6, 0), fc + Vector2(-w * 0.7, w)]), ink)
				if kind == "vnext":
					draw_rect(Rect2(fc + Vector2(w * 0.6, -w), Vector2(3.0, w * 2.0)), ink)
			"prev", "vprev":
				var w2 := s * (0.9 if kind == "prev" else 0.75)
				draw_colored_polygon(PackedVector2Array([fc + Vector2(w2 * 0.7, -w2), fc + Vector2(-w2 * 0.6, 0), fc + Vector2(w2 * 0.7, w2)]), ink)
				if kind == "vprev":
					draw_rect(Rect2(fc + Vector2(-w2 * 0.6 - 3.0, -w2), Vector2(3.0, w2 * 2.0)), ink)
			"close":
				draw_line(fc + Vector2(-s, -s), fc + Vector2(s, s), ink, 3.0, true)
				draw_line(fc + Vector2(-s, s), fc + Vector2(s, -s), ink, 3.0, true)
			"sound", "mute":
				draw_colored_polygon(PackedVector2Array([fc + Vector2(-s, -s * 0.4), fc + Vector2(-s * 0.4, -s * 0.4), fc + Vector2(s * 0.2, -s),
					fc + Vector2(s * 0.2, s), fc + Vector2(-s * 0.4, s * 0.4), fc + Vector2(-s, s * 0.4)]), ink)
				if kind == "sound":
					draw_arc(fc + Vector2(s * 0.3, 0), s * 0.6, -0.9, 0.9, 10, ink, 2.0, true)
					draw_arc(fc + Vector2(s * 0.3, 0), s * 1.0, -0.9, 0.9, 12, ink, 2.0, true)
				else:
					draw_line(fc + Vector2(s * 0.5, -s * 0.5), fc + Vector2(s * 1.2, s * 0.5), Color("d8352f"), 2.5, true)
					draw_line(fc + Vector2(s * 0.5, s * 0.5), fc + Vector2(s * 1.2, -s * 0.5), Color("d8352f"), 2.5, true)
