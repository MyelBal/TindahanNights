class_name InventoryPanel
extends Control
## The bag (I, any time in the game; the Inventory button by day): every material and blueprint found on
## expeditions, each with its picture, rarity, count and what it is for, rarest first. The Armory opens from
## here (user: "add inventory that i can open anytime that inventory should hold the button for armory").

signal closed
signal armory

const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")

## The item to make stand out (just found in a chest), or "".
var highlight := ""
## Whether the Armory button works here (not on an expedition: it is back at the store).
var armory_ok := true

var _hl_card: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.04, 0.1, 0.96)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 40)
	m.add_theme_constant_override("margin_top", 26)
	m.add_theme_constant_override("margin_bottom", 22)
	add_child(m)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 16)
	m.add_child(main)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var ht := VBoxContainer.new()
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ht.add_child(UiKit.label("Inventory", 36, GOLD))
	ht.add_child(UiKit.label("What you found on expeditions. Blueprints unlock towers and rides; materials build rides in the Garage.", 16, DIM, false))
	head.add_child(ht)
	var wallet := UiKit.label("₱%d" % int(GameState.s.get("money", 0)), 30, GOLD)
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(wallet)
	var arm := UiKit.button("Armory  [O]" if armory_ok else "Armory (at the store)", Color("ff9cc2"), "md")
	arm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arm.disabled = not armory_ok
	arm.focus_mode = Control.FOCUS_NONE
	arm.pressed.connect(func() -> void: armory.emit())
	head.add_child(arm)
	var close := UiKit.button("Done  [I]", GOLD, "md")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	head.add_child(close)
	main.add_child(head)
	var rows := LootRules.inventory(GameState.s)
	if rows.is_empty():
		var empty := UiKit.label("Nothing yet. Enter the portal at dawn and open chests in the forest:\nmaterials and blueprints show up here.", 22, DIM, true, true)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		main.add_child(empty)
		return
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)
	for r in rows:
		var card := _card(r)
		grid.add_child(card)
		if r.id == highlight:
			_hl_card = card
	if _hl_card:
		(func() -> void: scroll.ensure_control_visible(_hl_card)).call_deferred()


func _card(r: Dictionary) -> Control:
	var rc: Color = LootRules.COLORS.get(r.rarity, CREAM)
	var p := PanelContainer.new()
	var hl: bool = r.id == highlight
	var st := UiKit.panel_style(rc, CARD.lightened(0.08) if hl else CARD, 14)
	st.border_width_left = 4 if hl else 2
	st.border_width_right = st.border_width_left
	st.border_width_top = st.border_width_left
	st.border_width_bottom = st.border_width_left
	if hl:
		st.shadow_color = Color(rc, 0.55)
		st.shadow_size = 14
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(270, 250)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var icon := LootIcon.new()
	icon.id = r.id
	icon.custom_minimum_size = Vector2(0, 104)
	v.add_child(icon)
	if r.kind == "material":
		icon.add_child(_count_badge(int(r.count), rc))
	var nm := UiKit.label(str(r.name), 18, CREAM, false, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	# The count lives in the corner badge (user: "dont use the rare x2 just leave the rarity there").
	var tag := String(r.rarity).to_upper() + ("" if r.kind == "material" else " BLUEPRINT")
	var rl := UiKit.label(tag, 14, rc, false)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(rl)
	var t := UiKit.label(str(r.text), 13, DIM, false, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if hl:
		var fresh := UiKit.label("NEW", 14, GOLD)
		fresh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(fresh)
	return p


## How many of a material the couple holds, as a pill in the card's top-right corner: the number big in
## cream over a dark plate framed in the rarity's colour, a small "x" before it.
func _count_badge(count: int, rc: Color) -> Control:
	var pill := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(rc.darkened(0.72), 0.95)
	st.border_color = rc
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	st.content_margin_left = 10
	st.content_margin_right = 11
	st.content_margin_top = 1
	st.content_margin_bottom = 2
	st.shadow_color = Color(rc, 0.35)
	st.shadow_size = 6
	pill.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(h)
	var x := UiKit.label("x", 15, rc.lightened(0.25), false)
	x.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(x)
	h.add_child(UiKit.label(str(count), 24, CREAM))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pill.offset_top = -4.0
	pill.offset_right = 2.0
	return pill


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
