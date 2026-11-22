class_name MemoryUI
extends CanvasLayer
## Cinematic overlay for memory chapters: letterbox bars, title card, captions, dialogue,
## role prompts and the mini-game meters (pen rhythm ring, gaze, approach, bike balance).

const CREAM := Color("fff4d6")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const BLUE := Color("9fc3ff")

var data: Dictionary = {}
var role := "him"
var _top: ColorRect
var _bottom: ColorRect
var _title: Label
var _sub: Label
var _caption: Label
var _prompt: Label
var _meter: Control


func _ready() -> void:
	layer = 8
	_top = _bar(true)
	_bottom = _bar(false)
	_title = _label(64, GOLD)
	_band(_title, 0.38, 0.48)
	_sub = _label(34, CREAM)
	_band(_sub, 0.49, 0.56)
	_caption = _label(34, CREAM)
	_band(_caption, 0.80, 0.88)
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD
	_prompt = _label(24, GOLD)
	_band(_prompt, 0.12, 0.17)
	_meter = Meter.new()
	_meter.anchor_left = 0.5
	_meter.anchor_right = 0.5
	_meter.anchor_top = 0.62
	_meter.anchor_bottom = 0.62
	_meter.offset_left = -160
	_meter.offset_right = 160
	_meter.offset_top = 0
	_meter.offset_bottom = 70
	add_child(_meter)
	visible = false


## Full-width text band between two vertical anchors (fractions of the screen height).
func _band(l: Label, top: float, bottom: float) -> void:
	l.anchor_left = 0.08
	l.anchor_right = 0.92
	l.anchor_top = top
	l.anchor_bottom = bottom
	l.offset_left = 0
	l.offset_right = 0
	l.offset_top = 0
	l.offset_bottom = 0
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _bar(top: bool) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
	r.custom_minimum_size = Vector2(0, 90)
	if not top:
		r.position.y = -90
	add_child(r)
	return r


func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)
	return l


func show_state(m: Dictionary) -> void:
	var step: String = m.get("step", "title")
	_title.text = ""
	_sub.text = ""
	_caption.text = ""
	_prompt.text = ""
	_meter.mode = ""
	_caption.add_theme_color_override("font_color", CREAM)
	match step:
		"title":
			_title.text = data.get("title", "Memory")
			_sub.text = data.get("subtitle", "")
		"classroom":
			_caption.text = _line(data.get("classroom", []), int(m.line))
		"pen":
			_caption.text = "She's spinning her pen again..."
			_prompt.text = data.get("pen_prompt", "") if role == "her" else "Watch her..."
			_meter.mode = "pen"
			_meter.value = float(m.get("pen_ring", 0.0))
			_meter.count = int(m.get("pen", 0))
		"gaze":
			_prompt.text = data.get("gaze_prompt", "") if role == "him" else "Someone is looking at you..."
			_meter.mode = "bar"
			_meter.value = float(m.get("gaze", 0.0))
		"approach":
			_prompt.text = data.get("approach_prompt", "") if role == "him" else "He's walking over..."
			_meter.mode = "bar"
			_meter.value = float(m.get("approach", 0.0))
		"talk":
			var lines: Array = data.get("talk", [])
			var i := mini(int(m.line), lines.size() - 1)
			if i >= 0:
				var ln: Dictionary = lines[i]
				_caption.text = ("HIM:  " if ln.speaker == "him" else "HER:  ") + str(ln.text)
				_caption.add_theme_color_override("font_color", BLUE if ln.speaker == "him" else ROSE)
			_prompt.text = "[F] next"
		"montage":
			_caption.text = _line(data.get("montage", []), int(m.line))
		"bike_intro":
			_caption.text = _line(data.get("bike_intro", []), int(m.line))
		"bike":
			_prompt.text = data.get("bike_prompt_rider", "") if role == "her" else data.get("bike_prompt_helper", "")
			_meter.mode = "bike"
			_meter.value = float(m.get("wobble", 0.0))
			_meter.count = int(float(m.get("bike", 0.0)) / MemoryRules.BIKE_LENGTH * 100.0)
			var cheer: Array = data.get("bike_cheer", [])
			if not cheer.is_empty():
				_caption.text = cheer[int(float(m.get("bike", 0.0)) / 6.0) % cheer.size()]
		"ending", "done":
			_title.text = data.get("ending_title", "")
			_sub.text = data.get("ending", "")


func _line(arr: Array, i: int) -> String:
	return "" if arr.is_empty() else str(arr[clampi(i, 0, arr.size() - 1)])


class Meter:
	extends Control
	var mode := ""
	var value := 0.0
	var count := 0

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		match mode:
			"pen":
				var r := 18.0 + value / 1.1 * 26.0
				var hot := value > 0.75 and value < 1.05
				draw_arc(c, 44.0, 0, TAU, 40, Color("ffd166"), 3.0)
				draw_arc(c, r, 0, TAU, 40, Color("7ee081") if hot else Color(1, 1, 1, 0.7), 5.0 if hot else 2.0)
				for i in MemoryRules.PEN_HITS:
					draw_circle(c + Vector2(-48 + i * 24, 64), 7.0, Color("ff7aa8") if i < count else Color(1, 1, 1, 0.25))
			"bar":
				draw_rect(Rect2(0, 20, size.x, 18), Color(0, 0, 0, 0.5))
				draw_rect(Rect2(0, 20, size.x * clampf(value, 0, 1), 18), Color("ff7aa8"))
			"bike":
				draw_rect(Rect2(0, 10, size.x, 14), Color(0, 0, 0, 0.5))
				var x := c.x + clampf(value, -1, 1) * size.x * 0.5
				draw_rect(Rect2(c.x - size.x * 0.15, 10, size.x * 0.3, 14), Color("7ee081", 0.35))
				draw_rect(Rect2(x - 4, 4, 8, 26), Color("ffd166"))
				draw_rect(Rect2(0, 40, size.x, 10), Color(0, 0, 0, 0.5))
				draw_rect(Rect2(0, 40, size.x * count / 100.0, 10), Color("9fc3ff"))
