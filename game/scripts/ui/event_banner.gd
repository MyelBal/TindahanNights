class_name EventBanner
extends Control
## The town event on screen: a banner that drops in with its icon, name and one line, shrinks to a pill with the
## seconds left after 3 s (the pill stays clear of the toasts that start at y 90), a brownout's dim (its own layer,
## under the store's panels) and a fiesta's confetti. It reads s.event every frame, so both screens agree.

const TOP := 56.0
const FULL_SEC := 3.0
const PILL_H := 34.0
const DROP_SEC := 0.35
const VEIL_MAX := 0.45
const VEIL_FADE_SEC := 0.6
const CONFETTI := 40
const CONFETTI_COLORS := [Color("ff8fb1"), Color("ffd166"), Color("7ee081"), Color("6ab8ff"), Color("c58bff")]
const CREAM := Color("fff2d6")
const GOLD := Color("ffd166")

var _gs: Node
var _box: PanelContainer
var _icon: Control
var _name: Label
var _line: Label
var _veil: ColorRect
var _id := ""
var _since := 0.0
var _t := 0.0
var _wanted := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_gs = get_node("/root/GameState")
	_box = PanelContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.07, 0.12, 0.9)
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 12
	style.content_margin_right = 14
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_box.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_box.add_child(row)
	_icon = Control.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.custom_minimum_size = Vector2(44, 44)
	_icon.draw.connect(_draw_icon)
	row.add_child(_icon)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_name = _label(col, 22, GOLD)
	_line = _label(col, 16, CREAM)
	add_child(_box)
	var layer := CanvasLayer.new()   # under StoreUI (layer 3): the dim never greys a payment panel
	layer.layer = 2
	_veil = ColorRect.new()
	_veil.color = Color(0, 0, 0, 1)
	_veil.modulate.a = 0.0
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_veil)
	add_child(layer)
	_box.visible = false


func _label(parent: Node, px: int, c: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color("0a0204"))
	l.add_theme_constant_override("outline_size", 5)
	parent.add_child(l)
	return l


func set_wanted(on: bool) -> void:
	_wanted = on


func _process(delta: float) -> void:
	_t += delta
	var id := EventRules.now(_gs.s) if str(_gs.s.get("phase", "")) == "day" else ""
	if id != _id:
		_id = id
		_since = 0.0
	_since += delta
	var dim := VEIL_MAX if _id == "brownout" else 0.0
	_veil.modulate.a = move_toward(_veil.modulate.a, dim, VEIL_MAX / VEIL_FADE_SEC * delta)
	_box.visible = _wanted and _id != ""
	if _id == "fiesta" and _wanted:
		queue_redraw()
	if not _box.visible:
		return
	var pill := _since > FULL_SEC
	var e: Dictionary = EventRules.EVENTS[_id]
	var left := maxf(0.0, (float(_gs.s.event.until) - float(_gs.s.get("clock", 0.0))) * StoreRules.DAY_SECONDS / maxf(0.1, float(_gs.get("speed"))))
	var who := str(_gs.s.event.get("who", ""))
	var title := "Lucky: %s" % who if _id == "lucky" and who != "" else str(e.name)   # the pill still says who to serve
	_name.text = ("%s  %d:%02d" % [title, int(left) / 60, int(left) % 60]) if pill else str(e.name)
	_line.visible = not pill
	_line.text = _line_for(_id, e)
	_icon.custom_minimum_size = Vector2(26, 26) if pill else Vector2(44, 44)
	_box.reset_size()
	var safe := _safe()
	var drop := (1.0 - clampf(_since / DROP_SEC, 0.0, 1.0)) * -90.0
	_box.position = Vector2(safe.get_center().x - _box.size.x * 0.5, safe.position.y + TOP + drop)
	_icon.queue_redraw()


## The lucky customer is named once the host has picked them.
func _line_for(id: String, e: Dictionary) -> String:
	if id == "lucky" and str(_gs.s.event.get("who", "")) != "":
		var pesos := int(roundf(EventRules.LUCKY_PESOS * float(StoreTiers.tier(_gs.s).price)))
		return "Serve %s in time: +₱%d" % [_gs.s.event.who, pesos]
	return str(e.line)


func _safe() -> Rect2:
	var touch := get_node_or_null("/root/Touch")
	return touch.safe_rect() if touch else get_viewport_rect()


func _draw() -> void:
	if _id != "fiesta" or not _wanted:
		return
	var vp := get_viewport_rect().size
	for i in CONFETTI:
		var k := float(i) + 1.0
		var x := fposmod(k * 137.5, vp.x)
		var y := fposmod(k * 61.0 + _t * (60.0 + fposmod(k * 17.0, 70.0)), vp.y)
		draw_rect(Rect2(x + sin(_t * 2.0 + k) * 14.0, y, 8, 8), CONFETTI_COLORS[i % CONFETTI_COLORS.size()])


func _draw_icon() -> void:
	var r := minf(_icon.size.x, _icon.size.y) * 0.5
	var c := _icon.size * 0.5
	match str(EventRules.EVENTS.get(_id, {}).get("icon", "")):
		"clock":
			_icon.draw_arc(c, r * 0.85, 0, TAU, 24, GOLD, 3.0)
			_icon.draw_line(c, c + Vector2(0, -r * 0.55), GOLD, 3.0)
			_icon.draw_line(c, c + Vector2(r * 0.4, 0), GOLD, 3.0)
		"power":
			_icon.draw_arc(c, r * 0.7, -PI * 0.35, PI * 1.35, 20, GOLD, 3.0)
			_icon.draw_line(c + Vector2(0, -r * 0.9), c, GOLD, 3.0)
		"coin":
			_icon.draw_circle(c, r * 0.85, GOLD)
			_icon.draw_circle(c, r * 0.6, Color("e0a93c"))
		"flag":
			_icon.draw_line(c + Vector2(-r * 0.5, r * 0.9), c + Vector2(-r * 0.5, -r * 0.9), CREAM, 3.0)
			_icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.9), c + Vector2(r * 0.8, -r * 0.4), c + Vector2(-r * 0.5, r * 0.1)]), Color("ff8fb1"))
		"burst":
			var pts := PackedVector2Array()
			for i in 16:
				pts.append(c + Vector2.from_angle(TAU * i / 16.0) * (r * 0.9 if i % 2 == 0 else r * 0.45))
			_icon.draw_colored_polygon(pts, GOLD)
		"heart":
			_icon.draw_circle(c + Vector2(-r * 0.35, -r * 0.2), r * 0.45, Color("ff8fb1"))
			_icon.draw_circle(c + Vector2(r * 0.35, -r * 0.2), r * 0.45, Color("ff8fb1"))
			_icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.78, 0), c + Vector2(r * 0.78, 0), c + Vector2(0, r * 0.9)]), Color("ff8fb1"))


## Sound and a little pop for the moments; the banner itself follows the state.
func on_event(name: String, d: Dictionary) -> void:
	match name:
		"town_event":
			Snd.play(self, "evolve", null, -6.0)
		"town_event_won":
			Snd.play(self, "coin")
			_pop("+₱%d" % int(d.get("pesos", 0)))


func _pop(text: String) -> void:
	var l := _label(self, 34, GOLD)
	l.text = text
	l.position = Vector2(_safe().get_center().x - 50.0, _safe().position.y + TOP + 90.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 40.0, 1.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)
