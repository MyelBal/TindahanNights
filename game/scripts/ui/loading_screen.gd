class_name LoadingScreen
extends Control
## Between the menu and the game (Host, Join, Play solo; user: "add proper loading UI screen ... a built 3d
## scene of sunset ... advice tips ... changing like spinner words animating in and out ... by the end ... show
## the other side ... the MOBS ... for a brief moment"). A golden-hour diorama (LoadingScene) under a cinema
## frame, a spinner with the status, tips that rise in and drift out. Once the game is ready (finish()) and the
## calm part has run at least CALM_MIN seconds, the scene turns: the creatures, a red line, then black, and
## `done` (the world opens the game; dismiss() fades the black away).

signal done

const CALM_MIN := 6.5      # seconds of the wholesome scene, at least
const REVEAL_SEC := 1.9    # the glimpse of the creatures
const FADE_SEC := 0.55     # to black before the game shows
const TIP_SEC := 3.6       # each tip, in and out
const TIP_EASE := 0.45     # its rise in and drift out
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const BLOOD := Color("ff2a2a")
const INK := Color("0d0a14")
const TIPS := [
	"Count the change right and customers come back as suki.",
	"Salt and garlic slow the aswang down. Build them by the lanes.",
	"Pets help in the fight once they trust you. Pat them often.",
	"Two can carry the store: one at the window, one restocking.",
	"Pat your partner's head. It helps more than you think.",
	"Restock before the rush: grab a box from the bodega shelf.",
	"Click the same box again to put it back on its shelf.",
	"Evolved towers change how a fight plays. Try both branches.",
	"Upgrade the store and it grows: more windows, more customers.",
	"The memories open as the nights go by.",
]
const TURN_LINE := "...but when the sun goes down, they come."

var status := ""
var scene: LoadingScene
var _view: SubViewport
var _overlay: Control
var _t := 0.0
var _ready_at := -1.0
var _done := false
var _leaving := -1.0       # dismiss(): seconds into the fade back to the game
var _tip0 := 0


## Which part of the loading screen is on at `t` seconds, when the game was ready at `ready_at` (< 0: not
## yet): "calm" (the sunset and tips) until both are true, then "reveal", "fade" and "done".
static func phase(t: float, ready_at: float) -> String:
	if ready_at < 0.0:
		return "calm"
	var r := maxf(CALM_MIN, ready_at)
	if t < r:
		return "calm"
	if t < r + REVEAL_SEC:
		return "reveal"
	if t < r + REVEAL_SEC + FADE_SEC:
		return "fade"
	return "done"


## When the reveal starts (the calm part never shorter than CALM_MIN), or -1 while not ready.
static func reveal_at(ready_at: float) -> float:
	return maxf(CALM_MIN, ready_at) if ready_at >= 0.0 else -1.0


## The tip on screen at `t`: {index into TIPS (after `first`), alpha 0..1, rise in px (+ below its line
## rising in, - above it drifting out)}.
static func tip_at(t: float, first := 0) -> Dictionary:
	var n := int(floor(t / TIP_SEC))
	var local := t - n * TIP_SEC
	var a := 1.0
	var rise := 0.0
	if local < TIP_EASE:
		a = local / TIP_EASE
		rise = (1.0 - a) * 18.0
	elif local > TIP_SEC - TIP_EASE:
		a = (TIP_SEC - local) / TIP_EASE
		rise = -(1.0 - a) * 14.0
	return {"index": (first + n) % TIPS.size(), "alpha": clampf(a, 0.0, 1.0), "rise": rise}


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


## The game is ready: the turn plays once the calm part has had its time. `final_status` replaces the status.
func finish(final_status := "") -> void:
	if _ready_at < 0.0:
		_ready_at = _t
	if final_status != "":
		status = final_status


## After `done`: the black fades away over the game, then this frees itself.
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
		if _leaving >= 0.5:
			queue_free()
		return
	_t += delta
	var ph := phase(_t, _ready_at)
	if ph == "reveal" and not scene.scared:
		scene.scare()
		var sfx := get_node_or_null("/root/Sfx")
		if sfx:
			sfx.music("")
			sfx.play("boss_sting", null, 0.0, 0.0)
			sfx.play("scream", null, -10.0, 0.0)
	if ph == "done" and not _done:
		_done = true
		done.emit()
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	var w := size.x
	var h := size.y
	var font := get_theme_default_font()
	if _leaving >= 0.0:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, clampf(1.0 - _leaving / 0.5, 0.0, 1.0)))
		return
	var ph := phase(_t, _ready_at)
	var since := _t - reveal_at(_ready_at) if _ready_at >= 0.0 else -1.0
	# Fade in from black at the start.
	var open := clampf(_t / 0.8, 0.0, 1.0)
	# The cinema frame: black bars that close in a little at the turn.
	var bar := h * (0.085 + (0.03 * clampf(since / 0.3, 0.0, 1.0) if since >= 0.0 else 0.0))
	_overlay.draw_rect(Rect2(0, 0, w, bar), INK)
	_overlay.draw_rect(Rect2(0, h - bar, w, bar), INK)
	if ph == "calm":
		_draw_calm(font, w, h, bar)
	else:
		_draw_turn(font, w, h, bar, since)
	if open < 1.0:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 1.0 - open))


func _draw_calm(font: Font, w: float, h: float, bar: float) -> void:
	# A warm glow along the bottom, the title in the top bar.
	for i in 8:
		var k := float(i) / 8.0
		_overlay.draw_rect(Rect2(0, h - bar - h * 0.12 * (1.0 - k), w, h * 0.015), Color(1.0, 0.55, 0.3, 0.025))
	_text(font, Vector2(40, bar * 0.62), "TINDAHAN NIGHTS", 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT, w)
	# The spinner (eight dots chasing round) and the status, bottom left.
	var c := Vector2(56, h - bar * 0.5)
	for i in 8:
		var a := TAU * i / 8.0 + _t * 5.0
		var head := float(i) / 7.0
		_overlay.draw_circle(c + Vector2.from_angle(a) * 13.0, 2.2 + head * 2.0, Color(GOLD, 0.2 + head * 0.8))
	_text(font, c + Vector2(30, 7), status, 20, CREAM, HORIZONTAL_ALIGNMENT_LEFT, w * 0.5)
	# The tip, centred above the bottom bar: rises in, drifts out.
	var tip := tip_at(_t, _tip0)
	var y := h - bar - 34.0 + float(tip.rise)
	_text(font, Vector2(0, y - 26.0), "TIP", 15, Color(GOLD, 0.85 * float(tip.alpha)), HORIZONTAL_ALIGNMENT_CENTER, w)
	_text(font, Vector2(0, y), str(TIPS[int(tip.index)]), 24, Color(CREAM, float(tip.alpha)), HORIZONTAL_ALIGNMENT_CENTER, w)


func _draw_turn(font: Font, w: float, h: float, bar: float, since: float) -> void:
	# The lightning: a white flash, then a red vignette that pulses.
	if since < 0.14:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, 1.0 - since / 0.14))
	var pulse := 0.5 + 0.5 * sin(since * 18.0)
	for i in 10:
		var k := float(i) / 10.0
		var edge := w * 0.06 * (1.0 - k)
		var col := Color(0.55, 0.0, 0.02, 0.06 + 0.04 * pulse)
		_overlay.draw_rect(Rect2(0, 0, edge, h), col)
		_overlay.draw_rect(Rect2(w - edge, 0, edge, h), col)
	# The line, shaking, in the bottom bar.
	var a := clampf((since - 0.25) / 0.3, 0.0, 1.0)
	var jitter := Vector2(randf_range(-2.0, 2.0), randf_range(-1.5, 1.5)) * (1.0 - clampf(since, 0.0, 1.0) * 0.6)
	_text(font, Vector2(0, h - bar * 0.42) + jitter, TURN_LINE, 30, Color(BLOOD, a), HORIZONTAL_ALIGNMENT_CENTER, w)
	# To black.
	var fade := clampf((since - REVEAL_SEC) / FADE_SEC, 0.0, 1.0)
	if fade > 0.0:
		_overlay.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, fade))


func _text(font: Font, at: Vector2, text: String, size_px: int, col: Color, align: HorizontalAlignment, width: float) -> void:
	if col.a <= 0.01 or text == "":
		return
	_overlay.draw_string_outline(font, at, text, align, width, size_px, 6, Color(INK, col.a * 0.9))
	_overlay.draw_string(font, at, text, align, width, size_px, col)
