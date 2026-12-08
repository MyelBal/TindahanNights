class_name DawnScreen
extends Control
## Dawn: a full-screen night report in the same style as the closing-time summary. Headline (survived or
## wrecked), the night as a receipt (creatures defeated, bounty, repairs, the night's total), the
## wallet, and the two ways on: the expedition portal or straight to the next day.

const S := preload("res://scripts/ui/summary_screen.gd")
const PLUM := Color("2b1d2e")
const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const GREEN := Color("7ee081")
const RED := Color("ff6b6b")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	var s: Dictionary = GameState.s
	var n: Dictionary = s.night
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 56)
	m.add_theme_constant_override("margin_top", 34)
	m.add_theme_constant_override("margin_bottom", 30)
	add_child(m)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 22)
	m.add_child(main)
	# Headline and wallet.
	var top := HBoxContainer.new()
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wrecked: bool = n.get("destroyed", false)
	t.add_child(S.text_label("DAWN  ·  NIGHT %d" % int(s.day), 16, DIM))
	t.add_child(S.text_label("The store was wrecked..." if wrecked else "The store survived the night!", 44, RED if wrecked else GOLD))
	top.add_child(t)
	var w := PanelContainer.new()
	w.add_theme_stylebox_override("panel", S.style_box(Color(GOLD, 0.12), GOLD, 2, 16, 14))
	var wr := HBoxContainer.new()
	wr.add_theme_constant_override("separation", 12)
	wr.add_child(_icon("coin", GOLD, 44))
	var wc := VBoxContainer.new()
	wc.add_theme_constant_override("separation", -4)
	wc.add_child(S.text_label("WALLET", 14, Color(GOLD, 0.8)))
	wc.add_child(S.text_label("₱%d" % int(s.money), 52, GOLD))
	wr.add_child(wc)
	w.add_child(wr)
	top.add_child(w)
	main.add_child(top)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(body)
	body.add_child(_night_card(n))
	body.add_child(_next(s))
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	if not wrecked:   # a night survived is worth a little confetti
		(func() -> void: CuteFx.burst(self, size * Vector2(0.4, 0.2), "star", 30, GOLD)).call_deferred()
	if str(n.get("omen", "")) != "":   # a voice from below (OmenRules), over the report
		add_child(OmenBanner.new(str(n.omen)))
	# The siege's dawn: Christmas morning and the choice come first (the campaign's act may land just after
	# the dawn event, so the state is watched too).
	GameState.changed.connect(_check_ending)
	_check_ending()


var _ending: EndingScreen


func _check_ending() -> void:
	if _ending == null and CampaignRules.ending_due(GameState.s) and not GameState.s.night.get("destroyed", false):
		_ending = EndingScreen.new()
		add_child(_ending)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Color("1b1530"), 0.985))


func _night_card(n: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(620, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", S.style_box(CARD, Color(CREAM, 0.08), 1, 18, 26))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var head := HBoxContainer.new()
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 12)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	head.add_child(PlushFaves.make(64.0))
	v.add_child(head)
	titles.add_child(S.text_label("THE NIGHT", 16, DIM))
	# Creatures defeated, as chips that flow onto new lines (in one row, 9 kinds pushed the card ~1250 px wide
	# and What next off the screen).
	titles.add_child(S.text_label("%d defeated" % int(n.get("kills", 0)), 24, CREAM))
	var kills := HFlowContainer.new()
	kills.add_theme_constant_override("h_separation", 8)
	kills.add_theme_constant_override("v_separation", 8)
	var by: Dictionary = n.get("by_type", {})
	for k in by:
		var c := PanelContainer.new()
		c.add_theme_stylebox_override("panel", S.style_box(Color(0, 0, 0, 0.25), Color(CREAM, 0.15), 1, 10, 8))
		c.add_child(S.text_label("%s ×%d" % [FolkloreModels.display_name(k), int(by[k])], 15, DIM))
		kills.add_child(c)
	v.add_child(kills)
	var streak := StreakRules.dawn_line(n)
	if streak.text != "":
		v.add_child(S.text_label(streak.text, 16, GOLD if streak.best else DIM))
	if int(n.get("wire", 0)) > 0:   # the barbed wire upgrade at work (StoreRules.night_wire)
		var wk := int(n.get("wire_kills", 0))
		v.add_child(S.text_label("Barbed wire hit back %d damage%s" % [int(n.wire),
			(", finished off %d" % wk) if wk > 0 else ""], 16, DIM))
	var bounty := int(n.get("bounty", 0))
	var repair := int(n.get("repair", 0))
	var houses := int(n.get("house_repair", 0))
	var lost := int(n.get("houses_lost", 0))
	# The chapter perks that changed these numbers say so (CampaignRules.PERKS): they were earned, show them working.
	var bounty_perk := CampaignRules.bonus(GameState.s, "bounty")
	var repair_perk := CampaignRules.bonus(GameState.s, "repair")
	v.add_child(_row("coin", "Bounty" + ("  (+%d%% from chapter perks)" % int(round(bounty_perk * 100.0)) if bounty_perk > 0.0 and bounty > 0 else ""), bounty, GREEN))
	# The HP the bill paid for, not the night's damage count: they differ once max HP rose (it read "0 damage"
	# next to a repair bill). The perk can come from Spare parts or Lucky lanterns: name neither.
	v.add_child(_row("build", "Store repairs  (%d HP%s)" % [int(n.get("repair_hp", n.get("damage", 0))),
		", -%d%% from chapter perks" % int(round(repair_perk * 100.0)) if repair_perk > 0.0 and repair > 0 else ""], -repair, RED))
	v.add_child(_row("heart", "Neighbors' houses" + ("  (%d wrecked, reputation down)" % lost if lost > 0 else ""), -houses, RED))
	var helped := int(n.get("bayanihan", 0))
	if helped > 0:   # StoreRules.BILL_SHARE: the rest of the bill, covered by the barangay (not money in the wallet)
		v.add_child(S.text_label("Bayanihan: the neighbors covered ₱%d of the repairs, so half your wallet is still yours." % helped, 16, GREEN, true))
	var sep := ColorRect.new()
	sep.color = Color(CREAM, 0.15)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)
	var net := bounty - repair - houses
	var nr := HBoxContainer.new()
	var nl := S.text_label("THE NIGHT'S TOTAL", 20, CREAM)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(nl)
	var nv := S.text_label("₱0", 56, GOLD if net >= 0 else RED)
	nr.add_child(nv)
	v.add_child(nr)
	var tw := nv.create_tween()
	tw.tween_interval(0.4)
	tw.tween_method(func(x: float) -> void: nv.text = ("₱%d" if x >= 0 else "-₱%d") % absi(int(round(x))), 0.0, float(net), 0.8)
	return p


func _row(icon: String, label: String, amount: int, color: Color) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var on := amount != 0
	h.add_child(_icon(icon, color if on else Color(DIM, 0.5), 24))
	var l := S.text_label(label, 19, CREAM if on else Color(DIM, 0.6))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(S.text_label(("+₱%d" if amount > 0 else ("-₱%d" if amount < 0 else "₱%d")) % absi(amount), 22, color if on else Color(DIM, 0.6)))
	return h


## The two ways on, as big cards with one button each.
func _next(s: Dictionary) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(S.text_label("WHAT NEXT", 16, DIM))
	var host: bool = GameState.is_host()
	v.add_child(_choice("map", "Enter the portal", "Explore the forest before work: chests with coins and blueprints, lots to open branches. Creatures roam out there.",
		"Enter the portal" if host else "Waiting for the host...", GOLD, host, func() -> void: GameState.request("expedition")))
	v.add_child(_choice("door", "Open the store", "Skip the forest and start day %d right away." % (int(s.day) + 1),
		"Open the store" if host else "Waiting for the host...", CREAM, host, func() -> void: GameState.request("continue")))
	# The guest has nothing to press above but "Waiting for the host...": the machine is theirs to play.
	v.add_child(_choice("heart", "Sungkit Machine", "Win a Merienda Friend for the store.", "Play", Color("ff9cc2"), true, _open_plush, true))
	return v


func _open_plush() -> void:
	PlushPanel.open_over(self)


## `compact`: one slim row (the button beside the words) so a third card still fits 720 px.
func _choice(icon: String, title: String, text: String, action: String, color: Color, enabled: bool, cb: Callable, compact := false) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", S.style_box(CARD, Color(color, 0.35), 2, 16, 14 if compact else 22))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	p.add_child(h)
	var ic := _icon(icon, color, 48)
	h.add_child(ic)
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(S.text_label(title, 26, CREAM))
	var d := S.text_label(text, 16, DIM, true)
	d.custom_minimum_size = Vector2(0 if compact else 300, 0)
	t.add_child(d)
	var b := UiKit.button(action, color, "lg")
	b.disabled = not enabled
	b.pressed.connect(cb)
	h.add_child(t)
	if compact:
		b.custom_minimum_size = Vector2(150, 64)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	else:
		t.add_child(b)
	return p


func _icon(kind: String, color: Color, px: int) -> Control:
	var ic := UiKit.IconRect.new()
	ic.kind = kind
	ic.color = color
	ic.custom_minimum_size = Vector2(px, px)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return ic
