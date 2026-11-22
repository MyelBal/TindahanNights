class_name TowerUI
extends CanvasLayer
## Build-mode banner, build cards for an empty pad, and the selected tower panel
## (stats, upgrade / EVOLVE, sell). Requests go to the host through GameState.

const CREAM := Color("fff4d6")
const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const TEAL := Color("3f8f86")
const RED := Color("d8352f")

var manager: TowerManager
var _banner: Label
var _panel: PanelContainer
var _kind := ""
var _pad := -1


func _ready() -> void:
	layer = 4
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
	_banner.visible = on


func show_for(kind: String, pad: int) -> void:
	_kind = kind
	_pad = pad
	_refresh()


func _refresh() -> void:
	if _panel:
		_panel.queue_free()
		_panel = null
	if _kind == "" or _pad < 0:
		return
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(PLUM, 0.94)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(16)
	sb.border_color = GOLD
	sb.border_width_top = 4
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.position = Vector2(-470, -290)
	_panel.custom_minimum_size = Vector2(940, 0)
	add_child(_panel)
	if _kind == "pad":
		_build_cards()
	else:
		_tower_panel()


func _build_cards() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)
	col.add_child(_text("BUILD A TOWER        Money: ₱%d" % GameState.s.money, 22, GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for t in TowerRules.ORDER:
		var info: Dictionary = TowerRules.TOWERS[t]
		var st := TowerRules.stats(t, 1)
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(212, 0)
		card.add_child(_text(info.name, 20, CREAM))
		card.add_child(_text(info.desc, 15, CREAM.darkened(0.25), true))
		var line := "DPS %d   Range %.0f m" % [int(TowerRules.dps(t, 1)), float(st.range)]
		if st.has("slow"):
			line = "Slows %d%%   Range %.1f m" % [int(float(st.slow) * 100), float(st.range)]
		card.add_child(_text(line, 15, TEAL.lightened(0.4)))
		var affordable := int(GameState.s.money) >= int(info.cost)
		var b := _button("Build  ₱%d" % info.cost, GOLD if affordable else Color("7a6f68"))
		b.disabled = not affordable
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
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	_panel.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	h.add_child(left)
	left.add_child(_text("%s   %s" % [TowerRules.display_name(t.type, lv, br), "★".repeat(lv) + "☆".repeat(3 - lv)], 24, GOLD if lv < 3 else TowerModels.evolve_color(t.type, br)))
	var stats := "Damage %d   Rate %.1f/s   Range %.1f m   DPS %d" % [int(st.dmg), float(st.rate), float(st.range), int(TowerRules.dps(t.type, lv, br))]
	left.add_child(_text(stats, 17, CREAM))
	var extra := []
	if st.has("splash"): extra.append("Splash %.1f m" % float(st.splash))
	if st.has("chain"): extra.append("Chains to %d" % int(st.chain))
	if st.has("slow"): extra.append("Slow %d%%" % int(float(st.slow) * 100))
	if st.has("freeze"): extra.append("Freeze %.1f s" % float(st.freeze))
	if st.has("burn"): extra.append("Burn %d/s" % int(st.burn))
	if not extra.is_empty():
		left.add_child(_text("   ".join(extra), 16, TEAL.lightened(0.4)))
	var tower := manager.tower_at(_pad) if manager else null
	if tower and GameState.is_host():
		left.add_child(_text("Damage dealt: %d" % tower.dealt, 16, CREAM.darkened(0.2)))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(440, 0)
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
			var nm := TowerRules.display_name(t.type, 3, b_id)
			var b := _button("%s\nDPS %d   Range %.0f m" % [nm, int(TowerRules.dps(t.type, 3, b_id)), float(TowerRules.stats(t.type, 3, b_id).range)],
				TowerModels.evolve_color(t.type, b_id).lerp(CREAM, 0.35) if ok else Color("7a6f68"))
			b.custom_minimum_size = Vector2(0, 58)
			b.tooltip_text = TowerRules.blurb(t.type, b_id)
			b.disabled = not ok
			b.pressed.connect(func() -> void: GameState.request("upgrade", [_pad, b_id]))
			col.add_child(b)
			col.add_child(_text(TowerRules.blurb(t.type, b_id), 13, CREAM.darkened(0.15), true))
	elif cost > 0:
		right.add_child(_text("Next: DPS %d -> %d" % [int(TowerRules.dps(t.type, lv)), int(TowerRules.dps(t.type, lv + 1))], 16, CREAM))
		var ok := int(GameState.s.money) >= cost
		var b := _button("Upgrade to level 2  ₱%d" % cost, GOLD if ok else Color("7a6f68"))
		b.disabled = not ok
		b.pressed.connect(func() -> void: GameState.request("upgrade", [_pad]))
		right.add_child(b)
	else:
		right.add_child(_text("Fully evolved: " + TowerRules.blurb(t.type, br), 16, TowerModels.evolve_color(t.type, br)))
	var mode := _button("Target: %s" % TowerRules.MODE_NAMES[t.get("mode", "first")], Color("bfe3ef"))
	mode.pressed.connect(func() -> void: GameState.request("tmode", [_pad]))
	right.add_child(mode)
	var sell := _button("Sell  +₱%d" % TowerRules.sell_refund(int(t.spent)), Color("e7a18f"))
	sell.pressed.connect(func() -> void: GameState.request("sell", [_pad]))
	right.add_child(sell)


func _text(s: String, size: int, c: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(200, 0)
	return l


func _button(s: String, c: Color) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 17)
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(4)
	sb.border_color = c.darkened(0.35)
	sb.border_width_bottom = 4
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	b.add_theme_stylebox_override("normal", sb)
	var hv := sb.duplicate()
	hv.bg_color = c.lightened(0.12)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("disabled", sb)
	b.add_theme_color_override("font_color", PLUM)
	b.add_theme_color_override("font_hover_color", PLUM)
	b.add_theme_color_override("font_disabled_color", Color(PLUM, 0.6))
	return b
