class_name SummaryScreen
extends Control
## Closing time: a full-screen day summary. Left: today's results as a receipt (what came in, what was
## lost, earnings, reputation). Right: where to spend it, in tabs of cards (Restock, Store & staff,
## Armory, Garage). Top right: the wallet, big and gold, counting up or down with a falling "-₱" on every
## purchase (like the night HUD). Bottom right: the one main action, close the store for the night.
## Colors are few on purpose: plum and cream, gold for money and the main action, green/red for gains/losses.

const PLUM := Color("2b1d2e")
const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const GREEN := Color("7ee081")
const RED := Color("ff6b6b")
## Guns, armor, gear and towers are bought in the armory (the Armory button opens it on its Character page).
const TABS := [["restock", "Restock", "build"], ["store", "Store & staff", "gear"], ["garage", "Garage", "map"]]

## Leave pressed in a walk-in shop (`shop`); the closing screen itself never emits it.
signal closed

## "" = the closing screen. A ShopRules id ("vehicles" or "pets") = that walk-in shop: the same cards as the
## closing screen's Garage or pet treats, alone, with a Leave button instead of the results and Close the store.
var shop := ""
var _tab := "restock"
var _tab_btns := {}
var _body: GridContainer
var _wallet: Label
var _wallet_shown := -1
var _wallet_tw: Tween
var _wallet_box: Control
var _rep_label: Label
## The restock order being edited ({pid: crates}), filled from StoreRules.restock_plan once a day.
var _order := {}
var _order_day := -1
## One id per Place order intent: a resend replays it (the host answers "dup"), it never buys twice.
var _order_id := ""
var _order_pending := false
var _order_msg := ""
## The draft was changed by hand. Until then it is the suggestion, recomputed from the stock on every update:
## after the partner's order raised the stock it drops (user test 2026-11-27: the host's screen still offered
## the same order, so it could be bought twice).
var _order_edited := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 56)
	m.add_theme_constant_override("margin_top", 34)
	m.add_theme_constant_override("margin_bottom", 30)
	add_child(m)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 20)
	m.add_child(main)
	main.add_child(_top_bar())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(body)
	if shop == "":
		body.add_child(_today_card())
	body.add_child(_shop())
	main.add_child(_bottom_bar() if shop == "" else _leave_bar())
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	GameState.event.connect(_on_event)
	refresh()


## The host answered my bulk order: the button works again; a done order clears the id for the next one.
func _on_event(name: String, data: Dictionary) -> void:
	if name != "result" or str(data.get("action", "")) != "bulk_order" or int(data.get("peer", 0)) != Net.my_id():
		return
	_order_pending = false
	match str(data.get("result", "")):
		"ok", "dup":
			_order_id = ""
			_order = StoreRules.restock_plan(GameState.s)
			_order_edited = false
			_order_msg = "Ordered. The boxes are in the bodega."
		"money":
			_order_msg = "Not enough money for that order."
		_:
			_order_msg = "Nothing to order."
	refresh()


## The backdrop: the whole screen, so the day's HUD and the world stay out of the way.
func _draw() -> void:
	# A walk-in shop is fully opaque: the town sign behind it ghosted through at 98.5%.
	draw_rect(Rect2(Vector2.ZERO, size), Color(PLUM.darkened(0.25), 0.985 if shop == "" else 1.0))


# ------------------------------------------------------------------ top bar and wallet

func _top_bar() -> Control:
	var s: Dictionary = GameState.s
	var h := HBoxContainer.new()
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 0)
	if shop != "":
		t.add_child(_l("OPEN BY DAY  ·  %s" % str(ShopRules.by_id(shop).get("sells", "")).to_upper(), 16, DIM))
		t.add_child(_l(str(ShopRules.by_id(shop).get("name", "Shop")), 40, CREAM))
	else:
		t.add_child(_l("CLOSING TIME", 16, DIM))
		t.add_child(_l("Day %d  ·  %s" % [int(s.day), StoreTiers.tier(s).name], 40, CREAM))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	var w := PanelContainer.new()
	w.add_theme_stylebox_override("panel", _box(Color(GOLD, 0.12), GOLD, 2, 16, 14))
	var wr := HBoxContainer.new()
	wr.add_theme_constant_override("separation", 12)
	var ic := UiKit.IconRect.new()
	ic.kind = "coin"
	ic.color = GOLD
	ic.custom_minimum_size = Vector2(44, 44)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wr.add_child(ic)
	var wc := VBoxContainer.new()
	wc.add_theme_constant_override("separation", -4)
	wc.add_child(_l("WALLET", 14, Color(GOLD, 0.8)))
	_wallet = _l("₱0", 52, GOLD)
	wc.add_child(_wallet)
	wr.add_child(wc)
	w.add_child(wr)
	_wallet_box = w
	h.add_child(w)
	return h


## The wallet follows GameState: counts to the new amount and drops a "-₱x" (or lifts a "+₱x").
func _update_wallet(money: int) -> void:
	if _wallet_shown < 0:
		_wallet_shown = money
		_wallet.text = "₱%d" % money
		return
	if money == _wallet_shown:
		return
	var d := money - _wallet_shown
	_float_money(d)
	if _wallet_tw:
		_wallet_tw.kill()
	var from := _wallet_shown
	_wallet_shown = money
	_wallet_tw = create_tween()
	_wallet_tw.tween_method(func(v: float) -> void: _wallet.text = "₱%d" % int(round(v)), float(from), float(money), 0.45)
	_wallet.pivot_offset = _wallet.size * 0.5
	_wallet.scale = Vector2(1.08, 1.08)
	create_tween().tween_property(_wallet, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func _float_money(d: int) -> void:
	var f := _l(("+₱%d" if d > 0 else "-₱%d") % absi(d), 30, GREEN if d > 0 else RED)
	add_child(f)
	var r := _wallet_box.get_global_rect()
	f.position = Vector2(r.position.x + 70, r.end.y - (24.0 if d > 0 else 6.0))
	var tw := f.create_tween().set_parallel(true)
	tw.tween_property(f, "position:y", f.position.y + (-46.0 if d > 0 else 60.0), 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(f, "modulate:a", 0.0, 0.9).set_delay(0.35)
	tw.chain().tween_callback(f.queue_free)


# ------------------------------------------------------------------ today

func _today_card() -> Control:
	var s: Dictionary = GameState.s
	var lg: Dictionary = s.log
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(520, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.add_theme_stylebox_override("panel", _box(CARD, Color(CREAM, 0.08), 1, 18, 26))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var head := HBoxContainer.new()
	var today := _l("TODAY", 16, DIM)
	today.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(today)
	head.add_child(PlushFaves.make(60.0))
	v.add_child(head)
	var rows := [
		["coin", "Sales", int(lg.sales), GREEN, ""],
		["heart", "Tips", int(lg.tips), GREEN, ""],
		["reload", "Too much change given", -int(lg.lost_change), RED, ""],
		["lock", "Fake receipts accepted", -int(lg.lost_fake), RED, ""],
		["book", "Utang on the listahan", int(lg.utang), DIM, "pay later"],
	]
	if int(lg.get("branch_income", 0)) > 0:
		rows.insert(2, ["flag", "Branches (this morning)", int(lg.branch_income), GREEN, ""])
	var delay := 0.1
	for r in rows:
		var row := _money_row(r[0], r[1], int(r[2]), r[3], r[4])
		v.add_child(row)
		row.modulate.a = 0.0
		row.create_tween().tween_property(row, "modulate:a", 1.0, 0.25).set_delay(delay)
		delay += 0.12
	var sep := ColorRect.new()
	sep.color = Color(CREAM, 0.15)
	sep.custom_minimum_size = Vector2(0, 2)
	v.add_child(sep)
	var net := StoreRules.net_today(s)
	var nr := HBoxContainer.new()
	var nl := _l("TODAY'S EARNINGS", 20, CREAM)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(nl)
	var nv := _l("₱0", 56, GOLD)
	nr.add_child(nv)
	v.add_child(nr)
	var tw := nv.create_tween()
	tw.tween_interval(delay)
	tw.tween_method(func(x: float) -> void: nv.text = "₱%d" % int(round(x)), 0.0, float(net), 0.9).set_ease(Tween.EASE_OUT)
	# People, at a glance.
	var chips := HFlowContainer.new()   # flows onto a second line when a fourth chip shows
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 8)
	chips.add_child(_chip("Served", int(lg.served), CREAM))
	chips.add_child(_chip("Left angry", int(lg.angry), RED if int(lg.angry) > 0 else DIM))
	chips.add_child(_chip("Fakes caught", int(lg.caught), GREEN if int(lg.caught) > 0 else DIM))
	# Shutting out a disguised aswang raises reputation (StoreRules, log.shooed): without this chip a day with
	# no one served still showed "+2" with nothing to explain it.
	if int(lg.get("shooed", 0)) > 0:
		chips.add_child(_chip("Aswang shut out", int(lg.shooed), GREEN))
	v.add_child(chips)
	var rep_d := int(s.rep) - int(lg.get("rep_start", s.rep))
	var stars := clampi(int(round(float(s.rep) / 20.0)), 0, 5)
	var rr := HBoxContainer.new()
	rr.add_child(_l("Reputation  ", 18, DIM))
	rr.add_child(_l("★".repeat(stars) + "☆".repeat(5 - stars), 24, GOLD))
	_rep_label = _l("   %d  (%s%d)" % [int(s.rep), "+" if rep_d >= 0 else "", rep_d], 18, GREEN if rep_d >= 0 else RED)
	rr.add_child(_rep_label)
	v.add_child(rr)
	var notes: Array = []
	for who in lg.get("staff_left", []):  # StaffRules.pay_wages: staff who quit (unpaid)
		var info: Dictionary = StaffRules.STAFF.get(str(who), {})
		notes.append("%s quit: there was no money for wages this morning." % info.get("name", str(who)))
	if int(lg.get("manager_order", 0)) > 0:
		notes.append("Ma'am Cora ordered stock this morning: ₱%d." % int(lg.manager_order))
	for n in lg.get("new_suki", []):
		notes.append("%s is now your suki!" % n)
	for n in notes:
		v.add_child(_l("•  " + str(n), 16, DIM, true))
	return p


func _money_row(icon: String, label: String, amount: int, color: Color, note: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var ic := UiKit.IconRect.new()
	ic.kind = icon
	ic.color = color if amount != 0 else Color(DIM, 0.5)
	ic.custom_minimum_size = Vector2(24, 24)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := _l(label + ("   (" + note + ")" if note != "" else ""), 19, CREAM if amount != 0 else Color(DIM, 0.6))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var sign := "+" if amount > 0 and color == GREEN else ("-" if amount < 0 else "")
	h.add_child(_l("%s₱%d" % [sign, absi(amount)], 22, color if amount != 0 else Color(DIM, 0.6)))
	return h


func _chip(label: String, n: int, color: Color) -> Control:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.25), Color(color, 0.4), 1, 12, 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(_l(str(n), 22, color))
	var t := _l(label, 15, DIM)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	c.add_child(h)
	return c


# ------------------------------------------------------------------ shop (tabs of cards)

func _shop() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if shop == "":
		v.add_child(_tabs())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body = GridContainer.new()
	_body.columns = 2
	_body.add_theme_constant_override("h_separation", 14)
	_body.add_theme_constant_override("v_separation", 14)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	v.add_child(scroll)
	return v


## The closing screen's tab row (Restock, Store & staff, Garage) and the Armory button.
func _tabs() -> Control:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	tabs.add_child(_l("SPEND  ", 16, DIM))
	for t in TABS:
		var b := UiKit.button(t[1], CREAM, "md")
		UiKit.add_icon(b, t[2])
		b.pressed.connect(func() -> void:
			_tab = t[0]
			refresh())
		_tab_btns[t[0]] = b
		tabs.add_child(b)
	var armory := UiKit.button("Armory", Color("ff9cc2"), "md")
	UiKit.add_icon(armory, "pistol")
	armory.tooltip_text = "Guns, armor, gear and towers"
	armory.pressed.connect(func() -> void: open_loadout("character"))
	tabs.add_child(armory)
	return tabs


## What the cards show depends on (the wallet, the store's level, staff, pets, treats, rides, upgrades, the
## order, the log): `refresh_if_changed` rebuilds only when this changes. By day the state changes many
## times a second (customers, the clock), and rebuilding every card on each change made the walk-in shops'
## cards blink (user 2026-12-03: "Aling Nena pet shop is blinking").
static func cards_key(s: Dictionary) -> String:
	var parts := [s.get("money", 0), s.get("day", 0), s.get("rep", 0), s.get("store_tier", 1), s.get("store_hp", 0),
		s.get("staff", {}), s.get("pets", {}), s.get("treats", {}), s.get("vehicles", {}), s.get("materials", {}),
		s.get("upgrades", {}), s.get("memories", []), s.get("log", {}).get("orders", [])]
	return str(parts)


var _cards_key := ""


## Rebuild only when what the cards show changed (see cards_key); the wallet's count-up runs either way.
func refresh_if_changed() -> void:
	var k := cards_key(GameState.s) + _tab
	if k == _cards_key:
		return
	_cards_key = k
	refresh()


## Rebuild what depends on the state: wallet, tab highlight and the cards (money changed, item bought).
func refresh() -> void:
	var s: Dictionary = GameState.s
	_update_wallet(int(s.money))
	for k in _tab_btns:
		var b: Button = _tab_btns[k]
		UiKit.paint(b, GOLD if k == _tab else Color("5a4a5f"), 16)
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:  # keep room for the tab's icon
			var sb := b.get_theme_stylebox(st)
			if sb:
				sb.content_margin_left = 44.0
		for c in b.get_children():
			if c is UiKit.IconRect:
				c.color = UiKit.ink_for(GOLD if k == _tab else Color("5a4a5f"))
				c.queue_redraw()
	for c in _body.get_children():
		c.queue_free()
	_body.columns = 1 if _tab == "restock" and shop == "" else 2
	if shop != "":
		var empty := ShopRules.empty_state(shop, s)
		if not empty.is_empty():
			_body.columns = 1
			_body.add_child(_empty_card("heart" if shop == "pets" else "lock", str(empty.title), str(empty.body)))
			return
	match shop:
		"vehicles":
			_garage_cards(s)
			return
		"pets":
			_treat_cards(s)
			return
	match _tab:
		"restock":
			_body.add_child(_sales_panel(s))
			_treat_cards(s)
		"store": _store_cards(s)
		"garage": _garage_cards(s)


## A walk-in shop with nothing to sell: one readable card in the middle, saying why and what unlocks it.
func _empty_card(icon: String, title: String, body: String) -> Control:
	var wrap := CenterContainer.new()
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.custom_minimum_size.y = 300
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(CARD, Color(GOLD, 0.35), 2, 18, 28))
	p.custom_minimum_size.x = 440
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var ic := UiKit.IconRect.new()
	ic.kind = icon
	ic.color = Color("ff9cc2") if icon == "heart" else CREAM
	ic.custom_minimum_size = Vector2(64, 64)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var tl := _l(title, 30, CREAM, true)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var bl := _l(body, 19, DIM, true)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(bl)
	wrap.add_child(p)
	return wrap


func _treat_cards(s: Dictionary) -> void:
	if s.get("pets", {}).is_empty():
		return
	for kind in PetRules.TREAT_ORDER:
		var info: Dictionary = PetRules.TREATS[kind]
		var who: Array = (info["for"] as Array).filter(func(p): return s.get("pets", {}).has(p))
		if who.is_empty():
			continue
		var names := ", ".join(who.map(func(p): return PetRules.display_name(s, p)))
		_body.add_child(_card(Color("ff9cc2"), "heart", "%s x5  (for %s)" % [info.name, names], "You have %d. Hold one up with K." % PetRules.treats(s, kind),
			"Buy  ₱%d" % (int(info.price) * 5), int(info.price) * 5, func() -> void: GameState.request("buy_treat", [PetRules.new_buy_id(Net.my_id()), kind, 5])))


## Today's sales per item (sold, wanted, missed, in stock) beside the order for tomorrow: the manager's
## suggestion when she works (else the store's), each line editable, placed as one bulk order.
func _sales_panel(s: Dictionary) -> Control:
	if _order_day != int(s.day):
		_order_day = int(s.day)
		_order = StoreRules.restock_plan(s)
		_order_id = ""
		_order_msg = ""
		_order_edited = false
	elif not _order_edited and not _order_pending:
		_order = StoreRules.restock_plan(s)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(CARD, Color(CREAM, 0.06), 1, 14, 16))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var manager := StaffRules.working(s, "manager")
	var head := HBoxContainer.new()
	var title := _l("Today's sales and tomorrow's order", 20, CREAM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_l("Ma'am Cora's suggestion" if manager else "Suggested from today's demand", 14, GOLD if manager else DIM))
	v.add_child(head)
	var placed := _orders_text(s)
	if placed != "":
		v.add_child(_l(placed, 15, GREEN, true))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for h in ["Item", "Sold", "Wanted", "Missed", "In stock", "Order (boxes)"]:
		grid.add_child(_l(h, 13, DIM))
	for row in StoreRules.sales_report(s):
		var pid: String = row.pid
		var name_row := HBoxContainer.new()
		name_row.add_theme_constant_override("separation", 8)
		name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sw := ColorRect.new()
		sw.color = Catalog.info(pid).colors[0]
		sw.custom_minimum_size = Vector2(16, 16)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_row.add_child(sw)
		var soon := int(Catalog.info(pid).unlock_day) > int(s.day)
		name_row.add_child(_l(str(row.name) + ("  (new tomorrow)" if soon else ""), 16, CREAM))
		grid.add_child(name_row)
		grid.add_child(_l(str(row.sold), 16, CREAM))
		grid.add_child(_l(str(row.asked), 16, CREAM))
		grid.add_child(_l(str(row.missed), 16, RED if int(row.missed) > 0 else DIM))
		grid.add_child(_l(str(row.stock), 16, RED if int(row.stock) < int(row.asked) else CREAM))
		grid.add_child(_stepper(pid))
	var total := StoreRules.bulk_cost(s, _clean_order())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	var reset := UiKit.button("Use suggestion", Color("5a4a5f"), "sm")
	reset.pressed.connect(func() -> void:
		_order = StoreRules.restock_plan(GameState.s)
		_order_edited = false
		refresh())
	foot.add_child(reset)
	var msg := _l(_order_msg if _order_msg != "" else ("Order total  ₱%d" % total), 16, GOLD if _order_msg == "" else CREAM)
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(msg)
	var afford := total > 0 and total <= int(s.money)
	var place := UiKit.button("Place order  ₱%d" % total, GOLD if afford else Color("5a4a5f"), "md")
	place.disabled = not afford or _order_pending
	if total > int(s.money):
		place.tooltip_text = "Need ₱%d more" % (total - int(s.money))
	place.pressed.connect(func() -> void:
		if _order_pending:   # one order in flight at a time
			return
		_order_pending = true
		place.disabled = true
		if _order_id == "":
			_order_id = "%d-%d-%d" % [Net.my_id(), Time.get_ticks_usec(), randi()]
		_order_msg = ""
		GameState.request("bulk_order", [_order_id, _clean_order()]))
	foot.add_child(place)
	v.add_child(foot)
	return p


## One product's crates in the order: - n + (0 to StoreRules.MAX_BULK_CRATES). Editing starts a new order.
func _stepper(pid: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var n := int(_order.get(pid, 0))
	for d in [-1, 1]:
		var b := UiKit.button("-" if d < 0 else "+", Color("5a4a5f"), "sm")
		b.custom_minimum_size = Vector2(40, 0)
		b.disabled = (d < 0 and n <= 0) or (d > 0 and n >= StoreRules.MAX_BULK_CRATES) or _order_pending
		b.pressed.connect(func() -> void:
			_order[pid] = clampi(n + d, 0, StoreRules.MAX_BULK_CRATES)
			_order_edited = true
			_order_id = ""
			_order_msg = ""
			refresh())
		h.add_child(b)
		if d < 0:
			var l := _l(str(n), 18, GOLD if n > 0 else DIM)
			l.custom_minimum_size.x = 28
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(l)
	return h


## Today's orders, both of yours: "Ordered today: you 4 boxes (₱180), Lara 8 boxes (₱420)." ("" before any).
func _orders_text(s: Dictionary) -> String:
	var parts := []
	for o in s.get("log", {}).get("orders", []):
		var by := int(o.get("by", 0))
		var who := "you" if by == Net.my_id() else _player_name(by)
		parts.append("%s %d boxes (₱%d)" % [who, int(o.get("boxes", 0)), int(o.get("cost", 0))])
	return "" if parts.is_empty() else "Ordered today: " + ", ".join(parts) + "."


func _player_name(peer: int) -> String:
	var scene := get_tree().current_scene
	var p := scene.get_node_or_null("Players/%d" % peer) if scene else null
	return NameRules.shown(str(p.get("display_name")) if p else "", "your partner")


## The order as sent: only lines with crates.
func _clean_order() -> Dictionary:
	var out := {}
	for pid in _order:
		if int(_order[pid]) > 0:
			out[pid] = int(_order[pid])
	return out


func _store_cards(s: Dictionary) -> void:
	var nt := StoreTiers.next_tier(s)
	if nt.is_empty() or nt.get("soon", false):
		_body.add_child(_card(GOLD, "flag", StoreTiers.tier(s).name, "Next: %s, coming soon" % nt.name if not nt.is_empty() else "Top tier reached", "", -1, Callable()))
	else:
		var why := "" if int(s.rep) >= int(nt.rep) else "Needs reputation %d" % int(nt.rep)
		if int(s.get("day", 1)) < int(nt.get("day", 0)):
			why = "Opens on day %d, the week before Christmas" % int(nt.day)
		var seen := int(s.get("store_tier", 1))
		_body.add_child(_card(GOLD, "flag", "Upgrade to " + str(nt.name), why if why != "" else "Faster customers, higher prices",
			"Upgrade  ₱%d" % int(nt.cost), int(nt.cost) if why == "" else -1, func() -> void: GameState.request("tier_up", [seen])))
	# The staff: one card, the staff screen does the rest (roster, profiles, hiring, days off).
	var on := 0
	var off := 0
	var open := 0
	for who in StaffRules.ORDER:
		if StaffRules.working(s, who):
			on += 1
		elif bool(s.get("staff", {}).get(who, false)) and StaffRules.day_off(s, who):
			off += 1
		elif not bool(s.get("staff", {}).get(who, false)) and StaffRules.available(s, who):
			open += 1
	var line := "%d working" % on + (", %d on a day off" % off if off > 0 else "") + (", %d to hire" % open if open > 0 else "")
	_body.add_child(_card(CREAM, "heart", "Staff", line + ". Profiles, uniforms, hiring and days off.", "Open staff", 0, open_staff))
	# Store upgrades (StoreUpgrades): three levels each; level 2 needs Dale, level 3 Osev.
	for id in StoreUpgrades.ORDER:
		var info: Dictionary = StoreUpgrades.LINES[id]
		var lv := StoreUpgrades.level(s, id)
		var now := StoreUpgrades.describe(id, lv) if lv > 0 else "Not yet"
		var title := "%s   Lv %d/%d" % [info.name, lv, StoreUpgrades.MAX_LEVEL]
		if lv >= StoreUpgrades.MAX_LEVEL:
			_body.add_child(_card(GOLD, info.icon, title, now, "Max", -1, Callable()))
			continue
		var next := "Next: " + StoreUpgrades.describe(id, lv + 1)
		var need := StoreUpgrades.needs_tier(s, id)
		if int(s.get("store_tier", 1)) < need:
			_body.add_child(_card(CREAM, info.icon, title, "%s.  %s" % [now, next], "Needs %s" % StoreTiers.TIERS[need - 1].name, -1, Callable()))
			continue
		var c := StoreUpgrades.cost(s, id)
		_body.add_child(_card(CREAM, info.icon, title, "%s.  %s" % [now, next], "Upgrade  ₱%d" % c, c,
			func() -> void: GameState.request("store_up", [id, lv])))


func open_staff() -> void:
	var sp := StaffPanel.new()
	sp.closed.connect(refresh)
	add_child(sp)


## The armory (LoadoutPanel) on a page: "towers" (slots, every tower, unlocks) or "character" (guns, armor, gear).
func open_loadout(page := "towers") -> void:
	var lp := LoadoutPanel.new()
	lp.page = page
	lp.closed.connect(refresh)
	add_child(lp)


func _garage_cards(s: Dictionary) -> void:
	for vid in VehicleRules.ORDER:
		var v: Dictionary = VehicleRules.VEHICLES[vid]
		var why := VehicleRules.blocker(s, vid)
		if why == "shop":
			_body.add_child(_card(CREAM, "lock", "Kuya Ben's Garage", "Kuya Ben: \"Not open yet! Come back after your first memory together, and I will roll the bikes out.\"", "Opens after your first memory", -1, Callable()))
			return
		var mats := ""
		for m in v.mats:
			mats += "%d %s  " % [v.mats[m], LootRules.item_name(m)]
		var sub := "x%.2f speed  %s" % [v.speed, mats]
		match why:
			"owned": _body.add_child(_card(CREAM, "dash", v.name, sub, "Owned", -1, Callable()))
			"blueprint": _body.add_child(_card(CREAM, "lock", v.name, "Needs its blueprint", "", -1, Callable()))
			_:
				_body.add_child(_card(CREAM, "dash", v.name, sub + ("" if why == "" else "  (missing %s)" % why),
					"Buy  ₱%d" % int(v.cost), int(v.cost) if why in ["", "money"] else -1,
					func() -> void: GameState.request("vehicle_buy", [vid])))


## One shop card: an icon (or color swatch), a title, a short line and a buy button. `price` < 0 means the
## button is shown disabled (owned, locked); a price the wallet cannot cover says how much is missing.
func _card(accent: Color, icon: String, title: String, sub: String, action: String, price: int, cb: Callable) -> Control:
	var money := int(GameState.s.money)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(CARD, Color(CREAM, 0.06), 1, 14, 14))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	if icon == "":
		var sw := ColorRect.new()  # product color
		sw.color = accent
		sw.custom_minimum_size = Vector2(34, 34)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sw)
	else:
		var ic := UiKit.IconRect.new()
		ic.kind = icon
		ic.color = accent
		ic.custom_minimum_size = Vector2(34, 34)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Both lines wrap: an unwrapped line sets the card's minimum width, and one long title ("Dog biscuit x5
	# (for Queenchie, Queenie)") widened the whole grid past the window's right edge.
	t.add_child(_l(title, 19, CREAM, true))
	if sub != "":
		t.add_child(_l(sub, 14, DIM, true))
	h.add_child(t)
	if action != "":
		var afford := price >= 0 and money >= price
		var b := UiKit.button(action, GOLD if afford else Color("5a4a5f"), "sm")
		b.custom_minimum_size.x = 136
		b.disabled = not afford
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if price > money:
			b.tooltip_text = "Need ₱%d more" % (price - money)
		if cb.is_valid():
			# One click, one purchase: the button goes dead until the host answers (every answer resends the
			# state, which rebuilds these cards).
			b.pressed.connect(func() -> void:
				if b.disabled:
					return
				b.disabled = true
				cb.call())
		h.add_child(b)
	return p


# ------------------------------------------------------------------ bottom

func _bottom_bar() -> Control:
	var s: Dictionary = GameState.s
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var lanes: Array = LaneMap.lanes_for_night(int(s.day))
	var hint := _l("Night %d  ·  creatures from %s  ·  store %d/%d" % [int(s.day), LaneMap.describe(lanes).to_upper(),
		int(s.store_hp), StoreRules.store_hp_max(s)], 17, DIM)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# A boss, advent or finale night says so here too: this is the last screen before you close the store and
	# the night starts (it only showed in the day HUD's corner).
	var special := CampaignRules.tonight_text(s)
	if special != "":
		info.add_child(_l(special, 19, Color("ff9d8a")))
	info.add_child(hint)
	h.add_child(info)
	var host: bool = GameState.is_host()
	var go := UiKit.button("Close the store  →  Night %d" % int(s.day) if host else "Waiting for the host...", GOLD, "lg")
	UiKit.add_icon(go, "door")
	go.custom_minimum_size.x = 380
	go.disabled = not host
	go.pressed.connect(func() -> void: GameState.request("continue"))
	var machine := UiKit.button("Sungkit Machine", Color("ff9cc2"), "lg")
	UiKit.add_icon(machine, "heart")
	machine.custom_minimum_size = Vector2(300, 64)
	machine.pressed.connect(_open_plush)
	h.add_child(machine)
	h.add_child(go)
	return h


func _open_plush() -> void:
	PlushPanel.open_over(self)


## A walk-in shop's bottom row: when it closes, and the way out (Esc works too).
func _leave_bar() -> Control:
	var h := HBoxContainer.new()
	var hint := _l("Open by day and at dawn. Closed at night.", 17, DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hint)
	var go := UiKit.button("Leave", GOLD, "lg")
	UiKit.add_icon(go, "door")
	go.custom_minimum_size.x = 240
	go.pressed.connect(closed.emit)
	h.add_child(go)
	return h


func _unhandled_input(e: InputEvent) -> void:
	if shop != "" and e.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ helpers

func _l(text: String, px: int, color: Color, wrap := false) -> Label:
	return text_label(text, px, color, wrap)


func _box(bg: Color, border: Color, bw: int, radius: int, margin: int) -> StyleBoxFlat:
	return style_box(bg, border, bw, radius, margin)


## Shared with DawnScreen: a plain label and a rounded box in the screens' style.
static func text_label(text: String, px: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func style_box(bg: Color, border: Color, bw: int, radius: int, margin: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = border
	b.set_border_width_all(bw)
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(margin)
	return b
