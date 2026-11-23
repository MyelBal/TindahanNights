class_name EyeBlink
extends Control
## A first-person blink: upper and lower eyelids close along an almond-shaped curve (the corners close
## first, like a real eye), hold dark, then open again. `closed` 0 = eyes open, 1 = shut.
## Call blink(close_sec, hold_sec, open_sec); `shut` fires at the darkest moment (change the scene there).

signal shut

const LID := Color("08060a")
const STEPS := 40

var closed := 0.0:
	set(v):
		closed = v
		queue_redraw()


func _ready() -> void:
	add_to_group("eye_blink")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


var _flicker := 0.0
var _dim := 0.0


## The lights stutter: the whole view dims in random flashes for `sec` seconds.
func flicker(sec: float) -> void:
	_flicker = sec


func _process(delta: float) -> void:
	if _flicker > 0.0:
		_flicker -= delta
		_dim = 0.0 if randf() < 0.4 else randf_range(0.35, 0.8)
		queue_redraw()
	elif _dim > 0.0:
		_dim = 0.0
		queue_redraw()


func blink(close_sec := 0.18, hold_sec := 0.7, open_sec := 0.45) -> void:
	var tw := create_tween()
	tw.tween_property(self, "closed", 1.0, close_sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: shut.emit())
	tw.tween_interval(hold_sec)
	# Opening is slower and uneven, like waking up: a flutter, then fully open.
	tw.tween_property(self, "closed", 0.55, open_sec * 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "closed", 0.75, 0.12)
	tw.tween_property(self, "closed", 0.0, open_sec * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Lid edge for one eyelid at horizontal position u in [-1, 1]: open, the edge is an arc (corners low for the
## top lid, so the open eye is almond-shaped); shut, both edges meet on the middle line.
static func lid_edge(u: float, c: float, h: float, top: bool) -> float:
	var arc := h * 0.35 * u * u
	var open_y := (-h * 0.15 + arc) if top else (h * 1.15 - arc)
	return lerpf(open_y, h * 0.5, c)


func _draw() -> void:
	if _dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _dim))
	if closed <= 0.001:
		return
	var w := size.x
	var h := size.y
	var c := clampf(closed, 0.0, 1.0)
	if c >= 0.985:  # shut: the lids meet (a degenerate polygon), so just black out
		draw_rect(Rect2(Vector2.ZERO, size), LID)
		return
	# The lids as thin vertical strips down to (and up from) the curved edge: no polygon to self-cross.
	var cols := 96
	var cw := w / cols
	for i in cols:
		var u := (float(i) + 0.5) / cols * 2.0 - 1.0
		var ty := lid_edge(u, c, h, true)
		var by := lid_edge(u, c, h, false)
		if ty > 0.0:
			draw_rect(Rect2(i * cw, 0, cw + 1.0, ty), LID)
		if by < h:
			draw_rect(Rect2(i * cw, by, cw + 1.0, h - by), LID)
	# Soft lash shadow along each edge.
	for i in STEPS:
		var u0 := float(i) / STEPS * 2.0 - 1.0
		var u1 := float(i + 1) / STEPS * 2.0 - 1.0
		var x0 := (u0 + 1.0) * 0.5 * w
		var x1 := (u1 + 1.0) * 0.5 * w
		draw_line(Vector2(x0, lid_edge(u0, c, h, true)), Vector2(x1, lid_edge(u1, c, h, true)), Color(LID, 0.6), 10.0)
		draw_line(Vector2(x0, lid_edge(u0, c, h, false)), Vector2(x1, lid_edge(u1, c, h, false)), Color(LID, 0.6), 10.0)
