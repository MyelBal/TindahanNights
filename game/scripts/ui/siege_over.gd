class_name SiegeOver
extends Control
## The Endless Siege's end screen, drawn where a night's dawn screen would be: the wave reached, kills, the score
## counting up, the best on this machine, both players' charms, and Play again / Quit to title.

const PLUM := Color("1b1530")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const RED := Color("ff6b6b")
const COUNT_SEC := 0.8

var _score := 0
var _shown := 0
var _t := 0.0
var _score_label: Label
var _again: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var s: Dictionary = GameState.s
	var n: Dictionary = s.get("night", {})
	_score = SiegeRules.score(s)
	var level := DifficultyRules.id(s)
	var new_best := SiegeRules.submit(level, _score)   # once: this screen is built once per end
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.custom_minimum_size = Vector2(620, 0)
	center.add_child(col)
	col.add_child(_text("ENDLESS SIEGE  ·  %s" % str(DifficultyRules.LEVELS[level].name).to_upper(), 16, DIM))
	col.add_child(_text("The store fell", 48, RED))
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 40)
	stats.add_child(_stat("WAVE", str(int(n.get("wave", 0)))))
	stats.add_child(_stat("KILLS", str(int(n.get("kills", 0)))))
	_score_label = _text("0", 56, GOLD)
	var sc := VBoxContainer.new()
	sc.add_theme_constant_override("separation", -4)
	sc.add_child(_text("SCORE", 14, DIM))
	sc.add_child(_score_label)
	stats.add_child(sc)
	col.add_child(stats)
	col.add_child(_text("NEW BEST!" if new_best else "Best: %d" % SiegeRules.best(level), 26, GOLD if new_best else CREAM))
	col.add_child(_charms(s))
	var host := GameState.is_host()
	_again = UiKit.button("Play again" if host else "Waiting for the host...", GOLD, "lg")
	_again.custom_minimum_size = Vector2(0, 64)
	_again.disabled = not host
	_again.pressed.connect(_play_again)
	col.add_child(_again)
	var quit := UiKit.button("Quit to title", UiKit.TEAL, "lg")
	quit.custom_minimum_size = Vector2(0, 64)
	quit.pressed.connect(_quit)
	col.add_child(quit)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(PLUM, 0.985))


func _process(delta: float) -> void:
	if _shown >= _score:
		return
	_t += delta
	_shown = int(round(lerpf(0.0, float(_score), clampf(_t / COUNT_SEC, 0.0, 1.0))))
	_score_label.text = str(_shown)


func _text(text: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	return l


func _stat(title: String, value: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	v.add_child(_text(title, 14, DIM))
	v.add_child(_text(value, 56, CREAM))
	return v


## Both players' charms of the run: an icon and its stacks each, a row per seat.
func _charms(s: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	for seat in BlessRules.seats(s):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_text("YOU" if seat == GameState.my_seat() else "PARTNER", 14, DIM))
		var any := false
		for id in BlessRules.ORDER:
			var k := BlessRules.stacks(s, seat, id)
			if k <= 0:
				continue
			any = true
			var ic := UiKit.IconRect.new()
			ic.kind = str(BlessRules.CHARMS[id].icon)
			ic.color = {"common": Color("c9c1b6"), "rare": Color("6ab8ff"), "epic": GOLD}[BlessRules.CHARMS[id].rarity]
			ic.custom_minimum_size = Vector2(28, 28)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ic)
			row.add_child(_text("x%d" % k, 14, CREAM))
		if not any:
			row.add_child(_text("no charms", 14, DIM))
		box.add_child(row)
	return box


## One press: the button is off at once, and a second player's press finds phase "night" and does nothing.
func _play_again() -> void:
	_again.disabled = true
	GameState.request("continue")


func _quit() -> void:
	var w := get_tree().current_scene
	if w and w.has_method("_leave"):
		w._leave("")
