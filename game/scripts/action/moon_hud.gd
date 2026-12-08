class_name MoonHud
extends Control
## The Bakunawa night's picture on the HUD: at first a full moon being bitten away by a serpent drawn as a chain
## of circles, then a small badge with the serpent's health, the noise bar and the seconds left. Drawn, no
## textures, and it never takes input. The third-person camera never sees the sky, so the moon lives here.

const TOP := 84.0               # below the top bar; a phone has its speed and skip buttons there too: BakunawaShow sets `top`
const PIC := Vector2(320, 180)
const BADGE := Vector2(300, 64)
const RISE_SEC := 3.0           # BakunawaRules.RISE_SEC (the picture is the rise)
const PANEL := Color("0a0d24")
const MOON := Color("f4ecd0")
const SEA := Color("1f8fb5")
const GOLD := Color("ffd166")
const RED := Color("e8433d")
const LINKS := 12

## Set by BakunawaShow each frame while it is out.
var shown := false
var stage := ""
var rise_t := 0.0      # seconds since it came
var left := 0
var noise := 0
var hp_frac := 1.0
var flash := 0.0       # the win's white-blue flash, seconds left of 0.6
var top := TOP
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group(&"moon_hud")


## The screen y under whatever it shows (picture or badge), or 0 when it shows nothing: the toast column hangs
## below it so "Wave N of 10" never lands on the badge.
func bottom() -> float:
	if not shown:
		return 0.0
	return top + (PIC.y if picture_alpha(rise_t) > 0.0 else BADGE.y) + 6.0


func _process(delta: float) -> void:
	_time += delta
	if shown or flash > 0.0:
		queue_redraw()


## How much of the picture (1) or of the badge (1) is showing: the picture shrinks away into the badge.
static func picture_alpha(t: float) -> float:
	return clampf(1.0 - (t - (RISE_SEC - 0.3)) / 0.3, 0.0, 1.0)


func _draw() -> void:
	if flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.88, 1.0, 0.35 * flash / 0.6))
	if not shown:
		return
	var pic := picture_alpha(rise_t)
	if pic > 0.0:
		_picture(pic)
	if pic < 1.0:
		_badge(1.0 - pic)


func _picture(a: float) -> void:
	var o := Vector2(size.x * 0.5 - PIC.x * 0.5, top)
	draw_rect(Rect2(o, PIC), Color(PANEL, a))
	draw_rect(Rect2(o, PIC), Color(GOLD, 0.8 * a), false, 2.0)
	var moon := o + Vector2(PIC.x * 0.42, PIC.y * 0.52)
	var eaten := clampf(rise_t / RISE_SEC, 0.0, 1.0)
	draw_circle(moon, 58.0, Color(MOON, a))
	for c in [Vector2(-16, -14), Vector2(18, 10), Vector2(-6, 24)]:
		draw_circle(moon + c, 8.0, Color(0.8, 0.76, 0.6, a))
	# The bite: a dark circle sliding in over the moon until most of it is gone.
	var bite := moon + Vector2(lerpf(120.0, 26.0, ease(eaten, 0.6)), lerpf(-6.0, 4.0, eaten))
	draw_circle(bite, lerpf(44.0, 66.0, eaten), Color(PANEL, a))
	# The serpent: a chain of circles, tail trailing away to the right, the head at the bite.
	for k in range(LINKS - 1, -1, -1):
		var f := float(k) / LINKS
		var p := bite + Vector2(18.0 + k * 15.0, sin(_time * 5.0 + k * 0.7) * 6.0 - k * 2.0)
		draw_circle(p, lerpf(15.0, 5.0, f), Color(SEA.lerp(GOLD, f), a))
	draw_circle(bite + Vector2(2, -2), 17.0, Color(SEA, a))
	draw_circle(bite + Vector2(-5, -6), 3.5, Color("7df9ff", a))


func _badge(a: float) -> void:
	var o := Vector2(size.x * 0.5 - BADGE.x * 0.5, top)
	draw_rect(Rect2(o, BADGE), Color(PANEL, 0.92 * a))
	draw_rect(Rect2(o, BADGE), Color(GOLD, 0.7 * a), false, 2.0)
	var moon := o + Vector2(32, BADGE.y * 0.5)
	draw_circle(moon, 20.0, Color(MOON, a))
	draw_circle(moon + Vector2(11, -4), 16.0, Color(PANEL, a))   # bitten
	draw_circle(moon + Vector2(16, -2), 6.0, Color(SEA, a))
	var f := get_theme_default_font()
	var bar_x := o.x + 64.0
	var bar_w := 150.0
	_bar(f, Vector2(bar_x, o.y + 10.0), bar_w, "SERPENT", hp_frac, RED, a)
	if stage == "stun":
		var pulse := 0.65 + 0.35 * sin(_time * 12.0)
		_bar(f, Vector2(bar_x, o.y + 36.0), bar_w, "STUNNED!", 1.0, Color(GOLD, pulse), a)
	else:
		_bar(f, Vector2(bar_x, o.y + 36.0), bar_w, "NOISE", float(noise) / 100.0, GOLD, a)
	var secs := "%d:%02d" % [left / 60, left % 60]
	_text(f, secs, Vector2(o.x + BADGE.x - 16.0 - f.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x, o.y + 40.0), 22, Color(MOON, a))


func _bar(f: Font, at: Vector2, w: float, label: String, frac: float, color: Color, a: float) -> void:
	_text(f, label, at + Vector2(0, 13), 13, Color(MOON, a))
	var lw := 68.0
	var r := Rect2(at + Vector2(lw, 1), Vector2(w - lw + 18.0, 12))
	draw_rect(r, Color(0, 0, 0, 0.5 * a))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), Color(color, color.a * a))


func _text(f: Font, text: String, at: Vector2, fsize: int, color: Color) -> void:
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 5, Color(Ornate.INK, color.a))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)
