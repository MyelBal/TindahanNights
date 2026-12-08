class_name LoadingScreen
extends Control
## Between the menu and the game (Host, Join, Play solo; user: "add proper loading UI screen ... a built 3d
## scene of sunset ... advice tips ... changing like spinner words animating in and out ... by the end ... show
## the other side ... the MOBS ... for a brief moment"; then "make the wholesome a little longer and tells some
## story about this game" and "it will end with a monster that will be pushing its scary face while laughing
## ... through the camera then blackscreen then smoothly animated transition to the game").
##
## A golden-hour diorama (LoadingScene) under a cinema frame: the story in lines that rise in and drift out,
## tips turning over in the bottom bar beside a spinner. Once the game is ready (finish()) and the story has
## had its time (CALM_MIN, or less if the player skips), the scene turns: the creatures on the hill, then one
## lunges laughing into the lens, a hard cut to black, `done` (the world opens the game) and dismiss() opens
## the black as an iris over the store.

signal done

const STORY_LEAD := 0.7    # seconds of the plain sunset before the first story line
## How long each story line stays, in and out: long enough to read twice (user: "some are too fast i cant
## read the subtitles"), about 15 characters a second at most. Each line is its own shot of the diorama.
const STORY_SPAN := [6.4, 6.6, 7.6, 6.6, 5.8]
const STORY_EASE := 0.6    # its rise in and drift out
const CUT_DIP := 0.32      # the dip to black between two shots (seconds each side of the cut)
const REVEAL_SEC := 5.4    # the creatures: on the hill, the horde marching, the horde pouring down (LoadingScene)
const LUNGE_SEC := 1.35    # one of them, laughing, pushing its face into the camera
const BLACK_SEC := 0.5     # the cut to black before the game
const IRIS_SEC := 1.15     # dismiss(): the black opens as a circle over the game
const TIP_SEC := 4.2       # each tip in the bottom bar, in and out
const TIP_EASE := 0.4
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const BLOOD := Color("ff2a2a")
const INK := Color("0d0a14")
## The story under the sunset, one line at a time (the game's premise: the store by day, the couple, the pet).
const STORY := [
	"On a hill above the sea, in a small barangay, there is a little sari-sari store.",
	"We keep it together: one at the window, one at the shelves, and Queenchie by the door.",
	"All day the neighbors come by for bread, a cold drink and a little chismis. Every suki is known by name.",
	"And when the shutter comes down, the two of us climb up here to watch the sun set.",
	"It is a small life. A good one. One worth keeping.",
]
const TIPS := [
	"Count the change right and customers come back as suki.",
	"Salt and garlic slow the aswang down. Build them by the lanes.",
	"Pets help in the fight once they trust you. Pat them often.",
	"Two can carry the store: one at the window, one restocking.",
	"Pat your partner's head. It helps more than you think.",
	"Restock before the rush: grab a box from the bodega shelf.",
	"Use the same box again to put it back on its shelf.",
	"Evolved towers change how a fight plays. Try both branches.",
	"Upgrade the store and it grows: more windows, more customers.",
	"The memories open as the nights go by.",
]
const TURN_LINE := "...but when the sun goes down, they come."
## The story's full length: the turn never comes sooner unless the player skips (the sum of STORY_SPAN; a
## const cannot loop).
const CALM_MIN := STORY_LEAD + 6.4 + 6.6 + 7.6 + 6.6 + 5.8

var status := ""
var scene: LoadingScene
var _view: SubViewport
var _overlay: Control
var _t := 0.0
var _ready_at := -1.0
var _calm_min := CALM_MIN   # skip() shortens it to "now"
var _done := false
var _lunged := false
var _fallback := false     # the turn's streams were not ready: ordinary sounds cover it
var _fallback_rumbles := 0
var _beat := 0             # the next heartbeat the phone vibrates with
var _beats := TurnAudio.beats()
var _log_turn := "--log" in OS.get_cmdline_user_args()
var _log_next := 0.0
var _leaving := -1.0       # dismiss(): seconds into the iris opening on the game
var _tip0 := 0


## Which part of the loading screen is on at `t` seconds, when the game was ready at `ready_at` (< 0: not
## yet) and the story lasts `calm_min`: "calm" (the sunset, story and tips) until both are over, then
## "reveal" (the creatures), "lunge" (the face in the lens), "black" and "done".
static func phase(t: float, ready_at: float, calm_min := CALM_MIN) -> String:
	if ready_at < 0.0:
		return "calm"
	var r := maxf(calm_min, ready_at)
	if t < r:
		return "calm"
	if t < r + REVEAL_SEC:
		return "reveal"
	if t < r + REVEAL_SEC + LUNGE_SEC:
		return "lunge"
	if t < r + REVEAL_SEC + LUNGE_SEC + BLACK_SEC:
		return "black"
	return "done"


## When the reveal starts (the calm part never shorter than `calm_min`), or -1 while not ready.
static func reveal_at(ready_at: float, calm_min := CALM_MIN) -> float:
	return maxf(calm_min, ready_at) if ready_at >= 0.0 else -1.0


## A line that rises in, holds and drifts out over `span` seconds, `ease_sec` each way: {n (which one),
## alpha 0..1, rise in px (+ below its place rising in, - above it drifting out)}.
static func _cycle(t: float, span: float, ease_sec: float) -> Dictionary:
	var n := int(floor(t / span))
	var local := t - n * span
	var a := 1.0
	var rise := 0.0
	if local < ease_sec:
		a = local / ease_sec
		rise = (1.0 - a) * 18.0
	elif local > span - ease_sec:
		a = (span - local) / ease_sec
		rise = -(1.0 - a) * 14.0
	return {"n": n, "alpha": clampf(a, 0.0, 1.0), "rise": rise}


## The tip on screen at `t`: {index into TIPS (after `first`), alpha, rise}.
static func tip_at(t: float, first := 0) -> Dictionary:
	var c := _cycle(t, TIP_SEC, TIP_EASE)
	return {"index": (first + int(c.n)) % TIPS.size(), "alpha": c.alpha, "rise": c.rise}


## When story line `i` comes in (seconds from the start).
static func line_start(i: int) -> float:
	var at := STORY_LEAD
	for k in mini(i, STORY_SPAN.size()):
		at += float(STORY_SPAN[k])
	return at


## The story line on screen at `t`: {index into STORY (-1 before the first and after the last), alpha, rise,
## local (seconds into that line)}.
static func story_at(t: float) -> Dictionary:
	for i in STORY_SPAN.size():
		var local := t - line_start(i)
		if local >= 0.0 and local < float(STORY_SPAN[i]):
			var c := _cycle(local, float(STORY_SPAN[i]), STORY_EASE)
			return {"index": i, "alpha": c.alpha, "rise": c.rise, "local": local}
	return {"index": -1, "alpha": 0.0, "rise": 0.0, "local": 0.0}


## How black the frame is at `t` for the cut between two story shots: 1 right at a cut, 0 away from it.
static func cut_dip(t: float) -> float:
	var k := 0.0
	for i in range(1, STORY_SPAN.size()):
		k = maxf(k, 1.0 - absf(t - line_start(i)) / CUT_DIP)
	return clampf(k, 0.0, 1.0)


## The iris opening on the game, `k` 0..1 through it: the hole's radius as a share of the half diagonal
## (eased, so it starts and settles softly).
static func iris(k: float) -> float:
	var x := clampf(k, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the menu under it cannot be clicked meanwhile
	_tip0 = randi() % TIPS.size()
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	GraphicsQuality.apply_viewport(_view, GraphicsQuality.current())
	_view.audio_listener_enable_3d = false
	box.add_child(_view)
	scene = LoadingScene.new()
	_view.add_child(scene)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.turn_prepare()


## Taken away before the turn ended (the connection dropped): its sound goes with it.
func _exit_tree() -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx and not _done:
		sfx.turn_stop()


func _feel(what: String, force := false) -> void:
	var touch := get_node_or_null("/root/Touch")
	if touch and touch.has_method("feel"):
		touch.feel(what, force)


## Heartbeats in the hand, and the fallback's rumbles (played by time here: a timer could outlive the screen).
func _turn_beats(sfx: Node, since: float) -> void:
	if _beat < _beats.size() and since >= _beats[_beat]:
		_beat += 1
		_feel("heartbeat")
	if _fallback and sfx and _fallback_rumbles < 2 and since >= [2.3, 4.4][_fallback_rumbles]:
		_fallback_rumbles += 1
		sfx.play("rumble", null, 0.0, 0.0)


## --log: what is audible through the turn, every 0.25 s (nobody can hear a test run).
func _log_levels(sfx: Node, since: float, part: String) -> void:
	if since < _log_next or sfx == null:
		return
	_log_next += 0.25
	var voices: int = sfx.get_children().filter(func(n: Node) -> bool: return n is AudioStreamPlayer and n.playing).size()
	print("TURNLEVEL t=%.2f %s master=%.1f dB sfx=%.1f dB players=%d" % [since, part,
		AudioServer.get_bus_peak_volume_left_db(0, 0),
		AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("SFX"), 0), voices])


## The game is ready: the turn plays once the story has had its time. `final_status` replaces the status.
func finish(final_status := "") -> void:
	if _ready_at < 0.0:
		_ready_at = _t
	if final_status != "":
		status = final_status


## Space, Enter or a click during the story: the turn comes as soon as the game is ready (never mid-turn).
func skip() -> void:
	if phase(_t, _ready_at, _calm_min) == "calm":
		_calm_min = minf(_calm_min, _t)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip()
		accept_event()


## Every key stops here while the screen is up: Space on a title button still holding focus underneath would
## otherwise press it (Host, Join...) behind the loading screen. Space and Enter skip the story.
func _input(event: InputEvent) -> void:
	if _leaving >= 0.0 or not event is InputEventKey:
		return
	if event.is_pressed() and not event.is_echo() and is_skip_key((event as InputEventKey).keycode):
		skip()
	get_viewport().set_input_as_handled()


static func is_skip_key(keycode: Key) -> bool:
	return keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]


## After `done`: the black opens as an iris over the game, then this frees itself.
func dismiss() -> void:
	if _leaving < 0.0:
		_leaving = 0.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		(_view.get_parent() as Control).visible = false


func _process(delta: float) -> void:
	if _leaving >= 0.0:
		_leaving += delta
		_overlay.queue_redraw()
		if _log_turn and _done:
			_log_levels(get_node_or_null("/root/Sfx"), _t - reveal_at(_ready_at, _calm_min) + _leaving, "iris")
		if _leaving >= IRIS_SEC:
			queue_free()
		return
	_t += delta
	var ph := phase(_t, _ready_at, _calm_min)
	var sfx := get_node_or_null("/root/Sfx")
	if ph == "calm":   # each story line is its own shot; before the first, the first; after the last, the last
		var st := story_at(_t)
		var last := STORY_SPAN.size() - 1
		if int(st.index) >= 0:
			scene.set_shot(int(st.index), float(st.local))
		else:
			scene.set_shot(0 if _t < STORY_LEAD else last, _t - (STORY_LEAD if _t < STORY_LEAD else line_start(last)))
	if ph == "reveal" and not scene.scared:
		scene.scare()
		if sfx:
			_fallback = not sfx.turn_start()
			if _fallback:
				sfx.play("boss_sting", null, 0.0, 0.0)
				sfx.play("rumble", null, 0.0, 0.0)
	if ph == "lunge" and not _lunged:
		_lunged = true
		scene.lunge()
		_feel("scare", true)
		if sfx and (_fallback or not sfx.turn_hit()):
			_fallback = true
			sfx.play("stab", null, -2.0, 0.0)
			sfx.play("laugh", null, 2.0, 0.0)
	if ph == "black" and _view.render_target_update_mode != SubViewport.UPDATE_DISABLED:
		# The cut: the face hits the lens, a hit, and nothing.
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		if sfx and _fallback:
			sfx.play("stab", null, -2.0, 0.0)
	if ph != "calm":
		var since := _t - reveal_at(_ready_at, _calm_min)
		if ph == "reveal":
			_turn_beats(sfx, since)
		if _log_turn:
			_log_levels(sfx, since, ph)
	if ph == "done" and not _done:
		_done = true
		done.emit()
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	var w := size.x
	var h := size.y
	if _leaving >= 0.0:
		_draw_iris(w, h, iris(_leaving / IRIS_SEC))
		return
	var font := get_theme_default_font()
	var ph := phase(_t, _ready_at, _calm_min)
	if ph == "black" or ph == "done":
		_overlay.draw_rect(Rect2(0, 0, w, h), Color.BLACK)
		return
	var since := _t - reveal_at(_ready_at, _calm_min) if _ready_at >= 0.0 else -1.0
	# The lightning's white flash sits under the bars, so the frame stays black around it.
	if ph != "calm" and since < 0.12:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(1, 0.92, 0.92, 0.5 * (1.0 - since / 0.12)))
	# The cinema frame: black bars that close in a little at the turn.
	var bar := h * (0.085 + (0.03 * clampf(since / 0.3, 0.0, 1.0) if since >= 0.0 else 0.0))
	_overlay.draw_rect(Rect2(0, 0, w, bar), INK)
	_overlay.draw_rect(Rect2(0, h - bar, w, bar), INK)
	if ph == "calm":
		var dip := cut_dip(_t)   # under the bars and the text: a cut between two shots
		if dip > 0.0:
			_overlay.draw_rect(Rect2(0, bar, w, h - bar * 2.0), Color(0, 0, 0, dip))
		_draw_calm(font, w, h, bar)
	else:
		_draw_turn(font, w, h, bar, since)
	# Fade in from black at the start.
	var open := clampf(_t / 0.8, 0.0, 1.0)
	if open < 1.0:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 1.0 - open))


func _touch_active() -> bool:
	var touch := get_node_or_null("/root/Touch")
	return touch != null and touch.get("active") == true


func _draw_calm(font: Font, w: float, h: float, bar: float) -> void:
	# A warm glow along the bottom, the title in the top bar, the skip hint across from it.
	for i in 8:
		var k := float(i) / 8.0
		_overlay.draw_rect(Rect2(0, h - bar - h * 0.16 * (1.0 - k), w, h * 0.02), Color(0.08, 0.03, 0.06, 0.045))
	_text(font, Vector2(40, bar * 0.62), "TINDAHAN NIGHTS", 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT, w)
	_text(font, Vector2(w * 0.5 - 40, bar * 0.62), "Tap to skip" if _touch_active() else "Space  Skip", 16, Color(CREAM, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, w * 0.5)
	# The spinner (eight dots chasing round) and the status, bottom left.
	var c := Vector2(56, h - bar * 0.5)
	for i in 8:
		var a := TAU * i / 8.0 + _t * 5.0
		var head := float(i) / 7.0
		_overlay.draw_circle(c + Vector2.from_angle(a) * 13.0, 2.2 + head * 2.0, Color(GOLD, 0.2 + head * 0.8))
	_text(font, c + Vector2(30, 7), status, 20, CREAM, HORIZONTAL_ALIGNMENT_LEFT, w * 0.4)
	# The tip, bottom right in the bar: turns over now and then.
	var tip := tip_at(_t, _tip0)
	var ty := h - bar * 0.5 + 6.0 + float(tip.rise) * 0.5
	var tw := w * 0.52
	_text(font, Vector2(w - 40 - tw, ty), "TIP   " + str(TIPS[int(tip.index)]), 17, Color(CREAM.darkened(0.1), float(tip.alpha)), HORIZONTAL_ALIGNMENT_RIGHT, tw)
	# The story, centred above the bottom bar: each line rises in, holds, drifts out.
	var s := story_at(_t)
	if int(s.index) >= 0:
		var y := h - bar - 92.0 + float(s.rise)
		var lw := minf(w * 0.72, 980.0)
		var at := Vector2((w - lw) * 0.5, y)
		var line := str(STORY[int(s.index)])
		var col := Color(CREAM, float(s.alpha))
		_overlay.draw_multiline_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, lw, 30, 2, 7, Color(INK, col.a * 0.85))
		_overlay.draw_multiline_string(font, at, line, HORIZONTAL_ALIGNMENT_CENTER, lw, 30, 2, col)


func _draw_turn(font: Font, w: float, h: float, bar: float, since: float) -> void:
	# A red vignette that pulses, harder as the face comes.
	var lunge := clampf((since - REVEAL_SEC) / LUNGE_SEC, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(since * (18.0 + lunge * 20.0))
	for i in 10:
		var k := float(i) / 10.0
		var edge := w * (0.06 + lunge * 0.05) * (1.0 - k)
		var col := Color(0.55, 0.0, 0.02, 0.06 + 0.04 * pulse + lunge * 0.04)
		_overlay.draw_rect(Rect2(0, 0, edge, h), col)
		_overlay.draw_rect(Rect2(w - edge, 0, edge, h), col)
	# The line, shaking, in the bottom bar (bright at once; it goes as the face comes).
	var a := clampf((since - 0.12) / 0.15, 0.0, 1.0) * (1.0 - lunge)
	var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-1.5, 1.5)) * (1.0 - clampf(since, 0.0, 1.0) * 0.6)
	_text(font, Vector2(0, h - bar * 0.42) + jitter, TURN_LINE, 30, Color(BLOOD.lightened(0.15), a), HORIZONTAL_ALIGNMENT_CENTER, w)


## Black everywhere except a circle at the centre, `r` (0..1 of the half diagonal) wide, with a soft edge.
func _draw_iris(w: float, h: float, r: float) -> void:
	var c := Vector2(w, h) * 0.5
	var outer := Vector2(w, h).length() * 0.5 + 4.0
	var hole := r * outer
	var soft := 70.0
	var inner := maxf(0.0, hole - soft)
	var steps := 72
	var black := PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK])
	var edge := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color.BLACK, Color.BLACK])
	var uvs := PackedVector2Array()
	for i in steps:
		var a0 := TAU * i / steps
		var a1 := TAU * (i + 1) / steps
		var d0 := Vector2.from_angle(a0)
		var d1 := Vector2.from_angle(a1)
		# (Primitives: a polygon cannot be triangulated while the hole is still a point.)
		_overlay.draw_primitive(PackedVector2Array([c + d0 * hole, c + d1 * hole, c + d1 * outer, c + d0 * outer]), black, uvs)
		# The soft edge: clear inside, black at the rim.
		_overlay.draw_primitive(PackedVector2Array([c + d0 * inner, c + d1 * inner, c + d1 * hole, c + d0 * hole]), edge, uvs)


func _text(font: Font, at: Vector2, text: String, size_px: int, col: Color, align: HorizontalAlignment, width: float) -> void:
	if col.a <= 0.01 or text == "":
		return
	_overlay.draw_string_outline(font, at, text, align, width, size_px, 6, Color(INK, col.a * 0.9))
	_overlay.draw_string(font, at, text, align, width, size_px, col)
