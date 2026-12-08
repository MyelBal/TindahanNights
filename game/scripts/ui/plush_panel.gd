class_name PlushPanel
extends Control
## The Sungkit Machine and the Sticker Book, full screen over the game (the store by day, the closing and dawn screens).
## It lays itself out for 1280x720: UiFit does not reach it when it sits inside the dawn screen.

signal closed

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const ROSE := Color("ff9cc2")
const MARGIN := 28
const TOP_H := 64

var page := "machine"   # or "book"; set before add_child

var _body: Control
var _stage: ClawStage
var _book: PlushBook
var _tabs := {}
var _money_l: Label
var _hearts: Control
var _sig := ""
var _busy := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(PLUM, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", MARGIN)
	margin.add_theme_constant_override("margin_right", MARGIN)
	margin.add_theme_constant_override("margin_top", MARGIN + 10)   # the scallops hang into the top margin
	margin.add_theme_constant_override("margin_bottom", MARGIN)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	col.add_child(_top_row())
	_body = Control.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.clip_contents = true
	col.add_child(_body)
	var scallops := Control.new()
	scallops.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scallops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scallops.draw.connect(_draw_scallops.bind(scallops))
	add_child(scallops)
	GameState.changed.connect(_on_state_changed)
	show_page(page)
	_refresh()


func _exit_tree() -> void:
	if GameState.changed.is_connected(_on_state_changed):
		GameState.changed.disconnect(_on_state_changed)


func close() -> void:
	closed.emit()


## Opens the machine over `host` (the closing or dawn screen), once. It frees itself when closed; when the host
## leaves that screen the panel goes with it, and a play not yet dropped has cost nothing.
static func open_over(host: Control) -> void:
	for c in host.get_children():
		if c is PlushPanel:
			return
	var p := PlushPanel.new()
	p.closed.connect(p.queue_free)
	host.add_child(p)


## "machine" or "book". A play in flight keeps the machine on screen (its result has to land somewhere).
func show_page(p: String) -> void:
	if _busy and p != "machine":
		return
	page = "book" if p == "book" else "machine"
	for n: Node in _body.get_children():
		n.queue_free()
	_stage = null
	_book = null
	if page == "machine":
		_stage = ClawStage.new()
		_body.add_child(_stage)
	else:
		_book = PlushBook.new()
		_body.add_child(_book)
	for k: String in _tabs:
		_style_tab(_tabs[k], k == page)


func _top_row() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, TOP_H)
	row.add_theme_constant_override("separation", 10)
	for t: Array in [["machine", "Sungkit Machine"], ["book", "Sticker Book"]]:
		var b := UiKit.button(t[1], CREAM, "lg")
		b.custom_minimum_size = Vector2(250, TOP_H)
		var id: String = t[0]
		b.pressed.connect(func() -> void: show_page(id))
		_tabs[id] = b
		row.add_child(b)
	_hearts = Control.new()   # nine hearts: found filled, missing empty
	_hearts.custom_minimum_size = Vector2(9 * 26 + 12, TOP_H)
	_hearts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hearts.draw.connect(_draw_found)
	row.add_child(_hearts)
	_money_l = UiKit.label("", 30, GOLD)
	_money_l.custom_minimum_size = Vector2(120, 0)
	_money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_money_l)
	var done := UiKit.button("Done", Color("e7a18f"), "lg")
	done.custom_minimum_size = Vector2(140, TOP_H)
	done.pressed.connect(close)
	row.add_child(done)
	return row


func _style_tab(b: Button, on: bool) -> void:
	UiKit.paint(b, GOLD if on else CREAM, 20)
	b.modulate = Color.WHITE if on else Color(1, 1, 1, 0.78)


func _draw_found() -> void:
	var n := PlushRules.found(GameState.s)
	var w := _hearts.size.x
	var step := 26.0
	var x0 := (w - step * PlushRules.POOL.size()) * 0.5 + step * 0.5
	for i in PlushRules.POOL.size():
		CuteFx.heart(_hearts, Vector2(x0 + i * step, _hearts.size.y * 0.5), 10.0, ROSE if i < n else Color(CREAM, 0.4), i < n)


## A row of cream scallops along the top edge, like the awning on the machine.
func _draw_scallops(c: Control) -> void:
	var r := 20.0
	var x := r
	while x < c.size.x + r:
		c.draw_circle(Vector2(x, 0.0), r, CREAM)
		c.draw_circle(Vector2(x, 0.0), r - 5.0, ROSE)
		x += r * 2.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	var busy := _stage != null and _stage.is_busy()
	if busy != _busy:
		_busy = busy
		for k: String in _tabs:
			(_tabs[k] as Button).disabled = busy and k != "machine"


## Rebuilding on every change made other panels blink: only what this panel shows is compared.
func _on_state_changed() -> void:
	var s: Dictionary = GameState.s
	var sig := var_to_str([s.get("plush"), s.get("money"), s.get("day"), s.get("phase"), s.get("peers")])
	if sig != _sig:
		_refresh()


func _refresh() -> void:
	var s: Dictionary = GameState.s
	_sig = var_to_str([s.get("plush"), s.get("money"), s.get("day"), s.get("phase"), s.get("peers")])
	_money_l.text = "₱%d" % int(s.get("money", 0))
	_hearts.queue_redraw()
	if _stage != null:
		_stage.refresh()
	if _book != null:
		_book.refresh()
