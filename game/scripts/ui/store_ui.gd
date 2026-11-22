class_name StoreUI
extends CanvasLayer
const WaveDirector := preload("res://scripts/wave_director.gd")
## Everything the player reads during the store day: top bar, look prompt, order card, cash register,
## e-wallet phone, utang listahan, toasts, the end-of-day summary with wholesale buying, and the night screen.

signal modal_changed(open: bool)
signal mode_pressed

const CREAM := Color("fff4d6")
const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const GREEN := Color("7ee081")
const RED := Color("ff6b6b")

var my_id := 1
var player: Player
var _night_hud: Label
var _skip: Button
var _shut: Button
var _mode: Button
var _mode_hint: Label
var _hp_label: Label
var combat: CombatHud
var _center: Label
var _top: Label
var _prompt: Label
var _crosshair: Label
var _order: PanelContainer
var _order_text: RichTextLabel
var _toasts: VBoxContainer
var _modal: Control
var _modal_kind := ""
var _given := 0
var _given_stack: Array[int] = []
var _given_label: Label
var _given_tray: Control
var _goal: Label
var _suki_shown := 0
var _summary_shown_for := -1


func _ready() -> void:
	layer = 3
	_top = _label("", 22)
	_top.position = Vector2(24, 16)
	add_child(_top)
	_goal = _label("", 17, Color("c9f2b0"))
	_goal.position = Vector2(24, 48)
	add_child(_goal)
	_crosshair = _label("·", 34)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.position = Vector2(-6, -26)
	add_child(_crosshair)
	_prompt = _label("", 22, GOLD)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.position = Vector2(-200, 30)
	_prompt.custom_minimum_size = Vector2(400, 0)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)
	_order = _panel(Color(PLUM, 0.86))
	_order.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_order.position = Vector2(-380, 16)
	_order.custom_minimum_size = Vector2(360, 0)
	_order_text = RichTextLabel.new()
	_order_text.bbcode_enabled = true
	_order_text.fit_content = true
	_order_text.custom_minimum_size = Vector2(330, 0)
	_order_text.add_theme_font_size_override("normal_font_size", 19)
	_order_text.add_theme_font_size_override("bold_font_size", 21)
	_order.add_child(_order_text)
	add_child(_order)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toasts.position = Vector2(-220, 90)
	_toasts.custom_minimum_size = Vector2(440, 0)
	add_child(_toasts)
	_night_hud = _label("", 24, Color("c9bfff"))
	_night_hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_night_hud.position = Vector2(-380, 80)
	_night_hud.custom_minimum_size = Vector2(760, 0)
	_skip = UiKit.button("Skip build phase  [N]", GOLD, "md")
	_skip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_skip.position = Vector2(-130, 214)
	_skip.custom_minimum_size = Vector2(260, 0)
	_skip.visible = false
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(func() -> void: GameState.request("skip_prep"))
	add_child(_skip)
	_shut = UiKit.button("Shutter  [G]", Color("aeb6bf"), "md")
	_shut.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_shut.position = Vector2(24, -74)
	_shut.custom_minimum_size = Vector2(190, 0)
	_shut.focus_mode = Control.FOCUS_NONE
	_shut.visible = false
	_shut.pressed.connect(func() -> void: GameState.request("shutter"))
	add_child(_shut)
	_mode = UiKit.button("", GOLD, "lg")
	_mode.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mode.position = Vector2(-150, -176)
	_mode.custom_minimum_size = Vector2(300, 0)
	_mode.focus_mode = Control.FOCUS_NONE
	_mode.visible = false
	_mode.pressed.connect(func() -> void: mode_pressed.emit())
	add_child(_mode)
	_mode_hint = _label("", 18, CREAM)
	_mode_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mode_hint.position = Vector2(-300, -226)
	_mode_hint.custom_minimum_size = Vector2(600, 0)
	_mode_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_hint.visible = false
	add_child(_mode_hint)
	_night_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long creature lists wrap instead of running off screen
	add_child(_night_hud)
	combat = CombatHud.new()
	combat.visible = false
	add_child(combat)
	_hp_label = _label("", 24, GREEN)
	_hp_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hp_label.position = Vector2(24, -140)
	add_child(_hp_label)
	_center = _label("", 30, GOLD)
	_center.set_anchors_preset(Control.PRESET_CENTER)
	_center.position = Vector2(-300, 60)
	_center.custom_minimum_size = Vector2(600, 0)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_center)
	GameState.changed.connect(_refresh)
	GameState.event.connect(_on_event)
	visible = false


func _process(_d: float) -> void:
	if not visible:
		return
	var night: bool = GameState.s.phase == "night"
	var exped: bool = GameState.s.phase == "expedition"
	_night_hud.visible = night or exped
	if exped:
		_night_hud.text = "EXPEDITION   Found ₱%d   [F] chests, lots for sale   HOME portal = next day" % int(GameState.s.expedition.coins)
	_hp_label.visible = false  # replaced by the graphic CombatHud
	_shut.visible = GameState.s.phase == "day"
	var down := bool(GameState.s.get("shutter", false))
	_shut.text = "Open shutter  [G]" if down else "Shutter  [G]"
	combat.visible = night and is_instance_valid(player)
	combat.player = player if is_instance_valid(player) else null
	_crosshair.visible = not night and GameState.s.phase in ["day", "summary"]
	_prompt.visible = not night
	_center.text = ""
	if night and is_instance_valid(player):
		var hpv: int = player.hp
		var bars := int(round(hpv / 10.0))
		var st := player._gun_stats()
		var ammo_txt := ("RELOADING..." if player.reload_t > 0.0 else "%d / %d" % [maxi(player.ammo, 0), int(st.mag)])
		var guns := ""
		for i in GunRules.ORDER.size():
			var g: String = GunRules.ORDER[i]
			if GameState.s.guns.has(g):
				guns += ("[%d] %s   " % [i + 1, GunRules.GUNS[g].name]) if g != player.gun else ("[%d] >%s<   " % [i + 1, GunRules.GUNS[g].name])
		var skills := "[V] walis %s   [Shift] dash %s   [H] heal %s" % [_cd(player.melee_cd), _cd(player.dash_cd), _cd(player.heal_cd)]
		_hp_label.text = "HP  %s  %d\n%s   %s   [R] reload\n%s\n%s" % ["■".repeat(bars) + "□".repeat(10 - bars), hpv, GunRules.GUNS[player.gun].name, ammo_txt, guns, skills]
		_hp_label.add_theme_color_override("font_color", GREEN.lerp(RED, 1.0 - hpv / 100.0))
		if player.downed:
			_center.text = "You're down! Wait for your partner (or a few seconds)..."
		elif player.revive_progress > 0.0:
			_center.text = "Reviving partner... %d%%" % int(player.revive_progress * 100)
		elif player._partner_downed_near():
			_center.text = "Hold F to revive your partner!"


func show_store(on: bool) -> void:
	visible = on
	_refresh()


func set_hover(kind: String, pid: String) -> void:
	var s := GameState.s
	var carrying: String = s.carrying.get(str(my_id), "")
	match kind:
		"shelf":
			var n := int(s.shelf.get(pid, 0))
			if carrying == pid:
				_prompt.text = "[Click] Restock %s" % Catalog.info(pid).name
			elif carrying != "":
				_prompt.text = "You're carrying %s — wrong shelf" % Catalog.info(carrying).name
			else:
				_prompt.text = "[Click] Take: %s (%d left)" % [Catalog.info(pid).name, n] if n > 0 else "Out of %s! Grab a box from the bodega" % Catalog.info(pid).name
		"crate":
			if Catalog.info(pid).unlock_day > int(s.day):
				_prompt.text = "%s — available on a later day" % Catalog.info(pid).name
			else:
				_prompt.text = "[Click] Pick up a box of %s (%d units)" % [Catalog.info(pid).name, int(s.bodega.get(pid, 0))]
		"tray":
			_prompt.text = "[Click] Put back the last item" if not s.tray.is_empty() else "Picked items go here"
		"window":
			_prompt.text = "[Click] Hand over the order" if not StoreRules.front(s).is_empty() else "No customer at the window"
		"register":
			_prompt.text = "Cash register"
		"fridge":
			_prompt.text = "[Click] Open the fridge (cold drinks)"
		"lot":
			if BranchRules.list(s).size() >= BranchRules.MAX:
				_prompt.text = "LOT FOR SALE   (you already own %d branches)" % BranchRules.MAX
			else:
				_prompt.text = "[F] Buy this lot and open a branch   ₱%d   (earns ₱%d every morning)" % [BranchRules.lot_price(s), BranchRules.income(1)]
		"branch":
			var b := BranchRules.find(s, pid)
			var c := BranchRules.upgrade_cost(int(b.get("level", 3)))
			_prompt.text = ("%s   [F] Upgrade to level %d  ₱%d  (₱%d/day)" % [b.name, int(b.level) + 1, c, BranchRules.income(int(b.level) + 1)]) if c > 0 else "%s   Fully upgraded   ₱%d/day" % [b.get("name", "Branch"), BranchRules.income(3)]
		"partner":
			_prompt.text = "[Click] Pat your partner's head ♥"
		"pet":
			var info: Dictionary = PetRules.PETS[pid]
			_prompt.text = "[Click] Pet %s   (bond %d/5, petted %d/3 today)" % [info.name, PetRules.bond(s, pid), int(s.pets[pid].today)]
		_:
			_prompt.text = ""


# ------------------------------------------------------------------ refresh

func _refresh() -> void:
	var s := GameState.s
	if s.phase == "menu":
		return
	var stars := "★".repeat(int(s.rep) / 20 + 1) + "☆".repeat(5 - (int(s.rep) / 20 + 1))
	var carrying: String = s.carrying.get(str(my_id), "")
	var when: String = GameState.clock_text() if s.phase in ["day", "summary"] else ("Expedition" if s.phase == "expedition" else ("Dawn" if s.phase == "dawn" else "Night"))
	_top.visible = s.phase != "night"  # the night HUD shows night, money and store
	_top.text = "Day %d   %s   ₱%d   %s   [Esc] Exit%s" % [s.day, when, s.money, stars,
		("\nCarrying: box of " + Catalog.info(carrying).name) if carrying != "" else ""]
	_goal.text = CampaignRules.hud_line(s)
	if s.phase in ["day", "summary"]:
		_goal.position.y = 76 if carrying != "" else 48
	else:
		_goal.position.y = get_viewport().get_visible_rect().size.y - 214  # above the vitals panel
	_goal.visible = s.phase != "memory"
	var c := StoreRules.front(s)
	var store := get_tree().current_scene.get_node_or_null("StoreInterior") if get_tree().current_scene else null
	var ready: bool = not c.is_empty() and (store == null or store.front_ready(int(c.id)) or c.state != "waiting")
	_order.visible = s.phase == "day" and ready
	if not c.is_empty():
		var t := "[b][color=#ffd166]%s[/color][/b]\n" % c.name
		for pid in c.order:
			var want := int(c.order[pid])
			var have := int(s.tray.get(pid, 0))
			var col := "#7ee081" if have == want else ("#ff6b6b" if have > want else "#fff4d6")
			t += "[color=%s]%d× %s  (%d/%d)[/color]\n" % [col, want, Catalog.info(pid).name, have, want]
		for pid in s.tray:
			if not c.order.has(pid):
				t += "[color=#ff6b6b]✗ %d× %s (not in the order)[/color]\n" % [int(s.tray[pid]), Catalog.info(pid).name]
		t += "[b]Total: ₱%d[/b]   " % int(c.total)
		t += {"cash": "Cash", "ewallet": "E-wallet", "utang": "Utang?"}[c.pay]
		if StoreRules.tray_matches(s.tray, c.order) and c.state == "waiting":
			t += "\n[color=#7ee081]Complete! Click the window to hand it over.[/color]"
		_order_text.text = t
	# Payment modal for whoever handed the order over.
	if s.phase == "day" and not c.is_empty() and c.state == "paying" and int(s.cashier) == my_id:
		if _modal_kind != c.pay + str(c.id):
			_open_payment(c)
	elif _modal_kind != "" and not _modal_kind.begins_with("summary") and not _modal_kind.begins_with("night"):
		_close_modal()
	if s.phase == "summary" and _summary_shown_for != int(s.day):
		_summary_shown_for = int(s.day)
		_open_summary()
	elif s.phase == "dawn" and _modal_kind != "dawn":
		_open_dawn()
	elif (s.phase == "day" or s.phase == "night" or s.phase == "expedition") and (_modal_kind.begins_with("summary") or _modal_kind == "dawn"):
		_close_modal()
	if s.phase == "night" and s.night.has("wave"):
		var n: Dictionary = s.night
		var hearts := clampi(int(ceil(int(s.store_hp) * 10.0 / StoreRules.STORE_HP_MAX)), 0, 10)
		_night_hud.text = "Defeated %d    Bounty +₱%d" % [n.kills, n.bounty]  # night, wave, store, money: CombatHud
		var boss_line := ""
		var w := get_tree().current_scene
		var enemies := w.get_node_or_null("Enemies") if w else null
		if enemies:
			for e in enemies.get_children():
				if String(e.get("type")).begins_with("boss") and e.visible and e.health:
					var f := float(e.health.hp) / float(e.health.max_hp)
					var segs := int(round(f * 30.0))
					boss_line = "\n%s   %s" % [FolkloreModels.display_name(e.type).to_upper(), "█".repeat(segs) + "░".repeat(30 - segs)]
					break
		_night_hud.text += boss_line
		var ot := int(n.get("overtime", 0))
		if ot >= 5:
			var left := WaveDirector.OVERTIME_GRACE - ot
			_night_hud.text += ("\nOVERTIME  Clear the last creatures!  Fine in %ds" % int(left)) if left > 0 else ("\nOVERTIME  -₱%d every %ds until they are cleared" % [WaveDirector.OVERTIME_FINE, int(WaveDirector.OVERTIME_EVERY)])
		if int(n.get("prep", 0)) > 0:
			_night_hud.text += "\nBUILD PHASE  %d:%02d   [B] build towers   [N] start now\n%s" % [int(n.prep) / 60, int(n.prep) % 60, n.get("preview", "")]
		_skip.visible = int(n.get("prep", 0)) > 0
		_skip.position.y = maxf(214.0, _night_hud.position.y + _night_hud.size.y + 10.0)  # always under the (wrapping) night text
	elif _modal_kind.begins_with("summary"):
		_update_summary_shop()


func _on_event(name: String, data: Dictionary) -> void:
	_sound_for(name, data)
	var ns: Array = GameState.s.get("log", {}).get("new_suki", [])
	while _suki_shown < ns.size():
		toast("%s is now your suki! Regulars wait longer and tip more." % ns[_suki_shown], ROSE)
		_suki_shown += 1
	match name:
		"arrive":
			toast("Customer!", CREAM)
		"angry":
			toast("A customer got tired of waiting and left... (-reputation)", RED)
		"day_start":
			_suki_shown = 0
			toast("Day %d — The sari-sari store is open!" % data.day, GOLD)
			for pid in GameState.s.log.get("unlocked", []):
				toast("New product: %s! A free box from the supplier." % Catalog.info(pid).name, GREEN)
			for who in GameState.s.log.get("staff_left", []):
				toast("%s left: you could not pay the wage." % StaffRules.STAFF[who].name, RED)
			if int(GameState.s.log.get("branch_income", 0)) > 0:
				toast("Your branches earned ₱%d overnight." % int(GameState.s.log.branch_income), Color("7df9ff"))
			for pid in GameState.s.log.get("pets_new", []):
				var pinfo: Dictionary = PetRules.PETS[pid]
				toast("A new friend! %s the %s moved in. %s" % [pinfo.name, String(pinfo.kind).to_lower(), pinfo.perk], ROSE)
		"closed":
			toast("Closing time. Let's count the day!", GOLD)
		"night_start":
			toast("Night falls... defend the store!", Color("c9bfff"))
		"wave":
			if data.get("horde", false):
				toast("A HORDE is coming! Wave %d of %d" % [data.wave, data.waves], RED)
			else:
				toast("Wave %d of %d — here they come!" % [data.wave, data.waves], Color("c9bfff"))
		"kill":
			if int(data.by) == my_id:
				toast("+₱%d  %s" % [data.coins, FolkloreModels.display_name(data.type)], GOLD)
		"overtime_fine":
			toast("Overtime fine: -₱%d" % int(data.amount), RED)
		"aswang_reveal":
			toast("It was an ASWANG! The store is damaged and your customers ran away.", RED)
		"aswang_left":
			toast("The creepy \"customer\" gave up and left. Good call!", GREEN)
		"boss_down":
			toast("%s defeated!" % FolkloreModels.display_name(data.type), Color("7df9ff"))
		"chapter_done":
			_chapter_banner(int(data.index), str(data.title), int(data.reward))
		"ambush":
			toast("Something is coming through the trees...", RED)
		"prep":
			toast("Build phase! Press B to place towers on the glowing pads.", GOLD)
		"store_fell":
			toast("The store was wrecked! Repairs at dawn...", RED)
		"house_hit":
			toast("%s is under attack!" % data.name, Color("ffb36b"))
		"house_fell":
			toast("%s was wrecked! The neighbors are upset." % data.name, RED)
		"result":
			if int(data.peer) != my_id:
				return
			match data.action:
				"take":
					if data.result == "empty":
						toast("Sold out! Grab a box from the bodega.", RED)
				"handover":
					if data.result == "wrong":
						toast("\"That's not my order!\"", RED)
					elif data.result == "no_customer":
						toast("No customer.", CREAM)
					elif data.result == "shutter":
						toast("The shutter is down. Press G to open it.", CREAM)
					elif data.result == "staff":
						toast("Ate Lorna is already serving this customer.", CREAM)
				"handover":
					if data.result == "exact":
						toast("Exact amount, no change needed. Ka-ching!", GREEN)
				"cash":
					match data.result:
						"short": toast("\"That's not enough change!\" (₱%d short)" % data.diff, RED)
						"over": toast("You gave ₱%d too much change — a loss!" % data.diff, RED)
						"ok": toast("Ka-ching! Correct change." + (" Tip ₱%d" % data.tip if int(data.tip) > 0 else ""), GREEN)
				"ewallet":
					match data.result:
						"ok": toast("Paid! The receipt is legit." + (" Tip ₱%d" % data.tip if int(data.get("tip", 0)) > 0 else ""), GREEN)
						"scammed": toast("Scammed! The receipt was fake. -₱%d" % data.diff, RED)
						"caught": toast("You caught a fake! The scammer ran off. +reputation", GREEN)
						"wrongly_refused": toast("That payment was real... your regular is upset. -reputation", RED)
				"utang":
					if data.result == "listed":
						toast("Written in the listahan. (a loss for today)", GOLD)
					else:
						toast("\"Okay, maybe next time...\"", CREAM)
				"stock":
					if int(data.moved) > 0:
						toast("+%d %s on the shelf" % [data.moved, Catalog.info(data.pid).name], GREEN)
				"buy":
					if not data.result:
						toast("Not enough money!", RED)
				"build":
					if data.result == "ok":
						toast("%s built!" % TowerRules.TOWERS[data.type].name, GREEN)
					elif data.result == "money":
						toast("Not enough money!", RED)
				"upgrade":
					if data.result == "evolved":
						toast("EVOLVED into %s!" % data.name, Color("7df9ff"))
					elif data.result == "ok":
						toast("Upgraded!", GREEN)
					elif data.result == "money":
						toast("Not enough money!", RED)
					elif data.result == "blueprint":
						toast("That evolution needs its blueprint. Find it in expedition chests.", RED)
				"sell":
					toast("Sold for ₱%d" % data.refund, GOLD)
				"hire":
					if data.result == "ok":
						toast("%s joined the store!" % StaffRules.STAFF[data.who].name, GREEN)
					elif data.result == "money":
						toast("Not enough money!", RED)
				"chest":
					if int(data.coins) > 0:
						toast("Treasure! +₱%d" % data.coins, GOLD)
					var drop: Dictionary = data.get("drop", {})
					if drop.get("kind", "") != "":
						var rc: Color = LootRules.COLORS.get(drop.rarity, CREAM)
						toast("%s!  %s" % [String(drop.rarity).to_upper(), LootRules.item_name(drop.id)], rc)
						if drop.kind == "blueprint":
							toast("Unlocked: " + LootRules.BLUEPRINTS[drop.id].unlocks, rc)
				"vehicle_buy":
					match str(data.result):
						"ok": toast("New ride: %s! Press X outside to ride." % VehicleRules.VEHICLES[data.id].name, GREEN)
						"money": toast("Not enough money!", RED)
						"materials": toast("You need more materials (chests).", RED)
						"blueprint": toast("You need its blueprint first (chests).", RED)
				"ride":
					pass
				"buy_lot":
					match str(data.result):
						"ok":
							toast("%s is open! It earns money every morning." % data.name, Color("7df9ff"))
							Snd.play(self, "evolve", null, -4.0)
						"money":
							toast("Not enough money for this lot (₱%d)." % int(data.get("price", 0)), RED)
						"max":
							toast("You already own every branch you can run.", RED)
				"branch_up":
					if data.result == "ok":
						toast("Branch upgraded!", GREEN)
						Snd.play(self, "build", null, -4.0)
					elif data.result == "money":
						toast("Not enough money!", RED)
				"tier_up":
					if data.result == "ok":
						toast("Welcome to %s! Higher prices, more customers." % data.name, Color("7df9ff"))
					elif data.result == "rep":
						toast("Your reputation is not high enough yet.", RED)
				"pet":
					if data.result == "bond_up":
						toast("%s loves you more! Bond %d/5" % [PetRules.PETS[data.pid].name, PetRules.bond(GameState.s, data.pid)], ROSE)
					elif data.result == "happy":
						toast("%s is happy. Come back tomorrow." % PetRules.PETS[data.pid].name, CREAM)


## Feedback sounds for store and night events (UI-level, not positional).
func _sound_for(name: String, data: Dictionary) -> void:
	var sfx := get_tree().root.get_node_or_null("Sfx")
	if sfx == null:
		return
	match name:
		"arrive": sfx.play("bell", null, -6.0)
		"day_start": sfx.play("jingle", null, -4.0)
		"wave": sfx.play("wave", null, -4.0)
		"dawn": sfx.play("dawn", null, -4.0)
		"kill":
			if int(data.by) == my_id:
				sfx.play("coin", null, -12.0)
		"result":
			if int(data.peer) != my_id:
				return
			var r = data.get("result", "")
			match data.action:
				"take": sfx.play("take" if r == "ok" else "error", null, -6.0)
				"return": sfx.play("take", null, -8.0)
				"handover": sfx.play("error" if r == "wrong" else "click", null, -6.0)
				"cash", "ewallet":
					if r == "ok" or r == "over":
						sfx.play("kaching")
					elif r == "caught":
						sfx.play("coin")
					else:
						sfx.play("error")
				"utang": sfx.play("click")
				"pet": sfx.play("coin" if r == "bond_up" else "hover", null, -4.0)
				"stock":
					if int(data.moved) > 0:
						sfx.play("thud", null, -4.0)
				"buy": sfx.play("coin" if r else "error", null, -4.0)
				"build", "upgrade":
					if r == "money":
						sfx.play("error")


func _cd(t: float) -> String:
	return "ready" if t <= 0.0 else "%ds" % int(ceil(t))


## Big centered card when the couple finishes a campaign chapter.
func _chapter_banner(index: int, title: String, reward: int) -> void:
	Snd.play(self, "dawn", null, -2.0)
	var p := UiKit.panel(Color("c9f2b0"), Color(PLUM, 0.95), 22)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var a := _label("CHAPTER %d COMPLETE" % index, 18, Color("c9f2b0"))
	var b := _label(title, 34, GOLD)
	var c := _label("+₱%d" % reward, 22, CREAM)
	for l in [a, b, c]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var nxt := CampaignRules.current(GameState.s)
	if nxt < CampaignRules.CHAPTERS.size():
		var n := _label("Next: " + CampaignRules.goal_text(CampaignRules.CHAPTERS[nxt]), 16, CREAM.darkened(0.15))
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
	p.custom_minimum_size = Vector2(460, 0)
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.position = Vector2(-230, 180)
	add_child(p)
	p.pivot_offset = Vector2(230, 60)
	p.scale = Vector2(0.6, 0.6)
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func toast(text: String, color: Color) -> void:
	var l := _label(text, 22, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toasts.add_child(l)
	if _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ payment modals

func _open_payment(c: Dictionary) -> void:
	_close_modal()
	_modal_kind = c.pay + str(c.id)
	match c.pay:
		"cash": _modal = _cash_panel(c)
		"ewallet": _modal = _ewallet_panel(c)
		"utang": _modal = _utang_panel(c)
	add_child(_modal)
	modal_changed.emit(true)


## Night mode switch: build mode (pointer, click glowing pads) or fight mode (crosshair, shoot).
func show_mode(build: bool, night: bool) -> void:
	combat.build = build
	_mode.visible = night
	_mode_hint.visible = false  # the hotbar shows the build hint
	if build:
		_mode.text = "Fight mode  [B]"
		UiKit.paint(_mode, Color("ff8a8a"), 20)
		_mode_hint.text = "BUILD MODE: click a glowing pad to place a tower, click a tower to upgrade it"
	else:
		_mode.text = "Build mode  [B]"
		UiKit.paint(_mode, GOLD, 20)


func has_modal() -> bool:
	return _modal_kind != ""


func _close_modal() -> void:
	if _modal:
		_modal.queue_free()
		_modal = null
	if _modal_kind != "":
		_modal_kind = ""
		modal_changed.emit(false)


func _cash_panel(c: Dictionary) -> Control:
	_given = 0
	_given_stack.clear()
	# Full-width register: the deal on top, the drawer and the counter in the middle, the calculator right.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	center.add_child(root)
	var p := _panel(PLUM)
	p.custom_minimum_size = Vector2(800, 0)
	root.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	p.add_child(col)
	var head := HBoxContainer.new()
	head.add_child(_label("CASH REGISTER", 30, GOLD))
	var who := _label(c.name, 22, CREAM.darkened(0.15))
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(who)
	col.add_child(head)
	# The deal: three tiles. Only "your change" is live; the change due is for you to work out.
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 12)
	tiles.add_child(_tile("TOTAL", "₱%d" % c.total, CREAM, null))
	var paid := HBoxContainer.new()
	paid.add_theme_constant_override("separation", 6)
	for v in Peso.breakdown(int(c.paid)):
		var pc := Peso.button(v, 0.62)
		pc.disabled = true
		paid.add_child(pc)
	tiles.add_child(_tile("THEY PAID", "₱%d" % c.paid, CREAM, paid))
	_given_label = Label.new()
	var change_tile := _tile("YOUR CHANGE", "₱0", GREEN, null, true)
	tiles.add_child(change_tile)
	col.add_child(tiles)
	# The drawer: coins on top, bills below, bigger and easy to hit.
	var drawer := PanelContainer.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color("3a2a1e")
	ds.set_corner_radius_all(12)
	ds.border_color = Ornate.LINE
	ds.set_border_width_all(2)
	ds.set_content_margin_all(14)
	drawer.add_theme_stylebox_override("panel", ds)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	drawer.add_child(rows)
	rows.add_child(_label("DRAWER  ·  click to count out the change", 15, CREAM.darkened(0.3), false))
	for want_coin in [true, false]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for u in StoreRules.CHANGE_UNITS:
			if Peso.is_coin(u) != want_coin:
				continue
			var b := Peso.button(u, 1.15)
			b.pressed.connect(func() -> void: _add_piece(u))
			row.add_child(b)
		rows.add_child(row)
	col.add_child(drawer)
	# The counter: pieces you have counted so far drop onto it.
	var counter := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("c9a27a")
	cs.set_corner_radius_all(10)
	cs.set_content_margin_all(8)
	counter.add_theme_stylebox_override("panel", cs)
	_given_tray = Control.new()
	_given_tray.custom_minimum_size = Vector2(760, 70)
	_given_tray.draw.connect(func() -> void:
		var x := 6.0
		if _given_stack.is_empty():
			_given_tray.draw_string(_given_tray.get_theme_default_font(), Vector2(10, 42), "Counter: nothing yet",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("6b4a2f"))
		for v in _given_stack:
			var sz := Peso.size_of(v, 0.8)
			Peso.draw(_given_tray, v, Rect2(Vector2(x, (70 - sz.y) * 0.5), sz))
			x += sz.x * (0.6 if Peso.is_coin(v) else 0.45)
			if x > 720:
				break)
	counter.add_child(_given_tray)
	col.add_child(counter)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 12)
	var undo := UiKit.button("Undo", Color("cfc4b5"), "md")
	undo.pressed.connect(func() -> void:
		if not _given_stack.is_empty():
			_given -= _given_stack.pop_back()
			_refresh_given())
	act.add_child(undo)
	var clear := UiKit.button("Clear", Color("cfc4b5"), "md")
	clear.pressed.connect(func() -> void:
		_given = 0
		_given_stack.clear()
		_refresh_given())
	act.add_child(clear)
	var give := UiKit.button("Give change", GOLD, "lg")
	give.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	give.pressed.connect(func() -> void: GameState.request("cash", [_given]))
	act.add_child(give)
	col.add_child(act)
	# Optional help: a calculator (click or type).
	var calc := Calculator.new()
	calc.count_out.connect(func(amount: int) -> void:
		_given = 0
		_given_stack.clear()
		for v in Peso.breakdown(amount):
			if v in StoreRules.CHANGE_UNITS:
				_given += v
				_given_stack.append(v)
		Snd.play(self, "coin", null, -6.0)
		_refresh_given())
	calc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	root.add_child(calc)
	# Pop in: fade and grow from 94% (centered by the CenterContainer).
	root.modulate.a = 0.0
	root.scale = Vector2(0.94, 0.94)
	root.resized.connect(func() -> void: root.pivot_offset = root.size * 0.5)
	root.ready.connect(func() -> void:
		var tw := root.create_tween().set_parallel(true)
		tw.tween_property(root, "modulate:a", 1.0, 0.2)
		tw.tween_property(root, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return center


## A labelled number tile for the register. `live` tiles hold _given_label (your change).
func _tile(title: String, value: String, color: Color, extra: Control, live := false) -> Control:
	var t := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = PLUM.darkened(0.3)
	ts.set_corner_radius_all(12)
	ts.set_content_margin_all(12)
	if live:
		ts.border_color = Color(GREEN, 0.7)
		ts.set_border_width_all(2)
	t.add_theme_stylebox_override("panel", ts)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	t.add_child(v)
	v.add_child(_label(title, 14, CREAM.darkened(0.35), false))
	var big := _given_label if live else Label.new()
	big.text = value
	big.add_theme_font_size_override("font_size", 40)
	big.add_theme_color_override("font_color", color)
	big.pivot_offset = Vector2(0, 24)
	v.add_child(big)
	if extra:
		v.add_child(extra)
	return t


func _add_piece(u: int) -> void:
	_given += u
	_given_stack.append(u)
	Snd.play(self, "coin" if Peso.is_coin(u) else "click", null, -8.0)
	_refresh_given()


func _refresh_given() -> void:
	_given_label.text = "₱%d" % _given
	_given_label.scale = Vector2(1.18, 1.18)
	_given_label.create_tween().tween_property(_given_label, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK)
	_given_tray.queue_redraw()


func _ewallet_panel(c: Dictionary) -> Control:
	var r: Dictionary = c.receipt
	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_CENTER)
	root.position = Vector2(-430, -300)
	root.add_theme_constant_override("separation", 24)
	# Left: what the store expects.
	var info := _panel(Color(PLUM, 0.95))
	info.custom_minimum_size = Vector2(380, 0)
	var ic := VBoxContainer.new()
	ic.add_theme_constant_override("separation", 10)
	info.add_child(ic)
	ic.add_child(_label("E-wallet payment", 26, GOLD))
	ic.add_child(_label("%s: \"Here's my payment!\"" % c.name, 20))
	ic.add_child(_label("The receipt should show:", 18, CREAM.darkened(0.2)))
	ic.add_child(_label("• Amount: ₱%d.00" % c.total, 20))
	ic.add_child(_label("• To: %s" % Receipts.STORE_NAME, 20))
	ic.add_child(_label("• Number: %s" % Receipts.STORE_NUMBER, 20))
	ic.add_child(_label("• Date: %s (today)" % Receipts._date_str(GameState.s.date.y, GameState.s.date.m, GameState.s.date.d), 20))
	ic.add_child(_label("• Ref No: 13 digits", 20))
	var acc := _button("Accept ✓", GREEN)
	acc.pressed.connect(func() -> void: GameState.request("ewallet", [true]))
	ic.add_child(acc)
	var rej := _button("It's fake! ✗", RED)
	rej.pressed.connect(func() -> void: GameState.request("ewallet", [false]))
	ic.add_child(rej)
	root.add_child(info)
	# Right: the phone screenshot.
	var phone := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color("111318")
	ps.set_corner_radius_all(36)
	ps.set_content_margin_all(14)
	phone.add_theme_stylebox_override("panel", ps)
	phone.custom_minimum_size = Vector2(330, 600)
	if not Receipts.is_legit(r, int(c.total), GameState.s.date):
		# A fake: a hand-drawn "screenshot" (ScribbleReceipt) inside the phone. Its data still shows.
		phone.add_child(ScribbleReceipt.new(r))
		root.add_child(phone)
		return root
	var screen := PanelContainer.new()
	var ss := StyleBoxFlat.new()
	ss.bg_color = Color("f6f7fb")
	ss.set_corner_radius_all(24)
	ss.set_content_margin_all(0)
	screen.add_theme_stylebox_override("panel", ss)
	phone.add_child(screen)
	var sc := VBoxContainer.new()
	sc.add_theme_constant_override("separation", 6)
	screen.add_child(sc)
	var brand_col := Color("1a6fe0") if r.wallet == "GPera" else Color("0fa968")
	if not r.logo_ok:
		brand_col = brand_col.lerp(Color("8a3fd1"), 0.45)
	var header := PanelContainer.new()
	var hs := StyleBoxFlat.new()
	hs.bg_color = brand_col
	hs.corner_radius_top_left = 24
	hs.corner_radius_top_right = 24
	hs.set_content_margin_all(16)
	header.add_theme_stylebox_override("panel", hs)
	var hl := _label(r.wallet, 30, Color.WHITE)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(hl)
	sc.add_child(header)
	var dark := Color("1f2430")
	var soft := Color("6b7280")
	for line in [["Sent via " + r.wallet, 16, soft]]:
		var l := _label(line[0], line[1], line[2], false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sc.add_child(l)
	var amt := _label("₱ %d.00" % r.amount, 44 if r.font_ok else 40, dark if r.font_ok else Color("2b2b2b"), false)
	amt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not r.font_ok:
		amt.add_theme_constant_override("outline_size", 2)
		amt.add_theme_color_override("font_outline_color", Color("2b2b2b"))
		amt.position.x += 3
	sc.add_child(amt)
	for row in [["To", r.recipient_name], ["Number", r.recipient_number], ["From", r.sender],
			["Ref No.", r.ref], ["Date", r.date + "  " + r.time]]:
		var h := HBoxContainer.new()
		var k := _label("   " + row[0], 15, soft, false)
		k.custom_minimum_size = Vector2(100, 0)
		h.add_child(k)
		h.add_child(_label(row[1], 15, dark, false))
		sc.add_child(h)
	var ok := _label("✔ Transaction successful", 15, brand_col, false)
	ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sc.add_child(ok)
	root.add_child(phone)
	return root


func _utang_panel(c: Dictionary) -> Control:
	var p := _panel(Color(PLUM, 0.95))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-300, -200)
	p.custom_minimum_size = Vector2(600, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	p.add_child(col)
	col.add_child(_label("LISTAHAN (credit book)", 28, GOLD))
	col.add_child(_label("%s: \"Can I pay you Friday? Please write it in the listahan...\"" % c.name, 20))
	col.add_child(_label("Amount: ₱%d   (counts as a loss today if written down)" % c.total, 20, CREAM.darkened(0.15)))
	var owed := 0
	for e in GameState.s.listahan:
		owed += int(e.amount)
	col.add_child(_label("Already owed: %d people, ₱%d" % [GameState.s.listahan.size(), owed], 18, CREAM.darkened(0.3)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var yes := _button("Write it down", GOLD)
	yes.pressed.connect(func() -> void: GameState.request("utang", [true]))
	row.add_child(yes)
	var no := _button("Sorry, no credit", Color("cfc4b5"))
	no.pressed.connect(func() -> void: GameState.request("utang", [false]))
	row.add_child(no)
	col.add_child(row)
	return p


# ------------------------------------------------------------------ summary & night

var _shop_box: VBoxContainer
var _armory_box: VBoxContainer
var _money_label: Label


func _open_summary() -> void:
	_close_modal()
	_modal_kind = "summary"
	var s := GameState.s
	var lg: Dictionary = s.log
	var p := _panel(Color(PLUM, 0.96))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-470, -400)
	p.custom_minimum_size = Vector2(940, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	p.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size = Vector2(420, 0)
	h.add_child(left)
	left.add_child(_label("Day %d — Results" % s.day, 30, GOLD))
	var lines := [
		["Sales", int(lg.sales), GREEN], ["Tip", int(lg.tips), GREEN],
		["Extra change given", -int(lg.lost_change), RED], ["Fake receipts", -int(lg.lost_fake), RED],
		["Utang (listahan)", -int(lg.utang), GOLD],
	]
	var delay := 0.0
	for ln in lines:
		var l := _label("%s:  %s₱%d" % [ln[0], "+" if ln[1] >= 0 else "-", absi(ln[1])], 22, ln[2])
		l.modulate.a = 0.0
		left.add_child(l)
		l.create_tween().tween_property(l, "modulate:a", 1.0, 0.3).set_delay(delay)
		delay += 0.35
	var net := int(lg.sales) + int(lg.tips) - int(lg.lost_change)
	var nl := _label("Today's earnings:  ₱%d" % net, 28, CREAM)
	nl.modulate.a = 0.0
	left.add_child(nl)
	nl.create_tween().tween_property(nl, "modulate:a", 1.0, 0.4).set_delay(delay)
	var rep_d := int(s.rep) - int(lg.rep_start)
	left.add_child(_label("Served: %d   Left angry: %d   Fakes caught: %d" % [lg.served, lg.angry, lg.caught], 18, CREAM.darkened(0.2)))
	left.add_child(_label("Reputation: %d (%s%d)" % [s.rep, "+" if rep_d >= 0 else "", rep_d], 18, GREEN if rep_d >= 0 else RED))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.custom_minimum_size = Vector2(420, 0)
	h.add_child(right)
	var cur := StoreTiers.tier(s)
	var nt := StoreTiers.next_tier(s)
	right.add_child(_label("Your store: %s" % cur.name, 22, GOLD))
	if not nt.is_empty():
		var ok: bool = int(s.rep) >= int(nt.rep) and int(s.money) >= int(nt.cost)
		var ub := _button("Upgrade to %s  ₱%d  (rep %d)" % [nt.name, nt.cost, nt.rep], Color("7df9ff") if ok else Color("8a8f99"))
		ub.disabled = not ok
		ub.pressed.connect(func() -> void: GameState.request("tier_up"))
		right.add_child(ub)
	right.add_child(_label("Restock from supplier (bodega)", 22, GOLD))
	_money_label = _label("", 22, CREAM)
	right.add_child(_money_label)
	_shop_box = VBoxContainer.new()
	right.add_child(_shop_box)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	left.add_child(gap)
	left.add_child(_label("Staff", 22, GOLD))
	for who in StaffRules.ORDER:
		var info: Dictionary = StaffRules.STAFF[who]
		var hired: bool = s.get("staff", {}).get(who, false)
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 10)
		var sl := _label("%s, %s  (₱%d/day)" % [info.name, info.role, info.wage], 16, CREAM if hired else Color("c9bfa8"))
		sl.custom_minimum_size = Vector2(270, 0)
		srow.add_child(sl)
		var hb := _button("Hired" if hired else "Hire ₱%d" % info.hire, Color("cfc4b5") if hired else Color("f2c14e"))
		hb.disabled = hired
		hb.custom_minimum_size = Vector2(130, 36)
		hb.add_theme_font_size_override("font_size", 15)
		hb.pressed.connect(func() -> void: GameState.request("hire", [who]))
		srow.add_child(hb)
		left.add_child(srow)
	left.add_child(_label("Armory (guns, shared)", 22, GOLD))
	_armory_box = VBoxContainer.new()
	left.add_child(_armory_box)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(push)
	var go := _button("Close the store → Night" if GameState.is_host() else "Waiting for host...", GOLD)
	go.disabled = not GameState.is_host()
	go.pressed.connect(func() -> void: GameState.request("continue"))
	right.add_child(go)
	_modal = p
	add_child(p)
	_update_summary_shop()
	modal_changed.emit(true)


func _update_summary_shop() -> void:
	if _shop_box == null or not is_instance_valid(_shop_box):
		return
	var s := GameState.s
	_money_label.text = "Money: ₱%d" % s.money
	for c in _shop_box.get_children():
		c.queue_free()
	for pid in Catalog.ORDER:
		if Catalog.info(pid).unlock_day > int(s.day) + 1:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var cost: int = Catalog.info(pid).cost * Catalog.CRATE_UNITS
		var l := _label("%s  (bodega %d)" % [Catalog.info(pid).name, int(s.bodega.get(pid, 0))], 18,
			CREAM if Catalog.info(pid).unlock_day <= int(s.day) else GOLD)
		l.custom_minimum_size = Vector2(250, 0)
		row.add_child(l)
		var b := _button("+1 box ₱%d" % cost, Color("a8d5a2"))
		b.custom_minimum_size = Vector2(150, 40)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(func() -> void: GameState.request("buy", [pid, 1]))
		row.add_child(b)
		_shop_box.add_child(row)
	# Garage: the bike shop opens after the bike-lesson memory.
	var gl := _label("Garage", 18, GOLD)
	_shop_box.add_child(gl)
	for vid in VehicleRules.ORDER:
		var v: Dictionary = VehicleRules.VEHICLES[vid]
		var why := VehicleRules.blocker(s, vid)
		if why == "shop":
			_shop_box.add_child(_label("Bike shop opens after a special memory...", 15, CREAM.darkened(0.3)))
			break
		var vrow := HBoxContainer.new()
		vrow.add_theme_constant_override("separation", 10)
		var mats := ""
		for m in v.mats:
			mats += "  %d %s" % [v.mats[m], LootRules.item_name(m)]
		var vl := _label("%s  x%.2f speed%s" % [v.name, v.speed, mats], 15, CREAM if why != "blueprint" else CREAM.darkened(0.35))
		vl.custom_minimum_size = Vector2(250, 0)
		vrow.add_child(vl)
		var vb: Button
		match why:
			"owned":
				vb = _button("Owned", Color("cfc4b5"))
				vb.disabled = true
			"blueprint":
				vb = _button("Needs blueprint", Color("5a4f63"))
				vb.disabled = true
			_:
				vb = _button("Buy ₱%d" % v.cost, Color("9fd8ff"))
				vb.disabled = why != ""
				vb.pressed.connect(func() -> void: GameState.request("vehicle_buy", [vid]))
		vb.custom_minimum_size = Vector2(150, 34)
		vb.add_theme_font_size_override("font_size", 14)
		vrow.add_child(vb)
		_shop_box.add_child(vrow)
	if _armory_box and is_instance_valid(_armory_box):
		for c in _armory_box.get_children():
			c.queue_free()
		var at := int(s.get("armor", 0))
		var arow := HBoxContainer.new()
		arow.add_theme_constant_override("separation", 10)
		var al := _label("Armor: %s (-%d%% dmg)" % [GunRules.ARMOR[at].name, int(GunRules.ARMOR[at].reduce * 100)], 17, CREAM)
		al.custom_minimum_size = Vector2(250, 0)
		arow.add_child(al)
		if at < GunRules.ARMOR.size() - 1:
			var ab := _button("%s ₱%d" % [GunRules.ARMOR[at + 1].name, GunRules.ARMOR[at + 1].cost], Color("c5b8f2"))
			ab.custom_minimum_size = Vector2(150, 38)
			ab.add_theme_font_size_override("font_size", 14)
			ab.pressed.connect(func() -> void: GameState.request("armor_up"))
			arow.add_child(ab)
		_armory_box.add_child(arow)
		for g in GunRules.ORDER:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var owned: bool = s.guns.has(g)
			var lv: int = int(s.guns[g].level) if owned else 0
			var l := _label("%s%s  DPS %d" % [GunRules.GUNS[g].name, ("  Lv%d" % lv) if owned else "", int(GunRules.dps(g, maxi(lv, 1)))], 17, CREAM if owned else GOLD)
			l.custom_minimum_size = Vector2(250, 0)
			row.add_child(l)
			var b: Button
			if not owned and g == "rifle" and not LootRules.has_bp(s, "bp_rifle"):
				b = _button("Needs blueprint", Color("5a4f63"))
				b.disabled = true
			elif not owned:
				b = _button("Buy ₱%d" % GunRules.GUNS[g].cost, Color("e9d8a6"))
				b.pressed.connect(func() -> void: GameState.request("gun_buy", [g]))
			elif GunRules.upgrade_cost(g, lv) > 0:
				b = _button("Upgrade ₱%d" % GunRules.upgrade_cost(g, lv), Color("a8d5a2"))
				b.pressed.connect(func() -> void: GameState.request("gun_up", [g]))
			else:
				b = _button("Max", Color("cfc4b5"))
				b.disabled = true
			b.custom_minimum_size = Vector2(150, 38)
			b.add_theme_font_size_override("font_size", 16)
			row.add_child(b)
			_armory_box.add_child(row)


func _open_dawn() -> void:
	_close_modal()
	_modal_kind = "dawn"
	var s := GameState.s
	var n: Dictionary = s.night
	var p := _panel(Color("1b1530", 0.95))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-380, -240)
	p.custom_minimum_size = Vector2(760, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	p.add_child(col)
	col.add_child(_label("Dawn! " + ("The store was wrecked..." if n.get("destroyed", false) else "The store survived!"), 32, GOLD))
	var line := ""
	for t in ["runner", "walker", "brute", "boss"]:
		if int(n.by_type.get(t, 0)) > 0:
			line += "%s ×%d   " % [FolkloreModels.display_name(t), n.by_type[t]]
	col.add_child(_label("Defeated: %d   %s" % [n.kills, line], 20))
	col.add_child(_label("Bounty: +₱%d" % n.bounty, 24, GREEN))
	col.add_child(_label("Store repairs: -₱%d" % n.repair, 24, RED if int(n.repair) > 0 else CREAM))
	if int(n.get("house_damage", 0)) > 0:
		var lost := int(n.get("houses_lost", 0))
		col.add_child(_label("Neighbors' houses patched up: -₱%d%s" % [int(n.get("house_repair", 0)),
			("   (%d wrecked, reputation down)" % lost) if lost > 0 else ""], 20, RED if lost > 0 else Color("ffb36b")))
	col.add_child(_label("Money now: ₱%d" % s.money, 22))
	var ex := _button("Enter the portal (expedition)" if GameState.is_host() else "Waiting for host...", Color("ff9ad5"))
	ex.disabled = not GameState.is_host()
	ex.pressed.connect(func() -> void: GameState.request("expedition"))
	col.add_child(ex)
	var go := _button("Open the store" if GameState.is_host() else "Waiting for host...", GOLD)
	go.disabled = not GameState.is_host()
	go.pressed.connect(func() -> void: GameState.request("continue"))
	col.add_child(go)
	_modal = p
	add_child(p)
	modal_changed.emit(true)


func _open_night() -> void:
	_close_modal()
	_modal_kind = "night"
	var p := _panel(Color("0d0b1a", 0.92))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-360, -150)
	p.custom_minimum_size = Vector2(720, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	p.add_child(col)
	col.add_child(_label("Night %d" % GameState.s.day, 34, Color("b9a7ff")))
	col.add_child(_label("The barangay is quiet... for now.", 20))
	var go := _button("Greet the morning" if GameState.is_host() else "Waiting for host...", GOLD)
	go.disabled = not GameState.is_host()
	go.pressed.connect(func() -> void: GameState.request("continue"))
	col.add_child(go)
	_modal = p
	add_child(p)
	modal_changed.emit(true)


# ------------------------------------------------------------------ widgets

func _label(text: String, size: int, color := CREAM, outline := true) -> Label:
	return UiKit.label(text, size, color, outline)


func _panel(bg: Color) -> PanelContainer:
	return UiKit.panel(GOLD, bg, 22)


func _button(text: String, color: Color) -> Button:
	return UiKit.button(text, color, "md")