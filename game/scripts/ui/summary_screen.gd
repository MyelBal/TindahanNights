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
const TABS := [["restock", "Restock", "build"], ["store", "Store & staff", "gear"], ["armory", "Guns & gear", "pistol"],
	["garage", "Garage", "map"]]

var _tab := "restock"
var _tab_btns := {}
var _body: GridContainer
var _wallet: Label
var _wallet_shown := -1
var _wallet_tw: Tween
var _wallet_box: Control
var _rep_label: Label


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
	body.add_child(_today_card())
	body.add_child(_shop())
	main.add_child(_bottom_bar())
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	refresh()


## The backdrop: the whole screen, so the day's HUD and the world stay out of the way.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(PLUM.darkened(0.25), 0.985))


# ------------------------------------------------------------------ top bar and wallet

func _top_bar() -> Control:
	var s: Dictionary = GameState.s
	var h := HBoxContainer.new()
	var t := VBoxContainer.new()
	t.add_theme_constant_override("separation", 0)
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
	v.add_child(_l("TODAY", 16, DIM))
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
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	chips.add_child(_chip("Served", int(lg.served), CREAM))
	chips.add_child(_chip("Left angry", int(lg.angry), RED if int(lg.angry) > 0 else DIM))
	chips.add_child(_chip("Fakes caught", int(lg.caught), GREEN if int(lg.caught) > 0 else DIM))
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
	v.add_child(tabs)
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
	match _tab:
		"restock":
			_restock_cards(s)
			_treat_cards(s)
		"store": _store_cards(s)
		"armory": _armory_cards(s)
		"garage": _garage_cards(s)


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
			"Buy  ₱%d" % (int(info.price) * 5), int(info.price) * 5, func() -> void: GameState.request("buy_treat", [kind, 5])))


func _restock_cards(s: Dictionary) -> void:
	for pid in Catalog.ORDER:
		var info: Dictionary = Catalog.info(pid)
		if int(info.unlock_day) > int(s.day) + 1 or Catalog.tier_of(pid) > int(s.get("store_tier", 1)):
			continue   # not yet, or the store is not big enough for it
		var cost: int = StoreRules.crate_cost(s, pid)
		var soon := int(info.unlock_day) > int(s.day)
		var sub := "Bodega %d  ·  Shelf %d" % [int(s.bodega.get(pid, 0)), int(s.shelf.get(pid, 0))]
		_body.add_child(_card(info.colors[0], "", info.name + ("   NEW tomorrow" if soon else ""), sub,
			"+1 box  ₱%d" % cost, cost, func() -> void: GameState.request("buy", [pid, 1])))


func _store_cards(s: Dictionary) -> void:
	var nt := StoreTiers.next_tier(s)
	if nt.is_empty() or nt.get("soon", false):
		_body.add_child(_card(GOLD, "flag", StoreTiers.tier(s).name, "Next: %s, coming soon" % nt.name if not nt.is_empty() else "Top tier reached", "", -1, Callable()))
	else:
		var why := "" if int(s.rep) >= int(nt.rep) else "Needs reputation %d" % int(nt.rep)
		_body.add_child(_card(GOLD, "flag", "Upgrade to " + str(nt.name), why if why != "" else "Faster customers, higher prices",
			"Upgrade  ₱%d" % int(nt.cost), int(nt.cost) if why == "" else -1, func() -> void: GameState.request("tier_up")))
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


## The armory (LoadoutPanel): slots, every tower with a live preview, unlocks and blueprints.
func open_loadout() -> void:
	var lp := LoadoutPanel.new()
	lp.closed.connect(refresh)
	add_child(lp)


func _armory_cards(s: Dictionary) -> void:
	# Towers are unlocked and picked in the armory screen (also O any time), not sold here.
	var lo := TowerRules.loadout(s)
	var locked: Array = TowerRules.ALL.filter(func(t): return not TowerRules.owned(s, t))
	var ahead := ("   ·   %d still locked, next: %s (%s)" % [locked.size(), TowerRules.TOWERS[locked[0]].name, TowerRules.lock_tag(s, locked[0])]) \
		if not locked.is_empty() else "   ·   all unlocked"
	_body.add_child(_card(GOLD, "build", "Towers", "Loadout: " + "  ".join(lo.map(func(t): return "%d %s" % [lo.find(t) + 1, TowerRules.TOWERS[t].name]))
		+ ahead, "Open the armory", 0, open_loadout))
	var at := int(s.get("armor", 0))
	var cur: Dictionary = GunRules.ARMOR[at]
	if at < GunRules.ARMOR.size() - 1:
		var nx: Dictionary = GunRules.ARMOR[at + 1]
		_body.add_child(_card(CREAM, "heal", "Armor: " + str(cur.name), "Next: %s (-%d%% damage)" % [nx.name, int(nx.reduce * 100)],
			"Upgrade  ₱%d" % int(nx.cost), int(nx.cost), func() -> void: GameState.request("armor_up")))
	else:
		_body.add_child(_card(CREAM, "heal", "Armor: " + str(cur.name), "Best armor", "", -1, Callable()))
	var mo: Array = s.get("melee_owned", [])
	for id in ["bolo", "tsinelas", "kidlat"]:
		var info: Dictionary = GunRules.MELEES.get(id, GunRules.KIDLAT if id == "kidlat" else GunRules.TSINELAS)
		var sub := ("Ipo-ipo (V): %d damage to everything within %.1f m, knocks back" % [int(info.dmg), float(info.range)]) if id == "bolo" else \
			(("Throw (G): %d damage and a stun, %d slippers that come back" % [int(info.dmg), int(info.charges)]) if id == "tsinelas" else \
			("Skill (L): lightning strikes the nearest creature for %d and leaps to %d more, every %d s" % [int(info.dmg), int(info.chain), int(info.cd)]))
		if mo.has(id):
			_body.add_child(_card(CREAM, id, str(info.name), sub, "Owned", -1, Callable()))
		else:
			_body.add_child(_card(CREAM, id, str(info.name), sub, "Buy  ₱%d" % int(info.cost), int(info.cost),
				func() -> void: GameState.request("melee_buy", [id])))
	for g in GunRules.ORDER:
		var owned: bool = s.guns.has(g)
		var lv: int = int(s.guns[g].level) if owned else 0
		var name: String = GunRules.GUNS[g].name + (("  Lv%d" % lv) if owned else "")
		var sub := "DPS %d" % int(GunRules.dps(g, maxi(lv, 1)))
		if not owned and not GunRules.has_blueprint(s, g):
			_body.add_child(_card(CREAM, g, name, "Needs its blueprint (expedition chests)", "", -1, Callable()))
		elif not owned and GunRules.NEEDS.has(g) and not s.guns.has(GunRules.NEEDS[g]):
			_body.add_child(_card(CREAM, g, name, "Full auto, the best gun. Own the %s first" % GunRules.GUNS[GunRules.NEEDS[g]].name, "", -1, Callable()))
		elif not owned:
			var c: int = GunRules.GUNS[g].cost
			_body.add_child(_card(CREAM, g, name, sub, "Buy  ₱%d" % c, c, func() -> void: GameState.request("gun_buy", [g])))
		elif GunRules.upgrade_cost(g, lv) > 0:
			var c2 := GunRules.upgrade_cost(g, lv)
			_body.add_child(_card(CREAM, g, name, sub, "Upgrade  ₱%d" % c2, c2, func() -> void: GameState.request("gun_up", [g])))
		else:
			_body.add_child(_card(CREAM, g, name, sub + "  ·  max level", "", -1, Callable()))


func _garage_cards(s: Dictionary) -> void:
	for vid in VehicleRules.ORDER:
		var v: Dictionary = VehicleRules.VEHICLES[vid]
		var why := VehicleRules.blocker(s, vid)
		if why == "shop":
			_body.add_child(_card(CREAM, "lock", "Bike shop", "Opens after a special memory...", "", -1, Callable()))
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
	var hint := _l("Tonight: night %d  ·  creatures from %s  ·  store %d/%d" % [int(s.day), LaneMap.describe(lanes).to_upper(),
		int(s.store_hp), StoreRules.store_hp_max(s)], 17, DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hint)
	var host: bool = GameState.is_host()
	var go := UiKit.button("Close the store  →  Night %d" % int(s.day) if host else "Waiting for the host...", GOLD, "lg")
	UiKit.add_icon(go, "door")
	go.custom_minimum_size.x = 380
	go.disabled = not host
	go.pressed.connect(func() -> void: GameState.request("continue"))
	h.add_child(go)
	return h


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
