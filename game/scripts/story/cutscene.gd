class_name Cutscene
extends CanvasLayer
## Plays one CutsceneSpec over the game (or over the title): a diorama in its own SubViewport world (the root's 3D is
## switched off meanwhile, so a phone draws one world), or a camera in the live world. On top: letterbox bars,
## subtitles, a title card, a skip hint. Skippable by key or tap after a short grace. It never takes control from
## the other player (nothing on the host waits for it) and it puts everything back, whichever way it ends.
##
## Autoloads (Sfx, Touch, GameState) are reached through the tree, not by name, so a headless test can play it.

signal finished(id: String, skipped: bool)

const LAYER := 88                 # over the HUD and touch controls (45), under the loading screen (90)
const GRACE := 0.5                # no skip in the first half second (a held button must not skip it)
const BAR_SHARE := 0.11
const BAR_IN := 0.35
const FADE_IN := 0.5
const FADE_OUT := 0.4
const MAX_STEP := 0.1             # one frame never advances the clock more than this (a build hitch must not eat the opening)
const CREAM := Color("fff4d6")
const GOLD := Color("ffd166")
const INK := Color("1a0e08")
const HEART_NOTES := [0.0, 2.0, 4.0, 7.0, 9.0, 12.0]
## Events that mean the world moved on: the scene ends at once (skipped).
const ABORT_EVENTS := ["memory_start", "final_boss", "capsule_open", "expedition_start", "dawn", "day_start"]

static var _current: Cutscene

var spec: CutsceneSpec
var host: Node
var _t := 0.0
var _prev_t := -1.0
var _ended := false
var _was_3d_disabled := false
var _took_3d := false
var _hidden: Array[CanvasLayer] = []
var _took_cam := false
var _root: Control
var _view: SubViewport
var _fade: ColorRect
var _bars: Array[ColorRect] = []
var _sub: Label
var _title_box: VBoxContainer
var _title_l: Label
var _title_sub: Label
var _hint: Label
var _skip_btn: Button
var _pops: Control


static func is_playing() -> bool:
	# a boss entrance is a cutscene too: the world treats the keys, the cursor and the touch controls the same
	return (is_instance_valid(_current) and not _current._ended) or BossEntranceCam.is_playing()


## Start `spec` over `host` (the world). Null when refused (one already playing, no stage, or a live scene while a memory
## or another cutscene camera holds the view); the spec's stage is freed then.
static func play(host_node: Node, spec_in: CutsceneSpec) -> Cutscene:
	if spec_in == null:
		return null
	var refuse := not is_instance_valid(host_node) or is_playing() or spec_in.stage == null
	if not refuse and spec_in.live:
		refuse = bool(host_node.get("_in_memory")) or is_instance_valid(host_node.get("_cutscene_cam"))
	if refuse:
		if is_instance_valid(spec_in.stage) and not spec_in.stage.is_inside_tree():
			spec_in.stage.free()
		return null
	var cs := Cutscene.new()
	cs.spec = spec_in
	cs.host = host_node
	_current = cs
	host_node.add_child(cs)
	return cs


## A short name card with no bars and no lock (a boss walking in mid-fight): two lines for `sec` seconds.
static func name_card(host_node: Node, card_title: String, card_sub: String, sec := 2.2) -> void:
	if host_node == null or not host_node.is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.layer = LAYER - 1
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.modulate.a = 0.0
	box.add_child(_label(card_title, 64, Color("ff4a3a"), 14))
	box.add_child(_label(card_sub, 24, CREAM, 8))
	layer.add_child(box)
	host_node.add_child(layer)
	var vp := layer.get_viewport().get_visible_rect().size
	box.position = Vector2(vp.x * 0.05, vp.y * 0.22 - 60.0)
	box.size = Vector2(vp.x * 0.9, 130.0)
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2(1.25, 1.25)
	var tw := layer.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.2)
	tw.parallel().tween_property(box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(0.1, sec - 0.6))
	tw.tween_property(box, "modulate:a", 0.0, 0.4)
	tw.tween_callback(layer.queue_free)


## An Sfx sound at an exact pitch (Sfx.play only jitters it): a rising run of chimes needs real semitones.
static func note(from: Node, sfx_name: String, semitones: float, volume_db := 0.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	var sfx := from.get_tree().root.get_node_or_null("Sfx")
	if sfx == null:
		return
	var st = (sfx.get("_streams") as Dictionary).get(sfx_name)
	if st == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.stream = st
	p.volume_db = volume_db
	p.pitch_scale = pow(2.0, semitones / 12.0)
	from.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


static func _label(text: String, size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", outline)
	return l


func skip() -> void:
	_end(true)


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var vp := get_viewport()
	if not spec.live:
		_was_3d_disabled = vp.disable_3d
		vp.disable_3d = true
		_took_3d = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var me = host.get("_me")
	if is_instance_valid(me):
		me.set_locked(true)
	if spec.live:
		for l: CanvasLayer in host.find_children("*", "CanvasLayer", true, false):
			if l != self and l.visible:
				l.visible = false
				_hidden.append(l)
		host.add_child(spec.stage)
		if host.has_method("set_cutscene_camera"):
			host.set_cutscene_camera(spec.stage.get("cam"))
			_took_cam = true
	else:
		_view.add_child(spec.stage)
	if spec.stage.get("cam") == null:   # a stage builds its camera in its own _ready, which has run by now
		push_warning("Cutscene %s: its stage has no camera" % spec.id)
		_end(true)
		return
	if spec.music != "":
		Snd.music(host, spec.music)
	var gs := get_tree().root.get_node_or_null("GameState")
	if gs:
		gs.event.connect(_on_event)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # how Touch.gui_at hands a finger over as the mouse
	_root.gui_input.connect(_gui_input_root)
	add_child(_root)
	if not spec.live:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(box)
		_view = SubViewport.new()
		_view.own_world_3d = true
		_view.msaa_3d = Viewport.MSAA_DISABLED
		_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		GraphicsQuality.apply_viewport(_view, GraphicsQuality.current())
		_view.audio_listener_enable_3d = false
		box.add_child(_view)
	_pops = Control.new()
	_pops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pops.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 2:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(r)
		_bars.append(r)
	_sub = _label("", 30, CREAM, 10)
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_root.add_child(_sub)
	_title_box = VBoxContainer.new()
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.modulate.a = 0.0
	_title_l = _label(spec.title, 64, GOLD, 14)
	_title_sub = _label(spec.subtitle, 24, CREAM, 8)
	_title_box.add_child(_title_l)
	_title_box.add_child(_title_sub)
	_root.add_child(_title_box)
	_root.add_child(_pops)
	_hint = _label("", 18, CREAM, 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(_hint)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_fade)
	if spec.tap_hearts:
		_skip_btn = Button.new()
		_skip_btn.text = "Skip"
		_skip_btn.custom_minimum_size = Vector2(96, 64)
		_skip_btn.focus_mode = Control.FOCUS_NONE
		_skip_btn.add_theme_font_size_override("font_size", 26)
		_skip_btn.pressed.connect(func() -> void: if _t >= GRACE: skip())
		_root.add_child(_skip_btn)


func _process(delta: float) -> void:
	if _ended:
		return
	var step := minf(delta, MAX_STEP)
	_t += step
	if is_instance_valid(spec.stage) and spec.stage.has_method("scene_time"):
		spec.stage.scene_time(_t, step)
	for c in CutsceneSpec.cues_due(spec.cues, _prev_t, _t):
		note(self, str(c[1]), float(c[3]) if c.size() > 3 else 0.0, float(c[2]) if c.size() > 2 else 0.0)
	_prev_t = _t
	_layout()
	if _t >= spec.length:
		_end(false)


## Bars, subtitle, title card and fades for the clock `_t`.
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var out_k := clampf((_t - (spec.length - FADE_OUT)) / FADE_OUT, 0.0, 1.0)
	var bar_k := minf(_t / BAR_IN, 1.0 - out_k)
	var bar_full := vp.y * BAR_SHARE
	var h := bar_full * ease(clampf(bar_k, 0.0, 1.0), 0.6)
	_bars[0].position = Vector2.ZERO
	_bars[0].size = Vector2(vp.x, h)
	_bars[1].position = Vector2(0, vp.y - h)
	_bars[1].size = Vector2(vp.x, h)
	var ln := CutsceneSpec.line_at(spec.lines, _t)
	_sub.text = ln.text
	_sub.modulate.a = float(ln.alpha)
	_sub.position = Vector2(vp.x * 0.1, vp.y - bar_full - 104.0)
	_sub.size = Vector2(vp.x * 0.8, 96.0)
	_title_box.visible = spec.title_at >= 0.0
	if spec.title_at >= 0.0:
		var k := _t - spec.title_at
		var a := clampf(minf(k / 0.3, (spec.title_sec - k) / 0.4), 0.0, 1.0) if k >= 0.0 else 0.0
		_title_box.modulate.a = a
		_title_box.position = Vector2(vp.x * 0.05, vp.y * 0.3)
		_title_box.size = Vector2(vp.x * 0.9, vp.y * 0.3)
		_title_box.pivot_offset = _title_box.size * 0.5
		var pop := 1.0 + 0.2 * (1.0 - clampf(k / 0.3, 0.0, 1.0)) + 0.03 * clampf(k / spec.title_sec, 0.0, 1.0)
		_title_box.scale = Vector2(pop, pop)
	var touch := _touch_on()
	_hint.text = "Tap to skip" if touch else "Space  Skip"
	_hint.visible = not spec.tap_hearts or not touch
	_hint.modulate.a = 0.75 * clampf(bar_k, 0.0, 1.0)
	_hint.size = Vector2(260.0, 28.0)
	_hint.position = Vector2(vp.x - 260.0 - 24.0, vp.y - bar_full * 0.5 - 14.0)
	_fade.color.a = maxf(1.0 - _t / FADE_IN, out_k)
	if _skip_btn != null:
		var safe := _safe_rect(vp)
		_skip_btn.size = Vector2(maxf(96.0, _skip_btn.size.x), maxf(64.0, _skip_btn.size.y))
		_skip_btn.position = Vector2(safe.end.x - _skip_btn.size.x - 16.0, safe.position.y + 16.0)
		_skip_btn.modulate.a = 0.85


func _safe_rect(vp: Vector2) -> Rect2:
	var touch := get_tree().root.get_node_or_null("Touch")
	if touch and touch.has_method("safe_rect"):
		return touch.safe_rect()
	return Rect2(Vector2.ZERO, vp)


func _touch_on() -> bool:
	var touch := get_tree().root.get_node_or_null("Touch")
	return touch != null and bool(touch.get("active"))


## Keys only count when pressed: a release goes on to the game, or a held fire button would stick.
func _input(event: InputEvent) -> void:
	if _ended or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		if _t >= GRACE:
			skip()


func _gui_input_root(event: InputEvent) -> void:
	if _ended or not (event is InputEventMouseButton):
		return
	var m := event as InputEventMouseButton
	if not m.pressed or m.button_index != MOUSE_BUTTON_LEFT:
		return
	if spec.tap_hearts:
		_pop_heart(m.position)
	elif _t >= GRACE:
		skip()


## A heart under the finger, rising and fading, with a note: a tap in the Monthsary is a gift, not a skip.
func _pop_heart(at: Vector2) -> void:
	if _pops.get_child_count() >= 24:
		return
	var l := _label("♥", 44, Color("ff6b9a"), 8)
	l.size = Vector2(56.0, 56.0)
	l.position = at - l.size * 0.5
	_pops.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 140.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9)
	tw.tween_callback(l.queue_free)
	note(self, "chime", float(HEART_NOTES[randi() % HEART_NOTES.size()]), -10.0)


func _on_event(event_name: String, _data: Dictionary) -> void:
	if event_name in ABORT_EVENTS:
		_end(true)


func _exit_tree() -> void:
	_end(true)


## The one way out (safe to call twice): give the world back, say `finished` once, go away.
func _end(skipped: bool) -> void:
	if _ended:
		return
	_ended = true
	if _current == self:
		_current = null
	if _took_3d and get_viewport() != null:
		get_viewport().disable_3d = _was_3d_disabled
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	var alive := is_instance_valid(host) and host.is_inside_tree()
	if alive:
		if _took_cam and host.has_method("set_cutscene_camera"):
			host.set_cutscene_camera(null)
		var me = host.get("_me")
		if is_instance_valid(me):
			# not `false`: the closing screen may be open under the scene
			var ui = host.get("_store_ui")
			me.set_locked(is_instance_valid(ui) and ui.has_modal())
		if host.has_method("_refresh_cursor"):
			host._refresh_cursor()
		if spec.music != "":
			Snd.music(host, _music_after())
	if is_instance_valid(spec.stage) and spec.live:
		spec.stage.queue_free()
	finished.emit(spec.id, skipped)
	queue_free()


## The track the world wants now: the phase's in a game, "day" on the title (what the title plays today).
func _music_after() -> String:
	if bool(host.get("_in_game")):
		var gs := get_tree().root.get_node_or_null("GameState")
		if gs:
			var s: Dictionary = gs.s
			return Snd.track_for(str(s.get("phase", "day")), int(host.get("_bosses_out")), CampaignRules.night_kind(s))
	return "day"
