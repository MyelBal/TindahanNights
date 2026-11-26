class_name EvoTree
extends Control
## A tower line's evolution as a little binary tree (user: "the genealogy tree for their evolution ... a tree
## binary type with icons and then i can preview all of it"): Level 1 on top, Level 2 under it, then the line
## splits into Evolve A (left) and Evolve B (right). Each node shows that form's own model, its name, power and
## cost; click one to preview it (signal `picked`). The links leading to the picked node light up gold.

signal picked(step: int)

const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const CARD := Color("3a2a3f")
const PLUM := Color("2b1d2e")
const ROSE := Color("ff7aa8")
const GAP := 10.0          # px between the two evolve nodes, and the least between rows
const NODE_MAX_W := 190.0

var _nodes: Array[Button] = []
var _step := 0
var _shown := ""          # "type:b_locked" of the nodes built: a new pick only restyles them


## Lay the four nodes out in a box of `area`: [Level 1, Level 2, Evolve A, Evolve B]. Each row is a third of
## the height (less the gaps the links run through); the top two sit centered, A and B side by side.
static func node_rects(area: Vector2) -> Array[Rect2]:
	var w := minf(NODE_MAX_W, (area.x - GAP) * 0.5)
	var h := maxf(40.0, (area.y - GAP * 4.0) / 3.0)
	var row_y := func(r: int) -> float: return r * (h + GAP * 2.0)
	var cx := area.x * 0.5
	return [
		Rect2(cx - w * 0.5, row_y.call(0), w, h),
		Rect2(cx - w * 0.5, row_y.call(1), w, h),
		Rect2(cx - GAP * 0.5 - w, row_y.call(2), w, h),
		Rect2(cx + GAP * 0.5, row_y.call(2), w, h),
	]


## The links between the nodes, as polylines: Level 1 down to Level 2, then Level 2 down to a fork that elbows
## out to each evolve node. Index 0 leads to Level 2, 1 to Evolve A, 2 to Evolve B.
static func links(r: Array[Rect2]) -> Array[PackedVector2Array]:
	var bottom := func(n: Rect2) -> Vector2: return Vector2(n.get_center().x, n.end.y)
	var top := func(n: Rect2) -> Vector2: return Vector2(n.get_center().x, n.position.y)
	var fork_y := (r[1].end.y + r[2].position.y) * 0.5
	var out: Array[PackedVector2Array] = [PackedVector2Array([bottom.call(r[0]), top.call(r[1])])]
	for i in [2, 3]:
		var b: Vector2 = bottom.call(r[1])
		var t: Vector2 = top.call(r[i])
		out.append(PackedVector2Array([b, Vector2(b.x, fork_y), Vector2(t.x, fork_y), t]))
	return out


## Show a line: `type` and its TowerRules.ladder rows, with `step` picked. `b_locked`: branch B still needs its
## blueprint (it previews anyway; the tag says so).
func show_line(type: String, rows: Array, step: int, b_locked := false) -> void:
	_step = step
	var key := "%s:%s" % [type, b_locked]
	if key == _shown and _nodes.size() == rows.size():
		for i in _nodes.size():
			_style(_nodes[i], i == step)
		queue_redraw()
		return
	_shown = key
	for n in _nodes:
		n.queue_free()
	_nodes.clear()
	for i in rows.size():
		var b := _node(type, i, rows[i], i == step, b_locked and i == 3)
		add_child(b)
		_nodes.append(b)
	_layout()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()
		queue_redraw()


func _layout() -> void:
	var r := node_rects(size)
	for i in mini(_nodes.size(), r.size()):
		_nodes[i].position = r[i].position
		_nodes[i].size = r[i].size


func _draw() -> void:
	if _nodes.size() < 4:
		return
	var ls := links(node_rects(size))
	for i in ls.size():
		# The path to the picked node is gold: Level 2 needs link 0, an evolve node needs link 0 and its own.
		var lit := (_step >= 1 and i == 0) or (_step == i + 1 and i >= 1)
		draw_polyline(ls[i], GOLD if lit else Color(DIM, 0.45), 4.0 if lit else 3.0, true)


func _node(type: String, i: int, row: Dictionary, on: bool, locked: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	b.tooltip_text = "%s\n%s" % [row.name, row.effects] if str(row.effects) != "" else str(row.name)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6
	v.offset_right = -6
	v.offset_top = 4
	v.offset_bottom = -4
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var thumb := TowerThumb.new()
	thumb.setup(type, int(row.level), str(row.branch))
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.custom_minimum_size = Vector2(0, 24)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(thumb)
	var tag := str(row.tag) if i < 2 else "%s  %s" % [str(row.tag).replace("Evolve ", ""), row.name]
	var cost_word := "Build" if i == 0 else ("Upgrade" if i == 1 else "Evolve")
	var texts := [[tag, 14], ["%s  ·  %s ₱%d" % [row.power, cost_word, int(row.cost)], 12]]
	if locked:
		texts.append(["Needs blueprint", 11])
	var labels: Array[Label] = []
	for line in texts:
		var l := UiKit.label(str(line[0]), int(line[1]), CREAM, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		labels.append(l)
	b.set_meta("labels", labels)
	_style(b, on)
	b.pressed.connect(func() -> void: picked.emit(i))
	return b


## Picked: a gold card with dark ink. Else a plum card: cream name, dim stats, a rose "Needs blueprint".
static func _style(b: Button, on: bool) -> void:
	UiKit.paint(b, GOLD if on else CARD, 6)
	var labels: Array[Label] = b.get_meta("labels")
	for k in labels.size():
		var c: Color = [CREAM, DIM, ROSE][k]
		labels[k].add_theme_color_override("font_color", PLUM.lightened(0.15 * float(k > 0)) if on else c)
