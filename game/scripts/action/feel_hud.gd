class_name FeelHud
extends Control
## Everything ActionFeel draws over the fight: the streak banners, the partner's chip, coins flying to the
## money pill, the red edges of low health, the gold glow of a cleared wave and the arrow to a downed partner.
## One _draw, never takes input, and repaints only while something is showing.

signal coin_landed

const COIN_SEC := 0.55
const COIN_MAX := 24
const POP_SEC := 0.14
const FADE_SEC := 0.25
const QUEUE_MAX := 2
const CHIP_SEC := 1.6
const GLOW_SEC := 0.8
const BEAT_FADE := 0.5
const TITLE_SIZE := 54
const SUB_SIZE := 24
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const PINK := Color("ff7aa8")
const RED := Color("e8433d")

## Low health: the red edges stay while this is on, and swell with each beat().
var low := false
## Where the downed partner is on screen (it may be off it); INF = no arrow.
var arrow := Vector2.INF
## The right edge the chip may touch (a phone's safe area).
var right_edge := 0.0
## Left-handed: the chip hangs from this left edge instead (below 0: from right_edge).
var chip_left := -1.0
## Pushes the banner down (px): the Bakunawa night's moon picture or badge sits above it (BakunawaShow).
var top_inset := 0.0

var _banner := {}   # {title, sub, color, sec, rank, t}
var _queue: Array[Dictionary] = []
var _chip := {}     # {text, color, t}
var _coins: Array[Dictionary] = []   # {from, via, to, t}
var _glow := 0.0
var _beat := 0.0
var _time := 0.0
var _drawn := false
var _chip_box := StyleBoxFlat.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip_box.set_corner_radius_all(14)


## One banner at a time: one of the same rank or higher takes over at once, a lower one waits its turn.
func banner(title: String, sub: String, color: Color, sec: float, rank: int) -> void:
	var b := {"title": title, "sub": sub, "color": color, "sec": sec, "rank": rank, "t": 0.0}
	if _banner.is_empty() or rank >= int(_banner.rank):
		_banner = b
		return
	_queue.append(b)
	if _queue.size() > QUEUE_MAX:
		_queue.pop_front()


func chip(text: String, color: Color) -> void:
	_chip = {"text": text, "color": color, "t": CHIP_SEC}


func coins(from: Vector2, to: Vector2, n: int) -> void:
	for i in mini(n, COIN_MAX - _coins.size()):
		var via := from + Vector2(randf_range(-90, 90), randf_range(-150, -50))
		_coins.append({"from": from, "via": via, "to": to, "t": -0.06 * i})   # one after another, not a clump


func glow() -> void:
	_glow = GLOW_SEC


func beat() -> void:
	_beat = BEAT_FADE


func clear() -> void:
	_banner = {}
	_queue.clear()
	_chip = {}
	_coins.clear()
	_glow = 0.0
	_beat = 0.0
	low = false
	arrow = Vector2.INF


func _process(delta: float) -> void:
	_time += delta
	_glow = maxf(0.0, _glow - delta)
	_beat = maxf(0.0, _beat - delta)
	if not _banner.is_empty():
		_banner.t = float(_banner.t) + delta
		if float(_banner.t) >= float(_banner.sec) + FADE_SEC:
			_banner = _queue.pop_front() if not _queue.is_empty() else {}
	if not _chip.is_empty():
		_chip.t = float(_chip.t) - delta
		if float(_chip.t) <= 0.0:
			_chip = {}
	var i := _coins.size() - 1
	while i >= 0:
		_coins[i].t = float(_coins[i].t) + delta
		if float(_coins[i].t) >= COIN_SEC:
			_coins.remove_at(i)
			coin_landed.emit()
		i -= 1
	var showing := low or arrow != Vector2.INF or _glow > 0.0 or not _banner.is_empty() or not _chip.is_empty() \
			or not _coins.is_empty()
	if showing or _drawn:   # one more repaint after the last thing goes, to wipe it
		queue_redraw()
	_drawn = showing


func _draw() -> void:
	if low:
		_edges(Color(RED, 0.28 + 0.42 * _beat / BEAT_FADE), size.y * 0.2)
	if _glow > 0.0:
		_edges(Color(GOLD, 0.55 * _glow / GLOW_SEC), size.y * 0.16)
	for c in _coins:
		_draw_coin(c)
	if not _chip.is_empty():
		_draw_chip()
	if arrow != Vector2.INF:
		_draw_arrow()
	if not _banner.is_empty():
		_draw_banner()


## A frame of colour fading from the screen's edge inwards.
func _edges(color: Color, depth: float) -> void:
	var outer := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var inner := [Vector2(depth, depth), Vector2(size.x - depth, depth), size - Vector2(depth, depth),
		Vector2(depth, size.y - depth)]
	var none := Color(color, 0.0)
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]),
			PackedColorArray([color, color, none, none]))


func _draw_coin(c: Dictionary) -> void:
	if float(c.t) < 0.0:
		return
	var u := ease(float(c.t) / COIN_SEC, 1.6)
	var from: Vector2 = c.from
	var via: Vector2 = c.via
	var at := from.lerp(via, u).lerp(via.lerp(c.to, u), u)
	draw_circle(at, 12.0, Ornate.INK)
	draw_circle(at, 9.5, GOLD)
	draw_circle(at, 4.5, CREAM)


func _draw_chip() -> void:
	var f := get_theme_default_font()
	var w := f.get_string_size(_chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 28.0
	var a := clampf(float(_chip.t) / FADE_SEC, 0.0, 1.0)
	var x := chip_left + 12.0 if chip_left >= 0.0 else right_edge - w - 12.0
	var r := Rect2(x, size.y * 0.36, w, 36.0)
	_chip_box.bg_color = Color(Ornate.INK, 0.82 * a)
	draw_style_box(_chip_box, r)
	draw_string(f, r.position + Vector2(14, 25), _chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(_chip.color, a))


## Over the partner when they are on screen, else on the edge nearest them, pointing their way.
func _draw_arrow() -> void:
	var room := Rect2(90, 160, size.x - 180, size.y - 360)
	var tip := arrow - Vector2(0, 14)
	var dir := Vector2.DOWN
	if not room.has_point(arrow):
		dir = (arrow - room.get_center()).normalized()
		tip = arrow.clamp(room.position, room.end)
	tip -= dir * (6.0 + 6.0 * sin(_time * 7.0))
	var back := tip - dir * 34.0
	var side := dir.orthogonal() * 20.0
	var pts := PackedVector2Array([tip, back + side, back - side])
	draw_colored_polygon(pts, PINK)
	pts.append(tip)
	draw_polyline(pts, Ornate.INK, 4.0, true)


func _draw_banner() -> void:
	var f := get_theme_default_font()
	var t := float(_banner.t)
	var a := clampf((float(_banner.sec) + FADE_SEC - t) / FADE_SEC, 0.0, 1.0)
	var pop := lerpf(1.6, 1.0, clampf(t / POP_SEC, 0.0, 1.0))
	var title: String = _banner.title
	var wide := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x
	var room := size.x * 0.6   # clear of a phone's round buttons on both sides
	var fsize := TITLE_SIZE if wide <= room else int(TITLE_SIZE * room / wide)
	var center := Vector2(size.x * 0.5, maxf(size.y * 0.24, 180.0) + top_inset)   # under the top bar
	draw_set_transform(center, 0.0, Vector2(pop, pop))
	_line(f, title, 0.0, fsize, Color(_banner.color, a))
	if str(_banner.sub) != "":
		_line(f, _banner.sub, 36.0, SUB_SIZE, Color(CREAM, a))
	draw_set_transform(Vector2.ZERO)


## An outlined line centred on x = 0, its baseline at `y`.
func _line(f: Font, text: String, y: float, fsize: int, color: Color) -> void:
	var at := Vector2(-f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x * 0.5, y)
	draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, maxi(6, fsize / 4), Color(Ornate.INK, color.a))
	draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, color)
