class_name TowerUI
extends CanvasLayer
## Build-mode banner, build cards for an empty pad, and the selected tower panel
## (stats, upgrade / EVOLVE, sell). Requests go to the host through GameState. Each card and panel shows the
## tower's picture (ModelThumb) and its stats as icon chips (StatChip), and has a close button.

const CREAM := Color("fff4d6")
const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const TEAL := Color("3f8f86")
const RED := Color("d8352f")
const DESC_H := 38.0   # a build card's description: room for two lines

var manager: TowerManager
var _banner: Label
var _panel: PanelContainer
var _kind := ""
var _pad := -1
## A card is up. On a phone it sits in the middle, so the HUD puts away what would stick out round it.
static var open := false


func _ready() -> void:
	layer = 4
	open = false
	_banner = Label.new()
	_banner.text = "BUILD MODE   Click a glowing pad to build, a tower to upgrade.   [B] done"
	_banner.add_theme_font_size_override("font_size", 20)
	_banner.add_theme_color_override("font_color", GOLD)
	_banner.add_theme_color_override("font_outline_color", PLUM)
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_banner.position = Vector2(-380, -40)
	_banner.custom_minimum_size = Vector2(760, 0)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.visible = false
	add_child(_banner)
	GameState.changed.connect(_refresh)


func set_build_mode(on: bool) -> void:
	_banner.visible = false  # the store HUD shows the build-mode hint and the mode button now


func show_for(kind: String, pad: int) -> void:
	_kind = kind
	_pad = pad
	_refresh()


func _refresh() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null
	open = _kind != "" and _pad >= 0
	if not open:
		return
	_panel = UiKit.panel(GOLD, PLUM, 16)
	_panel.custom_minimum_size = Vector2(0 if _touch_on() else 940, 0)
	add_child(_panel)
	if _kind == "pad":
		_build_cards()
	else:
		_tower_panel()
	_place()
	_place.call_deferred()   # again once the flowing stat rows have taken their real height


## Centred over the bottom of the screen, above the hotbar (a PC); on a phone, centred on the screen (the
## hotbar is not shown in build mode there). Placed from its own size, so a taller card never runs off.
func _place() -> void:
	if _panel == null:
		return
	var vis := get_viewport().get_visible_rect().size
	var sz := _panel.get_combined_minimum_size()
	_panel.size = sz
	var y := (vis.y - sz.y) * 0.5 if _touch_on() else vis.y - sz.y - 110.0
	_panel.position = Vector2((vis.x - sz.x) * 0.5, maxf(8.0, y))


func _touch_on() -> bool:
	var t := get_node_or_null("/root/Touch")
	return t != null and bool(t.active)


## The panel's first row: its title, and a button that closes it (deselects the pad).
func _header(title: String, col: Control) -> Label:
	var h := HBoxContainer.new()
	col.add_child(h)
	var l := _text(title, 22, GOLD)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var x := _button("✕", Color("e7a18f"))
	x.custom_minimum_size = Vector2(44, 44)
	x.pressed.connect(func() -> void:
		if manager:
			manager.select(-1))
	h.add_child(x)
	return l


## A tower's stats as icon chips: damage and rate (or its power, for a buff tower), range, and its effects.
func _chips(type: String, lv: int, br: String) -> HFlowContainer:
	var st := TowerRules.stats(type, lv, br)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	var ink := TEAL.lightened(0.45)
	if st.has("buff") or not st.has("dmg"):
		f.add_child(StatChip.make("burst", TowerRules.power(type, lv, br), CREAM))
	else:
		f.add_child(StatChip.make("burst", "%d" % int(st.dmg), CREAM))
		f.add_child(StatChip.make("clock", "%.1f/s" % float(st.rate), CREAM))
	f.add_child(StatChip.make("target", "%.1f m" % float(st.range), CREAM))
	if st.has("splash"): f.add_child(StatChip.make("bomb", "%.1f m" % float(st.splash), ink))
	if st.has("chain"): f.add_child(StatChip.make("kidlat", "x%d" % int(st.chain), ink))
	if st.has("slow"): f.add_child(StatChip.make("snow", "-%d%%" % int(float(st.slow) * 100), ink))
	if st.has("freeze"): f.add_child(StatChip.make("snow", "%.1f s" % float(st.freeze), ink))
	if st.has("burn"): f.add_child(StatChip.make("paputok", "%d/s" % int(st.burn), ink))
	return f


func _build_cards() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)
	_header("BUILD A TOWER        ₱%d" % GameState.s.money, col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var lo := TowerRules.loadout(GameState.s, GameState.my_seat())
	# Five cards fit a phone's width too: narrower there.
	var card_w := 168.0 if _touch_on() else 212.0
	for t in lo:
		var info: Dictionary = TowerRules.TOWERS[t]
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(card_w, 0)
		card.add_theme_constant_override("separation", 6)
		var pic := ModelThumb.tower(t, 1)
		pic.custom_minimum_size = Vector2(0, 92)
		card.add_child(pic)
		card.add_child(_centred(_text(info.name, 19, CREAM)))
		# The chips take what height is left over, so every card's description and Build button sit on one line.
		var chips := _chips(t, 1, "a")
		chips.alignment = FlowContainer.ALIGNMENT_CENTER
		chips.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_child(chips)
		var desc := _centred(_text(info.desc, 13, CREAM.darkened(0.25), true))
		desc.custom_minimum_size = Vector2(card_w, DESC_H)
		card.add_child(desc)
		var affordable := int(GameState.s.money) >= int(info.cost)
		var fits := TowerRules.fits(_pad, t)
		var b := _button(("Build  ₱%d" % info.cost) if fits else "Not on the roof", GOLD if affordable and fits else Color("7a6f68"))
		b.disabled = not affordable or not fits
		b.pressed.connect(func() -> void: GameState.request("build", [_pad, t]))
		card.add_child(b)
		row.add_child(card)


func _tower_panel() -> void:
	var t: Dictionary = GameState.s.towers.get(str(_pad), {})
	if t.is_empty():
		_kind = "pad"
		_build_cards()
		return
	var lv := int(t.level)
	var br := TowerRules.branch_of(t)
	var st := TowerRules.stats(t.type, lv, br)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	_panel.add_child(body)
	_header("%s   %s" % [TowerRules.display_name(t.type, lv, br), "★".repeat(lv) + "☆".repeat(3 - lv)], body).add_theme_color_override("font_color", GOLD if lv < 3 else TowerModels.evolve_color(t.type, br))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24 if not _touch_on() else 14)
	body.add_child(h)
	# Left: the tower over its stats, centred; right: what you can do with it. Both centred on each other.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300 if _touch_on() else 420, 0)
	left.add_theme_constant_override("separation", 8)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(left)
	var pic := ModelThumb.tower(t.type, lv, br)
	pic.custom_minimum_size = Vector2(0, 112)
	left.add_child(pic)
	var chips := _chips(t.type, lv, br)
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	if st.has("dmg") and not st.has("buff"):
		chips.add_child(StatChip.make("bullet", "%d DPS" % int(TowerRules.dps(t.type, lv, br)), GOLD))
	left.add_child(chips)
	var tower := manager.tower_at(_pad) if manager else null
	if tower and GameState.is_host():
		left.add_child(_centred(_text("Damage dealt: %d" % tower.dealt, 16, CREAM.darkened(0.2))))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.custom_minimum_size = Vector2(300 if _touch_on() else 440, 0)
	h.add_child(right)
	var cost := TowerRules.upgrade_cost(t.type, lv)
	if cost > 0 and lv == 2:
		var ok := int(GameState.s.money) >= cost
		right.add_child(_text("EVOLVE: pick one form  (₱%d)" % cost, 16, CREAM))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		right.add_child(row)
		for b_id in ["a", "b"]:
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
			var form := ModelThumb.tower(t.type, 3, b_id)   # what it would become
			form.custom_minimum_size = Vector2(0, 64)
			col.add_child(form)
			var nm := TowerRules.display_name(t.type, 3, b_id)
			var b := _button("%s\n%s   Range %.0f m" % [nm, TowerRules.power(t.type, 3, b_id), float(TowerRules.stats(t.type, 3, b_id).range)],
				TowerModels.evolve_color(t.type, b_id).lerp(CREAM, 0.35) if ok else Color("7a6f68"))
			b.custom_minimum_size = Vector2(0, 58)
			b.tooltip_text = TowerRules.blurb(t.type, b_id)
			var need_bp: bool = b_id == "b" and not LootRules.has_bp(GameState.s, LootRules.BRANCH_BP[t.type])
			if need_bp:
				b.text = "%s\nNeeds its blueprint (chests)" % nm
				UiKit.paint(b, Color("5a4f63"), 16)
			b.disabled = not ok or need_bp
			b.pressed.connect(func() -> void: GameState.request("upgrade", [_pad, b_id, lv]))
			col.add_child(b)
			col.add_child(_text(TowerRules.blurb(t.type, b_id), 13, CREAM.darkened(0.15), true))
	elif cost > 0:
		right.add_child(_text("Next: %s -> %s" % [TowerRules.power(t.type, lv), TowerRules.power(t.type, lv + 1)], 16, CREAM))
		var ok := int(GameState.s.money) >= cost
		var b := _button("Upgrade to level 2  ₱%d" % cost, GOLD if ok else Color("7a6f68"))
		b.disabled = not ok
		b.pressed.connect(func() -> void: GameState.request("upgrade", [_pad, "a", lv]))
		right.add_child(b)
	else:
		right.add_child(_text("Fully evolved: " + TowerRules.blurb(t.type, br), 16, TowerModels.evolve_color(t.type, br)))
	var mode := _button("Target: %s" % TowerRules.MODE_NAMES[t.get("mode", "first")], Color("bfe3ef"))
	mode.pressed.connect(func() -> void: GameState.request("tmode", [_pad]))
	right.add_child(mode)
	var sell := _button("Sell  +₱%d" % TowerRules.sell_refund(int(t.spent)), Color("e7a18f"))
	sell.pressed.connect(func() -> void: GameState.request("sell", [_pad]))
	right.add_child(sell)


func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _text(s: String, size: int, c: Color, wrap := false) -> Label:
	return UiKit.label(s, size, c, false, wrap)


func _button(s: String, c: Color) -> Button:
	return UiKit.button(s, c, "sm")