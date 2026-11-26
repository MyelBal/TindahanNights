class_name EndingScreen
extends Control
## The morning after a town's finale (docs/STAGES.md): in the barangay Christmas morning after the Noche Buena
## siege (parol stars), at the harbor Lunar New Year's morning (red lanterns); a few lines, the credits rolling,
## then the couple's choice: stay in this town (endless nights, nothing lost) or move to the next town
## (TownRules.move; a town not built yet says "Coming soon"). DawnScreen opens it on top of itself while CampaignRules.ending_due; it closes for both
## players once either one has chosen (the host keeps the first choice: CampaignRules.choose_ending).

const S := preload("res://scripts/ui/summary_screen.gd")
const CREAM := Color("fff4d6")
const DIM := Color("e8d9bf")
const GOLD := Color("ffd166")
const ROSE := Color("ff9cc2")
const CARD := Color("3a2a3f")
## Seconds the credits take to roll by before the choice shows on its own.
const ROLL_SEC := 16.0
## Each town's morning: the date line, the greeting, three lines, what staying is called, whether the sky
## has parol stars (else paper lanterns).
const MORNINGS := {
	"barangay": {"date": "CHRISTMAS MORNING  ·  DECEMBER 25", "hello": "Merry Christmas!", "stay": "Stay in the barangay",
		"parol": true, "lines": ["The store made it through every night of December, Noche Buena too.",
			"The parol is still lit, the pets are curled up by the counter, and the barangay is waking up.",
			"Thank you for keeping the lights on together."]},
	"harbor": {"date": "LUNAR NEW YEAR'S MORNING", "hello": "Happy Lunar New Year!", "stay": "Stay at the harbor",
		"parol": false, "lines": ["The store made it through every night at the harbor, the siege too.",
			"The lanterns are still lit, the pets are asleep by the counter, and the night market is packing up.",
			"Thank you for keeping the lights on together."]},
}

var _t := 0.0
var _pending := false
var _closing := false
var _roll: Label
var _roll_clip: Control
var _choices: HBoxContainer
var _skip: Button
var _stay_btn: Button
var _move_btn: Button
var _morning: Dictionary = MORNINGS.barangay
var _msg: Label
## Parol lanterns and window lights: [position as a fraction of the screen, color, size, twinkle phase].
var _lights: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var s: Dictionary = GameState.s
	_morning = MORNINGS.get(TownRules.id(s), MORNINGS.barangay)
	resized.connect(queue_redraw)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1224   # the same morning every time
	var hues := [GOLD, ROSE, Color("7df9ff"), Color("9ff59f"), Color("ff8a5b")]
	for i in 46:
		_lights.append([Vector2(rng.randf(), rng.randf_range(0.06, 0.5)), hues[i % hues.size()], rng.randf_range(2.0, 4.5), rng.randf() * TAU])
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 80)
	m.add_theme_constant_override("margin_top", 40)
	m.add_theme_constant_override("margin_bottom", 150)   # the houses along the bottom stay clear
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	m.add_child(v)
	v.add_child(_centered(S.text_label(str(_morning.date), 16, DIM)))
	v.add_child(_centered(S.text_label(str(_morning.hello), 60, GOLD)))
	for line in _morning.lines:
		v.add_child(_centered(S.text_label(line, 20, CREAM, true)))
	# The credits roll up through a window, then the choice takes their place.
	_roll_clip = Control.new()
	_roll_clip.clip_contents = true
	_roll_clip.custom_minimum_size = Vector2(0, 190)
	_roll_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_roll_clip)
	_roll = S.text_label(Credits.header(), 18, DIM, true)
	_roll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_roll_clip.add_child(_roll)
	_choices = HBoxContainer.new()
	_choices.add_theme_constant_override("separation", 24)
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.visible = false
	v.add_child(_choices)
	_stay_btn = _choice(_choices, str(_morning.stay),
		"Keep the store open: endless nights, every upgrade still to buy. Nothing is lost.",
		"Stay", GOLD, true, _choose.bind("stay"))
	var nxt := TownRules.next_town(s)
	var can_move := CampaignRules.ending_open(s, "move")
	_move_btn = _choice(_choices, "Move to %s" % (str(TownRules.TOWNS[nxt].name) if nxt != "" else "a new town"),
		("A new town with its own creatures, bosses and chapters. Your money, unlocked towers, guns, pets, staff and every perk come with you; towers you placed are sold back to you." if can_move
			else "The next town is still being built. When it opens, your money, towers, guns, pets, staff and perks come with you."),
		"Move" if can_move else "Coming soon", ROSE, can_move, _choose.bind("move"))
	_msg = S.text_label("", 16, ROSE)
	v.add_child(_centered(_msg))
	_skip = UiKit.button("Continue", CREAM, "md")
	_skip.pressed.connect(_show_choice)
	v.add_child(_centered(_skip))
	GameState.event.connect(_on_event)
	GameState.changed.connect(_on_changed)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.8)


func _process(delta: float) -> void:
	_t += delta
	if _roll and _roll_clip:
		_roll.size.x = _roll_clip.size.x
		var travel := _roll_clip.size.y + _roll.get_minimum_size().y
		_roll.position.y = _roll_clip.size.y - travel * clampf(_t / ROLL_SEC, 0.0, 1.0)
	if _t >= ROLL_SEC and not _choices.visible:
		_show_choice()
	queue_redraw()


func _show_choice() -> void:
	_roll_clip.visible = false
	_skip.visible = false
	_choices.visible = true


## Stay or move: one request per press, both buttons held until the host answers (the first choice stands).
func _choose(choice: String) -> void:
	if _pending or _closing:
		return
	_pending = true
	_stay_btn.disabled = true
	_move_btn.disabled = true
	(_stay_btn if choice == "stay" else _move_btn).text = "Saving..." if choice == "stay" else "Packing up..."
	_msg.text = ""
	GameState.request("ending_choice", [choice])


func _on_event(name: String, data: Dictionary) -> void:
	if name != "result" or str(data.get("action", "")) != "ending_choice" or int(data.get("peer", 0)) != Net.my_id():
		return
	_pending = false
	if str(data.get("result", "")) in ["ok", "dup"]:
		_close()
	else:
		_stay_btn.disabled = false
		_stay_btn.text = "Stay"
		var can_move := CampaignRules.ending_open(GameState.s, "move")
		_move_btn.disabled = not can_move
		_move_btn.text = "Move" if can_move else "Coming soon"
		_msg.text = "That did not go through. Try again."


## The partner chose (or this choice arrived through the state): close here too.
func _on_changed() -> void:
	if not CampaignRules.ending_due(GameState.s):
		_close()


func _close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_callback(queue_free)


## Centered in the column. A wrapping label fills the width instead (shrunk to its minimum it would be
## zero wide and wrap one letter per line) and centers its text.
func _centered(c: Control) -> Control:
	var wraps := c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL if wraps else Control.SIZE_SHRINK_CENTER
	if c is Label:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return c


func _choice(parent: Control, title: String, text: String, action: String, color: Color, enabled: bool, cb: Callable) -> Button:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", S.style_box(Color(CARD, 0.92), Color(color, 0.45), 2, 16, 20))
	p.custom_minimum_size = Vector2(400, 0)
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 8)
	p.add_child(t)
	t.add_child(S.text_label(title, 26, CREAM))
	var d := S.text_label(text, 16, DIM, true)
	d.custom_minimum_size = Vector2(360, 0)
	t.add_child(d)
	var b := UiKit.button(action, color, "lg")
	b.disabled = not enabled
	b.pressed.connect(cb)
	t.add_child(b)
	parent.add_child(p)
	return b


## The morning: a sky from night blue to dawn peach, twinkling parol stars and string lights, and the
## barangay's houses along the bottom with their windows lit.
func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color("1d2350")
	var bottom := Color("f6b38a")
	var bands := 24
	for i in bands:
		var f := float(i) / float(bands)
		draw_rect(Rect2(0, h * f, w, h / float(bands) + 1.0), top.lerp(bottom, f * f))
	for l in _lights:
		var p: Vector2 = l[0] * Vector2(w, h)
		var a := 0.55 + 0.45 * sin(_t * 2.2 + float(l[3]))
		draw_circle(p, float(l[2]) * 2.6, Color(l[1], 0.12 * a))
		draw_circle(p, float(l[2]), Color(l[1], a))
	for i in 4:   # parol stars (or red paper lanterns) hanging from the top, two each side of the title
		var c := Vector2(w * [0.07, 0.2, 0.8, 0.93][i], h * (0.1 + 0.04 * (i % 2)))
		draw_line(Vector2(c.x, 0), c, Color(CREAM, 0.4), 2.0)
		var glow := 0.75 + 0.25 * sin(_t * 1.5 + i)
		if _morning.parol:
			_star(c, 26.0 + 4.0 * (i % 2), [GOLD, ROSE, Color("7df9ff")][i % 3], glow)
		else:
			_lantern(c, 24.0 + 4.0 * (i % 2), glow)
	var ground := h - 120.0
	draw_rect(Rect2(0, ground + 70, w, h - ground), Color("2a1f2e"))
	var x := -20.0
	var k := 0
	while x < w:   # rooftops of different heights, each with two lit windows
		var hw := 120.0 + 40.0 * (k % 3)
		var hh := 70.0 + 26.0 * ((k * 7) % 4)
		var base := ground + 70
		draw_rect(Rect2(x, base - hh, hw - 8, hh), Color("3a2b40"))
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, base - hh), Vector2(x + hw * 0.5 - 4, base - hh - 30), Vector2(x + hw - 2, base - hh)]), Color("4a3550"))
		for j in 2:
			draw_rect(Rect2(x + 18 + j * (hw * 0.45), base - hh + 20, 22, 18), Color(GOLD, 0.7 + 0.3 * sin(_t + k + j)))
		x += hw
		k += 1
	for i in 40:   # a string of lights across the rooftops
		var fx := float(i) / 39.0
		var p := Vector2(w * fx, ground - 10 + sin(fx * PI * 6.0) * 12.0)
		draw_circle(p, 3.5, Color([GOLD, ROSE, Color("9ff59f")][i % 3], 0.6 + 0.4 * sin(_t * 3.0 + i)))


## A round red paper lantern with gold caps and a tassel.
func _lantern(c: Vector2, r: float, glow: float) -> void:
	var red := Color("d8312a")
	draw_circle(c, r * 1.7, Color(red, 0.15 * glow))
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * r, sin(a) * r * 0.8))
	draw_colored_polygon(pts, Color(red, glow))
	draw_rect(Rect2(c.x - r * 0.45, c.y - r * 0.95, r * 0.9, r * 0.2), GOLD)
	draw_rect(Rect2(c.x - r * 0.45, c.y + r * 0.75, r * 0.9, r * 0.2), GOLD)
	draw_line(c + Vector2(0, r * 0.95), c + Vector2(0, r * 1.6), GOLD, 2.0)


func _star(c: Vector2, r: float, color: Color, glow: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if i % 2 == 0 else r * 0.45))
	draw_circle(c, r * 1.6, Color(color, 0.15 * glow))
	draw_colored_polygon(pts, Color(color, glow))
