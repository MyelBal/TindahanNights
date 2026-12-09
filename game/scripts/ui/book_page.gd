class_name BookPage
extends RefCounted
## The pause menu's Talaan page: a card for every kind. A dark shape until one is killed, then its picture
## (ModelThumb: the model drawn once), name, folklore, how to beat it and the count.

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const SHADOW := Color(0.07, 0.04, 0.1)   # an unfound creature: its shape only
const CARD_W := 240.0


static func fill(page: VBoxContainer, s: Dictionary) -> void:
	page.add_child(UiKit.label("TALAAN", 30, GOLD, false))
	page.add_child(UiKit.label("Creatures you two have met: %d of %d" % [BookRules.found(s), BookRules.ENTRIES.size()], 18, CREAM, false))
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	page.add_child(grid)
	for kind: String in BookRules.ENTRIES:
		grid.add_child(_card(kind, BookRules.kills(s, kind)))


static func _card(kind: String, kills: int) -> Control:
	var known := kills > 0
	var gold := kills >= BookRules.GOLD_AT
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("5a4560") if known else Color("3a2a40")
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(10)
	if gold:
		sb.border_color = Color("ffb81f")
		sb.set_border_width_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(CARD_W, 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS   # a thumb drag still scrolls the page
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.add_child(col)
	var thumb := ModelThumb.new().setup("creature:" + kind, func() -> Node3D: return FolkloreModels.build(kind).model)
	thumb.custom_minimum_size = Vector2(0, 140)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.modulate = Color.WHITE if known else SHADOW
	col.add_child(thumb)
	col.add_child(_line(FolkloreModels.display_name(kind) if known else "???", 20, CREAM))
	if not known:
		col.add_child(_line("Not met yet", 15, CREAM.darkened(0.3)))
		return panel
	col.add_child(_line("%s%d defeated" % ["★ " if gold else "", kills], 15, GOLD))
	col.add_child(_line(str(BookRules.ENTRIES[kind][0]), 14, CREAM))
	col.add_child(_line(str(BookRules.ENTRIES[kind][1]), 14, Color("c9f2b0")))
	return panel


static func _line(text: String, size: int, color: Color) -> Label:
	var l := UiKit.label(text, size, color, false, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
