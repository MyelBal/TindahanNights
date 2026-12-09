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
## The night line (build timer, a boss's name and health) below the screen's top, outside a phone fight.
const NIGHT_LINE_Y := 84.0

var my_id := 1
var player: Player
var _money_seen := -1   # the wallet at the last _refresh: a rise floats up as "+₱N"
var _night_hud: Label
var _night_sub: Label   # the small dim "what is coming" line under it (build phase)
var _skip: Button
var _speed: Button
## Phones: two small chips under the wave timer (CombatHud), in reach without opening the "more" drawer.
var _wave_speed: Button   # "▶▶ 1x": the game speed now; a tap switches 1x / 2x
var _wave_skip: Button    # "Skip wave +₱N": call the next wave early (when it can be called)
var _loadout: Button
var _view: Button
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
## The walk-in shop whose door I stand at (ShopRules index, -1 = none), set by the world each frame: the prompt
## line shows it whenever nothing else is hovered.
var shop_near := -1
var _door_prompt := false   # the centre prompt is a town shop's "Enter"
const CUSTOMER_CALL := "Customer!"
var _given := 0
var _given_stack: Array[int] = []
var _given_label: Label
var _given_tray: Control
var _goal: Label
var _suki_shown := 0
var _summary_shown_for := -1


func _ready() -> void:
	layer = 3
	modal_changed.connect(func(_open: bool) -> void: _refresh())   # the top lines hide under a full-screen panel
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
	# A dark pill that hugs the words, centred: bare gold text could not be read over a house sign.
	_prompt.offset_top = 30
	_prompt.offset_bottom = 30
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.07, 0.05, 0.09, 0.72)
	pill.set_corner_radius_all(16)
	pill.content_margin_left = 16
	pill.content_margin_right = 16
	pill.content_margin_top = 4
	pill.content_margin_bottom = 6
	_prompt.add_theme_stylebox_override("normal", pill)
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
	# Night, top center: one short line (the build timer, or a boss's name and health), then a small dim
	# line for what is coming. The rest lives in the bars, buttons and hints already on screen.
	_night_hud = _label("", 20, Color("d9d2ff"))
	_night_hud.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_night_hud.position = Vector2(-380, NIGHT_LINE_Y)
	_night_hud.custom_minimum_size = Vector2(760, 0)
	# Outlined: the world's red INCOMING labels and the store sign pass behind it, and the dim bare text
	# got lost in them.
	_night_sub = _label("", 15, Color(CREAM, 0.78))
	_night_sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_night_sub.position = Vector2(-380, 112)
	_night_sub.custom_minimum_size = Vector2(760, 0)
	_night_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # a big night's list wraps instead of running off center
	_skip = UiKit.button("Skip build phase  [N]", GOLD, "sm")
	_skip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_skip.position = Vector2(-130, 214)
	_skip.custom_minimum_size = Vector2(260, 0)
	_skip.visible = false
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.pressed.connect(func() -> void: GameState.request("skip_prep"))
	add_child(_skip)
	_speed = UiKit.button("Speed 2x  [J]", Color("8fd3ff"), "md")
	_speed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_speed.position = Vector2(-230, 96)
	_speed.custom_minimum_size = Vector2(200, 0)
	_speed.visible = false
	_speed.focus_mode = Control.FOCUS_NONE
	_speed.pressed.connect(func() -> void: GameState.request("speed", [int(GameState.s.get("night", {}).get("speed", 1))]))
	add_child(_speed)
	_wave_speed = _chip("▶▶  1x", Color("8fd3ff"))
	_wave_speed.pressed.connect(func() -> void: GameState.request("speed", [int(GameState.s.get("night", {}).get("speed", 1))]))
	_wave_skip = _chip("Skip wave", GOLD)
	_wave_skip.pressed.connect(func() -> void: GameState.request("skip_prep"))   # in the fight: calls the next wave
	_view = UiKit.button("First person  [T]", Color("c9f2b0"), "md")
	_view.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_view.position = Vector2(-230, 150)
	_view.custom_minimum_size = Vector2(200, 0)
	_view.visible = false
	_view.focus_mode = Control.FOCUS_NONE
	_view.pressed.connect(func() -> void:
		var w := get_tree().current_scene
		if w and w.has_method("toggle_view"):
			w.toggle_view())
	add_child(_view)
	# The bag (InventoryPanel): what the expeditions gave; the Armory opens from inside it (user: "that
	# inventory should hold the button for armory so remove it from main screen"). O still opens the Armory.
	_loadout = UiKit.button("Inventory  [I]", GOLD, "md")
	_loadout.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_loadout.position = Vector2(-230, 204)
	_loadout.custom_minimum_size = Vector2(200, 0)
	_loadout.visible = false
	_loadout.focus_mode = Control.FOCUS_NONE
	_loadout.pressed.connect(func() -> void: open_inventory())
	add_child(_loadout)
	_shut = UiKit.button("Shutter  [G]", Color("aeb6bf"), "md")
	_shut.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_shut.position = Vector2(24, -74)
	_shut.custom_minimum_size = Vector2(190, 0)
	_shut.focus_mode = Control.FOCUS_NONE
	_shut.visible = false
	_shut.pressed.connect(request_shutter)
	add_child(_shut)
	_mode = UiKit.button("Build mode  [B]", GOLD, "lg")   # fight mode first: a player joining at night never pressed B
	_mode.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mode.position = Vector2(-150, -176 - CombatHud.BOTTOM_LIFT)   # over the hotbar and the vitals notch
	_mode.custom_minimum_size = Vector2(300, 0)
	_mode.focus_mode = Control.FOCUS_NONE
	_mode.visible = false
	_mode.pressed.connect(func() -> void: mode_pressed.emit())
	add_child(_mode)
	_mode_hint = _label("", 18, CREAM)
	_mode_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mode_hint.position = Vector2(-300, -226 - CombatHud.BOTTOM_LIFT)
	_mode_hint.custom_minimum_size = Vector2(600, 0)
	_mode_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_hint.visible = false
	add_child(_mode_hint)
	_night_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_night_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long creature lists wrap instead of running off screen
	add_child(_night_hud)
	add_child(_night_sub)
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
	# Night counters (countdowns, kills, store hp) arrive in soft snapshots (at most 10 a second): this HUD reads
	# them, so it refreshes on both. Panels that rebuild themselves listen to `changed` only.
	GameState.changed_soft.connect(_refresh)
	GameState.event.connect(_on_event)
	visible = false


func _process(_d: float) -> void:
	if not visible:
		return
	var night: bool = GameState.s.phase == "night"
	var exped: bool = GameState.s.phase == "expedition"
	_night_hud.visible = night  # the forest has its own top bar in CombatHud
	_night_sub.visible = night and _night_sub.visible
	_hp_label.visible = false  # replaced by the graphic CombatHud
	var own := WindowLines.own_window(GameState.s, Net.my_id())
	_shut.visible = GameState.s.phase == "day" and own >= 0   # helping at the host's window: not my shutter
	var my_shut := own >= 0 and WindowLines.is_shut(GameState.s, own)
	if _shut_pending and (my_shut != _shut_seen or Time.get_ticks_msec() > _shut_sent_ms + SHUT_TIMEOUT_MS):
		_shut_pending = false   # the host answered (or the request was lost: the button works again)
	_shut.disabled = _shut_pending
	var shut_text := "Open shutter  [G]" if my_shut else "Shutter  [G]"
	if _shut.text != shut_text:
		_shut.text = shut_text
	combat.visible = (night or exped) and is_instance_valid(player)
	combat.expedition = exped
	combat.player = player if is_instance_valid(player) else null
	_crosshair.visible = not night and GameState.s.phase in ["day", "summary"] and not bool(get_tree().current_scene.get("_in_memory")) \
		and not (Game.store_click and not Touch.active)   # point and click: the mouse is the pointer
	# A phone at a shop's door: the USE button already says Enter, and the prompt sat on the house sign.
	var enter_button := _door_prompt and _touch() != null and ShopRules.is_open(str(GameState.s.phase))
	_prompt.visible = not night and _prompt.text != "" and not enter_button
	var subs := get_node_or_null("Subtitles") as Subtitles
	if subs != null and is_instance_valid(player):   # a customer's words stay by the store, not across town
		subs.visible = Subtitles.heard_at(player.global_position, StoreRoof.deck(int(GameState.s.get("store_tier", 1))).rect)
	if full_screen_open():   # the arrival call would draw over the armory (toasts sit above every panel)
		for c in _toasts.get_children():
			if (c as Label).text == CUSTOMER_CALL:
				c.queue_free()
	# (The old text block of the hidden HP label, its gun list and its per-frame color override, is gone: the
	# graphic CombatHud replaced it and it was never shown, but it was rebuilt every frame of every night.)
	var center := ""
	if night and is_instance_valid(player):
		if player.downed:
			center = DownLine.text(player.solo_revive_in())
		elif player.revive_progress > 0.0:
			center = "Reviving partner... %d%%" % int(player.revive_progress * 100)
		elif player._partner_downed_near():
			center = "Hold F to revive your partner!"
	if _center.text != center:
		_center.text = center
	_touch_fit()


## Phones, the fight: the speed chip ("▶▶ 2x", the speed now) and, when the next wave can be called early, the
## skip chip, beside the wave timer (user 2026-12-03: both were two taps deep in the "more" drawer).
func _place_wave_chips(n: Dictionary) -> void:
	var fight: bool = GameState.s.phase == "night" and n.has("wave") and int(n.get("prep", 0)) <= 0 and combat.visible and _modal_kind == ""
	_wave_speed.visible = fight
	_wave_skip.visible = fight and bool(n.get("next", false))
	if not fight:
		return
	var speed_text := "▶▶  %dx" % (2 if int(n.get("speed", 1)) == 2 else 1)
	if _wave_speed.text != speed_text:
		_wave_speed.text = speed_text
	var skip_text := "Skip wave  +₱%d" % WaveDirector.call_bonus(float(n.get("next_in", 0)))
	if _wave_skip.text != skip_text:
		_wave_skip.text = skip_text
	# On the wave timer's own row, right of it (user 2026-12-03: one line saves room), tops level: centred, a
	# fingertip-high chip ran into the store's hearts above.
	var tr: Rect2 = combat._top_rects().timer
	var at := Vector2(tr.end.x + 8.0, tr.position.y)
	_wave_speed.global_position = at
	_wave_skip.global_position = at + Vector2(_wave_speed.size.x + 8.0, 0.0)


## A small kit button (the wave chips): shorter and smaller text than "sm".
func _chip(text: String, color: Color) -> Button:
	var b := UiKit.button(text, color, "sm")
	b.custom_minimum_size = Vector2(0, 30)   # the wave timer's height: the row reads as one strip
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = Control.FOCUS_NONE
	b.visible = false
	add_child(b)
	return b


## The Touch autoload when the phone controls are on, else null.
func _touch() -> Node:
	var t := get_node_or_null("/root/Touch")
	return t if t != null and t.active else null


## Phones (the Touch autoload on): the on-screen controls take the corners, so the buttons they duplicate step
## aside (view, speed, call next wave and the bag are TouchHud buttons or rows of its "more" drawer), the
## shutter moves under the top-right buttons, and the day and chapter lines move clear of the minimap (top
## left) and the move stick (bottom left). Runs after every layout pass here, so it always has the last word.
func _touch_fit() -> void:
	var t := _touch()
	if t == null:
		return
	_view.visible = false
	_speed.visible = false
	_loadout.visible = false
	var n: Dictionary = GameState.s.get("night", {})
	if GameState.s.phase == "night" and int(n.get("prep", 0)) <= 0:
		_skip.visible = false   # the wave chips below call the next wave; the build phase's Skip stays (top centre)
	_place_wave_chips(n)
	var safe: Rect2 = t.safe_rect()
	# In the fight a boss's line goes under the wave chips; the build phase has no chips and keeps the PC's spot.
	var fighting: bool = GameState.s.phase == "night" and int(n.get("prep", 0)) <= 0
	_night_hud.position.y = HudRows.boss_top(safe.position.y, true) if fighting else NIGHT_LINE_Y
	var beside_map := safe.position.x + 12.0 + CombatHud.TOUCH_MAP + 16.0
	# The order card and the shutter: down the right edge, under the round buttons.
	var u: float = float(t.ui_per_inch()) * float(t.control_size)
	var y := safe.position.y + 0.55 * u
	_order.global_position = t.hand_rect(Rect2(safe.end.x - _order.size.x - 12.0, y, _order.size.x, 0.0)).position
	if _order.visible:
		y += _order.size.y + 8.0
	if _shut.visible:
		_shut.global_position = t.hand_rect(Rect2(safe.end.x - _shut.size.x - 12.0, y, _shut.size.x, 0.0)).position
	_top.global_position.x = t.hand_rect(Rect2(beside_map, 0.0, _top.size.x, 0.0)).position.x
	if GameState.s.phase in ["night", "expedition"]:
		var under_map := Rect2(safe.position.x + 12.0, safe.position.y + 10.0 + CombatHud.TOUCH_MAP + 26.0, _goal.size.x, 0.0)
		_goal.global_position = t.hand_rect(under_map).position   # (the vitals moved to the bottom notch)
	else:
		_goal.global_position.x = t.hand_rect(Rect2(beside_map, 0.0, _goal.size.x, 0.0)).position.x


## G or the Shutter button: my own window's shutter (WindowLines.set_shut). One request per press, carrying
## the state I saw, and none while one is on its way (the button greys out until the state flips).
const SHUT_TIMEOUT_MS := 3000
const NOT_YOUR_SHUTTER := "This is the host's window: only they can pull its shutter. You get your own window when the store grows."
var _shut_pending := false
var _shut_seen := false
var _shut_sent_ms := 0


func request_shutter() -> void:
	if _shut_pending or GameState.s.phase != "day":
		return
	var own := WindowLines.own_window(GameState.s, Net.my_id())
	if own < 0:
		toast(NOT_YOUR_SHUTTER, CREAM)
		return
	_shut_seen = WindowLines.is_shut(GameState.s, own)
	_shut_pending = true
	_shut_sent_ms = Time.get_ticks_msec()
	_shut.disabled = true
	GameState.request("shutter", [_shut_seen])


## Said when I point at or click a window that someone else serves (WindowLines.owns).
func not_my_window(k: int) -> String:
	var s := GameState.s
	var who := str(WindowLines.plan(s).get(k, ""))
	var by: String = "it's shut" if who == "" else ("your partner serves it" if who.begins_with("p") else StaffRules.STAFF.get(who, {}).get("name", "a cashier") + " serves it")
	return "Window %d: %s. Yours is window %d." % [k + 1, by, WindowLines.player_window(s, my_id) + 1]


func show_store(on: bool) -> void:
	visible = on
	_refresh()


func set_hover(kind: String, pid: String) -> void:
	var s := GameState.s
	var held := PetRules.carrying(s, my_id)
	_door_prompt = held == "" and (kind == "shop" or (kind == "" and shop_near >= 0))
	if held != "":   # holding a pet: the one thing to say is how to put it down
		_prompt.text = "[P] Put %s down on the gold ring (look at a shelf or the counter to set it up there)" % PetRules.display_name(s, held)
		return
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
			if carrying == pid:
				_prompt.text = "[Click] Put the %s box back" % Catalog.info(pid).name
			elif Catalog.info(pid).unlock_day > int(s.day):
				_prompt.text = "%s — available on a later day" % Catalog.info(pid).name
			else:
				_prompt.text = "[Click] Pick up a box of %s (%d units)" % [Catalog.info(pid).name, int(s.bodega.get(pid, 0))]
		"tray", "window" when pid != "" and not WindowLines.owns(s, my_id, int(pid)):
			_prompt.text = not_my_window(int(pid))
		"tray":
			_prompt.text = "[Click] Put back the last item" if not WindowLines.view(s, my_id).tray.is_empty() else "Picked items go here"
		"window":
			_prompt.text = "[Click] Hand over the order" if not StoreRules.front(WindowLines.view(s, my_id)).is_empty() else "No customer at your window"
		"register":
			_prompt.text = "Cash register"
		"fridge":
			_prompt.text = "[Click] Open the fridge (cold drinks)"
		"warp":
			_prompt.text = "[F] Warp to %s" % str(BranchRules.warp_next(BranchRules.list(s), pid).name)
		"picnic":
			_prompt.text = "A lovely spot. You've had your picnic here." if (s.get("expedition", {}).get("picnics", []) as Array).has(pid) else "[F] Sit on the picnic blanket (better together)"
		"carving":
			_prompt.text = "[F] Read the heart carved in the old tree"
		"shrine":
			_prompt.text = "[F] Make a wish at the shrine" if not bool(s.get("expedition", {}).get("wished", false)) else "You already made a wish this trip"
		"stray":
			_prompt.text = "[F] Rescue %s — a lost %s, shivering and scared" % [PetRules.PETS[pid].name, str(PetRules.PETS[pid].kind).to_lower()]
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
		"staff":
			if pid == "tindera":
				_prompt.text = "[Click] %s   %s" % [StaffRules.STAFF.tindera.name, "She serves the window. Click: you serve" if StaffRules.tindera_on(s) else "You serve. Click: let her serve"]
			elif WindowLines.CASHIERS.has(pid) and StaffRules.working(s, pid) and my_id != int(WindowLines.peers(s)[0]):
				var mine := int(s.get("took", {}).get(pid, 0)) == my_id
				_prompt.text = "[Click] %s   %s" % [StaffRules.STAFF[pid].name, "You serve her window. Click: give it back" if mine else "She serves her window. Click: you serve it"]
			else:
				_prompt.text = "%s (%s)" % [StaffRules.STAFF[pid].name, StaffRules.STAFF[pid].role]
		"pet":
			var info: Dictionary = PetRules.PETS[pid]
			_prompt.text = "[Click] Pet %s   (bond %d/5, petted %d/3 today)" % [PetRules.display_name(s, pid), PetRules.bond(s, pid), int(s.get("pets", {}).get(pid, {}).get("today", 0))]
			_prompt.text += "   [P] Pick up"
			_prompt.text += "   [Right-click] Pet panel"
			if str(s.get("treat_hold", {}).get(str(my_id), "")) != "":
				_prompt.text = "[Click] Give the treat to %s" % PetRules.display_name(s, pid)
		"plush":
			_prompt.text = PlushRules.prompt(s, pid)
		"shop":
			_prompt.text = ShopRules.prompt(int(pid), str(s.phase))
		"" when shop_near >= 0:
			_prompt.text = ShopRules.prompt(shop_near, str(s.phase))
		_:
			_prompt.text = ""


# ------------------------------------------------------------------ refresh

func _refresh() -> void:
	var s := GameState.s
	if s.phase == "menu":
		return
	var lit := clampi(int(s.rep) / 20 + 1, 1, 5)   # reputation 100 is still five stars
	var stars := "★".repeat(lit) + "☆".repeat(5 - lit)
	var carrying: String = s.carrying.get(str(my_id), "")
	var when: String = GameState.clock_text() if s.phase in ["day", "summary"] else ("Expedition" if s.phase == "expedition" else ("Dawn" if s.phase == "dawn" else "Night"))
	# A full-screen panel (closing time, dawn, pet, armory) owns the screen: the day's top lines drew through
	# its title (user: "display the money ... on top dont overlay it"); the panel shows its own wallet.
	var covered := full_screen_open()
	var rise := int(s.money) - _money_seen if _money_seen >= 0 else 0
	_money_seen = int(s.money)
	if rise > 0 and s.phase == "day" and not covered:   # sales and tips as a number flying up (the day wallet is text)
		CuteFx.money(self, Vector2(get_viewport().get_visible_rect().size.x * 0.5, 120.0), rise)
	_top.visible = s.phase not in ["night", "expedition"] and not covered  # CombatHud shows those top bars
	_top.text = "Day %d · %s   %s   ₱%d   %s%s%s" % [s.day, CampaignRules.calendar_line(s), when, s.money, stars,
		"" if _touch() != null else "   [Esc] Exit",   # (a phone's Pause button has Exit)
		("\nCarrying: box of " + Catalog.info(carrying).name) if carrying != "" else ""]
	_goal.text = CampaignRules.hud_line(s)
	if s.phase in ["day", "summary"]:
		_goal.position.y = 76 if carrying != "" else 48
	else:
		# Above the vitals panel, a line higher when tonight's line is on top.
		_goal.position.y = get_viewport().get_visible_rect().size.y - 214 - (24 if _goal.text.contains("\n") else 0)
	_goal.visible = s.phase != "memory" and not covered and not SiegeRules.on(s)
	_mode.visible = s.phase == "night" and not covered
	_goal.modulate.a = {"night": 0.5, "expedition": 0.85}.get(s.phase, 1.0)   # in a fight it steps back (the forest is bright)
	var ws := WindowLines.view(s, my_id)   # my window's line and tray (each player serves their own)
	var c := StoreRules.front(ws)
	var store := get_tree().current_scene.get_node_or_null("StoreInterior") if get_tree().current_scene else null
	var ready: bool = not c.is_empty() and (store == null or store.front_ready(int(c.id)) or c.state != "waiting")
	# (The register shows the name and the total, and its calculator would cover a long order's last lines.)
	_order.visible = s.phase == "day" and ready and not _paying() and not covered   # under the armory it showed through
	var hers := WindowLines.player_window(s, my_id) == 0 and StaffRules.serves_main(s)
	if not c.is_empty() and hers:
		# Her window: what she is doing, not an order for me.
		var job: Dictionary = s.get("tindera_job", {})
		var got := 0
		for pid in job.get("got", {}):
			got += int(job.got[pid])
		var units := 0
		for pid in c.order:
			units += int(c.order[pid])
		var t := "[b][color=#ffd166]%s[/color][/b] is serving [b]%s[/b]\n" % [StaffRules.STAFF.tindera.name, c.name]
		t += ("Picking: %d of %d items" % [got, units]) if int(job.get("id", -1)) == int(c.id) else "Coming to the window..."
		t += "\n[color=#c9b8d8]Click her to serve the window yourself.[/color]"
		if _order_text.text != t:
			_order_text.text = t
	elif not c.is_empty():
		var t := "[b][color=#ffd166]%s[/color][/b]\n" % c.name
		for pid in c.order:
			var want := int(c.order[pid])
			var have := int(ws.tray.get(pid, 0))
			var col := "#7ee081" if have == want else ("#ff6b6b" if have > want else "#fff4d6")
			t += "[color=%s]%d× %s  (%d/%d)[/color]\n" % [col, want, Catalog.info(pid).name, have, want]
		for pid in ws.tray:
			if not c.order.has(pid):
				t += "[color=#ff6b6b]✗ %d× %s (not in the order)[/color]\n" % [int(ws.tray[pid]), Catalog.info(pid).name]
		t += "[b]Total: ₱%d[/b]   " % int(c.total)
		t += {"cash": "Cash", "ewallet": "E-wallet", "utang": "Utang?"}[c.pay]
		if StoreRules.tray_matches(ws.tray, c.order) and c.state == "waiting":
			t += "\n[color=#7ee081]Complete! Click the window to hand it over.[/color]"
		elif c.state == "waiting":
			var short := StoreRules.missing(s, c)
			if not short.is_empty():
				var names := []
				for pid in short:
					names.append(Catalog.info(pid).name)
				t += "\n[color=#ff6b6b]Sold out: %s. Click the window to say sorry.[/color]" % ", ".join(names)
		if _order_text.text != t:   # a RichTextLabel re-parses its markup on every assignment
			_order_text.text = t
	# Payment modal for whoever handed the order over.
	if s.phase == "day" and not c.is_empty() and c.state == "paying" and int(ws.cashier) == my_id:
		if _modal_kind != c.pay + str(c.id):
			_open_payment(c)
	elif _paying():
		_close_modal()   # that payment is over (only payments close here: the armory or a pet panel stay open)
	if s.phase == "summary" and _summary_shown_for != int(s.day):
		_summary_shown_for = int(s.day)
		_open_summary()
	elif s.phase == "dawn" and _modal_kind != "dawn" and Time.get_ticks_msec() >= _dawn_hold_until:
		_open_dawn()
	elif (s.phase == "day" or s.phase == "night" or s.phase == "expedition") and (_modal_kind.begins_with("summary") or _modal_kind == "dawn"):
		_close_modal()
	elif _modal_kind == "plush" and not PlushRules.OPEN.has(str(s.phase)):
		_close_modal()
	elif _modal_kind == "shop" and not ShopRules.is_open(str(s.phase)):
		_close_modal()   # the shops shut at night: whoever is still inside is shown out
	if s.phase != "night":
		_speed.visible = false
		_skip.visible = false
	# The button shows by day, in the build phase and on expeditions; I opens the bag mid-fight too, but the
	# button stays off the fight HUD.
	var s_ph: String = GameState.s.phase
	_loadout.visible = (s_ph in ["day", "expedition"] or (s_ph == "night" and int(GameState.s.get("night", {}).get("prep", 0)) > 0)) and _modal_kind == ""
	var cw := get_tree().current_scene
	_view.visible = s.phase in ["night", "expedition", "dawn"] and cw != null and cw.has_method("is_first_person") \
		and not full_screen_open()
	if _view.visible:
		_view.text = "Third person  [T]" if cw.is_first_person() else "First person  [T]"
	if s.phase != "night":
		_place_day_toasts()
	_center_toasts()
	if s.phase == "night" and s.night.has("wave"):
		var n: Dictionary = s.night
		var hearts := clampi(int(ceil(int(s.store_hp) * 10.0 / StoreRules.store_hp_max(s))), 0, 10)
		# (Night, wave, store and money: CombatHud. Kills and bounty: the dawn screen.)
		_night_hud.text = ""
		var boss_line := ""
		var w := get_tree().current_scene
		var enemies := w.get_node_or_null("Enemies") if w else null
		if enemies:
			for e in enemies.get_children():
				# (the final boss has his own bar: FinalBossBar)
				if String(e.get("type")).begins_with("boss") and e.visible and e.health and not FinalBossRules.NAMES.has(String(e.get("type"))):
					var f := float(e.health.hp) / float(e.health.max_hp)
					var segs := clampi(int(round(f * 16.0)), 0, 16)
					boss_line = "%s  %s" % [FolkloreModels.display_name(e.type).to_upper(), "█".repeat(segs) + "░".repeat(16 - segs)]
					break
		_night_hud.text += boss_line
		var prep := int(n.get("prep", 0)) > 0
		if prep:   # the timer leads; the boss bar waits for the fight
			_night_hud.text = "Build phase  %d:%02d" % [int(n.prep) / 60, int(n.prep) % 60]
		_night_hud.text = _night_hud.text.strip_edges()
		_night_sub.visible = prep
		if prep:
			# One line when it fits; a big night's list keeps "from N ENTRY POINTS" on a line of its own (the wrap
			# would split it).
			var pv := str(n.get("preview", "")).replace("Incoming: ", "")
			_night_sub.text = pv.replace("\nfrom ", "   ·   from ") if pv.length() < 90 else pv
		var under := _night_sub if prep else _night_hud
		_skip.visible = (prep or bool(n.get("next", false))) and not (Touch.active and TowerUI.open)
		# The bonus shown is what calling now pays (it read a bare "+₱").
		_skip.text = "Skip build phase  [N]" if prep else "Call next wave  [N]  +₱%d" % WaveDirector.call_bonus(float(n.get("next_in", 0)))
		_speed.visible = not prep
		_speed.text = "Speed 1x  [J]" if int(n.get("speed", 1)) == 2 else "Speed 2x  [J]"
		# (Placed from the Speed button, whose right edge sits 30 px in from the screen's right: `position` set
		# here ignores anchors.)
		var right := _speed.global_position.x + 230.0
		if prep:   # build phase: centered under the night text
			_skip.global_position = Vector2(right * 0.5 - _skip.size.x * 0.5, under.position.y + under.size.y + 8.0)
			_toasts.position.y = _skip.position.y + (_skip.size.y + 8.0 if _skip.visible else 0.0)   # toasts never cover the night text
		else:   # the fight: Call next wave joins the right-hand buttons (Speed, view), off the middle of the screen
			_skip.global_position = Vector2(_speed.global_position.x + _speed.size.x - _skip.size.x, _speed.global_position.y + 108.0)
			_toasts.position.y = _night_hud.position.y + _night_hud.size.y + 12.0
			var fb := get_tree().get_first_node_in_group(&"final_boss_bar") as Control
			if fb and fb.is_visible_in_tree():   # the final boss's bar hangs under the HUD: toasts go below it
				_toasts.position.y = maxf(_toasts.position.y, fb.get_global_rect().end.y + 4.0)
			var moon := get_tree().get_first_node_in_group(&"moon_hud") as MoonHud   # the Bakunawa badge hangs under the HUD too
			if moon:
				_toasts.position.y = maxf(_toasts.position.y, moon.bottom())
	elif _modal_kind.begins_with("summary") or _modal_kind == "shop":
		_update_summary_shop()
	# These lines change while you keep looking: the pat counter on the plate, a customer reaching the window (it said
	# "No customer at your window" to a customer standing there), the tray filling.
	if is_instance_valid(player) and player.hovered_kind in ["plush", "window", "tray"]:
		set_hover(player.hovered_kind, player.hovered_pid)
	_touch_fit()


func _on_event(name: String, data: Dictionary) -> void:
	if not is_inside_tree():   # leaving for the title: this world is already out
		return
	_sound_for(name, data)
	if name == "next_wave":
		toast("Next wave called early!  +₱%d" % int(data.get("bonus", 0)), GOLD)
	var ns: Array = GameState.s.get("log", {}).get("new_suki", [])
	while _suki_shown < ns.size():
		toast("%s is now your suki! Regulars wait longer and tip more." % ns[_suki_shown], ROSE)
		CuteFx.burst(self, _fx_mid(), "heart", 20)
		_suki_shown += 1
	match name:
		"arrive":
			if not full_screen_open():
				toast(CUSTOMER_CALL, CREAM)
		"angry":
			toast("A customer got tired of waiting and left... (-reputation)", RED)
		"day_start":
			_suki_shown = 0
			var store_name := str(data.get("store", "Sari-sari Store"))
			toast("Day %d — %s is open!" % [data.day, "The sari-sari store" if store_name == "Sari-sari Store" else store_name], GOLD)
			for pid in data.get("unlocked", []):   # (from the event: see GameState._day_start_news)
				toast("New product: %s! A free box from the supplier." % Catalog.info(pid).name, GREEN)
			if not (data.get("supplier_help", []) as Array).is_empty():
				toast("Mang Ben the supplier: \"Empty shelves? Here, a box of %s on me. Pay me back by selling!\"" % " and a box of ".join((data.supplier_help as Array).map(func(p): return Catalog.info(str(p)).name)), GOLD)
			for who in data.get("staff_left", []):
				toast("%s left: you could not pay the wage." % StaffRules.STAFF[who].name, RED)
			if int(data.get("branch_income", 0)) > 0:
				toast("Your branches earned ₱%d overnight." % int(data.branch_income), Color("7df9ff"))
			for pid in data.get("pets_new", []):
				var pinfo: Dictionary = PetRules.PETS[pid]
				toast("A new friend! %s the %s moved in. %s" % [pinfo.name, String(pinfo.kind).to_lower(), pinfo.perk], ROSE)
			for pid in data.get("pets_lost", []):   # lost in the forest today: a nudge to go find them
				toast("A little %s is lost in the forest! Find %s through the portal at dawn (♥ on the map)." % [String(PetRules.PETS[pid].kind).to_lower(), PetRules.PETS[pid].name], ROSE)
		"closed":
			toast("Closing time. Let's count the day!", GOLD)
		"night_start":
			toast("Night falls... defend the store!", Color("c9bfff"))
		"wave":
			if SiegeRules.on(GameState.s):
				pass   # its cards come up with every wave and the badge counts them: a toast would sit behind the cards
			elif data.get("horde", false):
				toast("A HORDE is coming! Wave %d of %d" % [data.wave, data.waves], RED)
			else:
				toast("Wave %d of %d — here they come!" % [data.wave, data.waves], Color("c9bfff"))
		"kill":
			# Only a boss: ten ordinary kills made a wall of text (the coins and the streak answer those).
			if int(data.by) == my_id and str(data.type).begins_with("boss"):
				toast("+₱%d  %s" % [data.coins, FolkloreModels.display_name(data.type)], GOLD)
		"aswang_reveal":
			toast("It was an ASWANG! The store is damaged and your customers ran away.", RED)
		"aswang_left":
			toast("The creepy \"customer\" gave up and left. Good call!", GREEN)
		"staff_spotted":
			toast("Tindera: \"That's no customer! Shut the window!\" (G)", RED)
		"staff_missed":
			toast("Tindera: \"Something's off about this one...\" (she's still learning)", Color("ffd166"))
		"staff_shut":
			toast("Tindera: \"That's no customer!\" She rolled the shutter down.", Color("ffd166"))
		"staff_open":
			toast("Tindera opened the shutter again.", Color("fff4d6"))
		"book_new":
			toast("New in the Talaan: %s  +₱%d" % [FolkloreModels.display_name(str(data.get("type", ""))), BookRules.FIRST_PAY], Color("c9b6ff"))
		"boss_down":
			toast("%s defeated!" % FolkloreModels.display_name(data.type), Color("7df9ff"))
		"chapter_done":
			_chapter_banner(int(data.index), str(data.title), int(data.reward), str(data.get("perk", "")), str(data.get("perk_text", "")))
		"ambush":
			toast("Something is coming through the trees...", RED)
		"picnic":
			toast(str(data.line) + "  ♥", ROSE)
		"eleven":
			toast(str(data.line) + "  ✦", Color("fff1a8"))
		"wish":
			toast("%s  +₱%d" % [data.line, int(data.coins)], GOLD)
		"pet_rescued":
			toast("You rescued %s! They'll be waiting at the store. ♥" % PetRules.PETS[data.pid].name, ROSE)
		"dusk":
			toast("Dusk falls: wisps and duwende come out. Head home before sunset!", Color("ff9a5a"))
		"sunset":
			toast("Sunset! The portal pulls you home.", Color("c37bff"))
		"prep":
			toast("Build phase! Press B to place towers on the glowing pads.", GOLD)
		"save_failed":
			toast("The game could not be saved. Is the disk full? Your last save is kept.", RED)
		"store_fell":
			toast("The store was wrecked! Repairs at dawn...", RED)
		"house_hit":
			toast("%s is under attack!" % data.name, Color("ffb36b"))
		"house_fell":
			toast("%s was wrecked! The neighbors are upset." % data.name, RED)
		"result":
			if int(data.peer) != my_id:
				var news := PartnerNews.text(data, _player_name(int(data.peer)))
				if news != "":
					toast(news, Color("ffb3d9"))
				return
			if str(data.get("result", "")) == "refused":
				return   # not a request the host takes (RequestRules): it has none of the fields below
			match data.action:
				"take", "return":
					if data.result == "empty":
						toast("Sold out! Grab a box from the bodega.", RED)
					elif data.result == "tindera":
						toast(_tindera_hint(), CREAM)
				"handover":
					if data.result in ["paying", "exact", "sorry", "sorry_suki"]:
						var store := get_tree().current_scene.get_node_or_null("StoreInterior") if get_tree().current_scene else null
						if store:
							store.note_served()   # the gold "your window" diamond goes
					# One branch: a second "handover" pattern in this match would never run.
					if data.result == "wrong":
						toast("\"That's not my order!\"", RED)
					elif data.result == "no_customer":
						toast("No customer.", CREAM)
					elif data.result == "shutter":
						toast("The shutter is down. Press G to open it.", CREAM)
					elif data.result == "staff":
						toast("Ate Lorna is already serving this customer.", CREAM)
					elif data.result == "tindera":
						toast(_tindera_hint(), CREAM)
					elif data.result == "exact":
						toast("Exact amount, no change needed. Ka-ching!", GREEN)
					elif data.result == "sorry_suki":
						toast("You said sorry. Your suki understands.", GREEN)
					elif data.result == "sorry":
						toast("Sold out... the customer left disappointed. -reputation", RED)
				"shutter":
					if data.get("result", "") == "not_yours":
						toast(NOT_YOUR_SHUTTER, CREAM)
				"cash":
					match data.result:
						"short": toast("\"That's not enough change!\" (₱%d short)" % data.diff, RED)
						"over": toast("You gave ₱%d too much change — a loss!" % data.diff, RED)
						"till": toast("You do not have that much to give. Count it again.", RED)
						"ok":
							toast("Ka-ching! Correct change." + (" Tip ₱%d" % data.tip if int(data.tip) > 0 else ""), GREEN)
							if int(data.tip) > 0:
								CuteFx.burst(self, _fx_mid(), "coin", 14, GOLD)
				"ewallet":
					match data.result:
						"ok":
							toast("Paid! The receipt is legit." + (" Tip ₱%d" % data.tip if int(data.get("tip", 0)) > 0 else ""), GREEN)
							if int(data.get("tip", 0)) > 0:
								CuteFx.burst(self, _fx_mid(), "coin", 14, GOLD)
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
					if int(data.refund) > 0:   # 0: the second click of a double click, the tower was gone already
						toast("Sold for ₱%d" % data.refund, GOLD)
				"staff_off":
					var nm := str(StaffRules.STAFF.get(data.who, {}).get("name", ""))
					toast(("%s has the day off." if data.off else "%s is back at work.") % nm, Color("ffd166"))
				"hire":
					if data.result == "ok":
						toast("%s joined the store!" % StaffRules.STAFF[data.who].name, GREEN)
					elif data.result == "money":
						toast("Not enough money!", RED)
					elif data.result == "tier":
						toast("The store needs to grow first (another window or more aisles).", RED)
				"chest":
					if int(data.coins) > 0:
						toast("Treasure! +₱%d" % data.coins, GOLD)
					var drop: Dictionary = data.get("drop", {})
					if drop.get("kind", "") != "":
						show_find(str(drop.id))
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
						var back := int(data.get("refund", 0))
						if back > 0:
							toast("The new building covers part of the lot: towers there were packed up, ₱%d back." % back, GOLD)
					elif data.result == "rep":
						toast("Your reputation is not high enough yet.", RED)
					elif data.result == "day":
						toast("That store opens later in the month.", RED)
				"pet_pick":
					if data.result == "ok":
						toast("You picked up %s. P to put %s down." % [PetRules.PETS[data.pid].name, "them"], ROSE)
					elif data.result == "busy":
						toast("Your partner is holding %s." % PetRules.PETS[data.pid].name, CREAM)
					elif data.result == "full":
						toast("Your arms are full. Put the other one down first (P).", CREAM)
				"take_window":
					var nm := str(StaffRules.STAFF.get(str(data.get("who", "")), {}).get("name", "She"))
					match str(data.get("result", "")):
						"took": toast("%s: \"Sige, sa'yo muna ang bintana.\" You serve her window." % nm, Color("ffd166"))
						"gave": toast("%s: \"Ako na ulit!\" She serves her window again." % nm, Color("ffd166"))
						"host": toast("Your window is the main one. Click Ate Lorna to serve it yourself.", CREAM)
						"busy": toast("Your partner is serving that window.", CREAM)
				"tindera_toggle":
					toast("%s: \"%s\"" % [StaffRules.STAFF.tindera.name, "Ako na sa bintana! I'll serve." if data.on else "Sige, ikaw muna. You serve, I'll wait."], Color("ffd166"))
				"pet_name":
					toast("Name: %s" % str(data.name), ROSE)
				"skill_up":
					match str(data.result):
						"ok":
							var sid := str(data.id)
							toast("%s is now level %d: %s!" % [SkillRules.SKILLS[sid].name, int(data.level), SkillRules.stats_at(sid, int(data.level)).look], GREEN)
						"money": toast("Not enough money!", RED)
						"locked": toast("Buy it first.", RED)
				"melee_buy":
					match str(data.result):
						"ok": toast("Bought! %s" % {"tsinelas": "Throw tsinelas with G at night.", "kidlat": "At night, L aims the lightning and left click strikes.", "bolo": "The bolo replaces the walis (V)."}.get(str(data.id), ""), GREEN)
						"money": toast("Not enough money!", RED)
				"pet_coat":
					if data.result == "bond":
						toast("Spend more time together to unlock that coat.", RED)
				"tower_unlock":
					var tn: String = TowerRules.TOWERS[data.type].name
					match str(data.result):
						"ok": toast("%s unlocked! Put it in your loadout." % tn, GREEN)
						"day": toast("%s unlocks from day %d." % [tn, int(TowerRules.UNLOCKS[data.type].day)], RED)
						"town": toast("%s unlocks only in %s." % [tn, str(TownRules.TOWNS[TowerRules.UNLOCKS[data.type].town].name)], RED)
						"blueprint": toast("%s needs its blueprint (expedition chests, or buy it)." % tn, RED)
						"money": toast("Not enough money!", RED)
				"store_up":
					var un: String = StoreUpgrades.LINES.get(str(data.id), {}).get("name", "Upgrade")
					match str(data.result):
						"ok": toast("%s: level %d! %s." % [un, int(data.level), StoreUpgrades.describe(str(data.id), int(data.level))], GREEN)
						"money": toast("Not enough money!", RED)
						"tier": toast("%s: the next level needs a bigger store." % un, RED)
				"tower_bp":
					if data.result == "ok":
						toast("Blueprint bought.", GREEN)
					elif data.result == "money":
						toast("Not enough money!", RED)
				"tower_equip":
					if data.result == "ok":
						toast("Loadout: %s" % ", ".join(data.get("loadout", []).map(func(t): return TowerRules.TOWERS[t].name)), GOLD)
				"buy_treat":
					if data.result == "ok":
						toast("Bought %s. Hold one up with K in the store or outside." % str(PetRules.TREATS[data.kind].name).to_lower(), ROSE)
					elif data.result == "money":
						toast("Not enough money!", RED)
				"hold_treat":
					if str(data.held) != "":
						toast("You hold up a %s. The pets that love it come over; click one to give it (K: next / put away)." % str(PetRules.TREATS[data.held].name).to_lower(), ROSE)
					else:
						toast("Treat put away.", CREAM)
				"give_treat":
					var pn := PetRules.display_name(GameState.s, str(data.pid))
					match str(data.result):
						"bond_up":
							toast("%s loves you more! Bond %d/5" % [pn, PetRules.bond(GameState.s, data.pid)], ROSE)
							CuteFx.burst(self, _fx_mid(), "heart", 20)
						"ok":
							toast("%s gobbles it up, happy!" % pn, ROSE)
						"wrong":
							toast("%s sniffs it... not that treat." % pn, CREAM)
				"pet_wear":
					var acc_name: String = PetRules.ACCESSORIES[data.acc].name if PetRules.ACCESSORIES.has(data.acc) else "no accessory"
					toast("%s: %s" % [PetRules.PETS[data.pid].name, acc_name], ROSE)
				"pet":
					if data.result == "bond_up":
						toast("%s loves you more! Bond %d/5" % [PetRules.PETS[data.pid].name, PetRules.bond(GameState.s, data.pid)], ROSE)
						CuteFx.burst(self, _fx_mid(), "heart", 20)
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
		"dawn":
			sfx.play("dawn", null, -4.0)
			_sunrise_card(data)
		"result":
			if int(data.peer) != my_id or str(data.get("result", "")) == "refused":
				return
			var r = data.get("result", "")
			match data.action:
				"take": sfx.play("take" if r == "ok" else "error", null, -6.0)
				"return": sfx.play("take", null, -8.0)
				"handover": sfx.play("error" if r == "wrong" else "click", null, -6.0)
				"cash", "ewallet":
					if r == "ok" or r == "over":
						sfx.sale(true)
					elif r == "caught":
						sfx.play("coin")
					else:
						sfx.sale(false)
						sfx.play("error")
				"utang": sfx.play("click")
				"pet": sfx.play("coin" if r == "bond_up" else "chime", null, -4.0)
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
## `perk` / `perk_text`: what finishing the chapter changes for good (CampaignRules.PERKS).
func _chapter_banner(index: int, title: String, reward: int, perk := "", perk_text := "") -> void:
	Snd.play(self, "dawn", null, -2.0)
	var p := UiKit.panel(Color("c9f2b0"), Color(PLUM, 0.95), 22)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var a := _label("CHAPTER %d COMPLETE" % index, 18, Color("c9f2b0"))
	var b := _label(title, 34, GOLD)
	var c := _label("+₱%d" % reward + ("    New perk: %s" % perk if perk != "" else ""), 22, CREAM)
	var d := _label(perk_text, 17, Color("c9f2b0"))
	for l in [a, b, c, d]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	# `index` counts the chapters done, so it is also the next one's place. (Not CampaignRules.current: on a client
	# this event can land before the snapshot that moves the campaign on, and the banner named the finished goal.)
	var nxt := index
	var chs := CampaignRules.chapters(GameState.s)
	if nxt < chs.size():
		var n := _label("Next: " + CampaignRules.goal_text(chs[nxt]), 16, CREAM.darkened(0.15))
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
	tw.tween_interval(4.2)   # a beat longer: there is a perk to read
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


## A player's shown name (the partner's chosen name, else "Your partner").
func _player_name(peer: int) -> String:
	var scene := get_tree().current_scene
	var p := scene.get_node_or_null("Players/%d" % peer) if scene else null
	return NameRules.shown(str(p.get("display_name")) if p else "", "Your partner")


func toast(text: String, color: Color) -> void:
	for c in _toasts.get_children():   # the same line still showing: do not stack a copy
		if c is Label and (c as Label).text == text and not c.is_queued_for_deletion():
			return
	var l := _label(text, 22, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toasts.add_child(l)
	l.scale = Vector2(0.7, 0.7)   # every reward in the game pops in
	(func() -> void:
		if is_instance_valid(l):
			l.pivot_offset = l.size * 0.5).call_deferred()
	l.create_tween().tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	move_child(_toasts, get_child_count() - 1)   # above any panel opened since (the closing screen covered them)
	if OS.get_cmdline_user_args().has("--log"):
		print("TOAST ", text)
	if _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	_center_toasts.call_deferred()
	if str(GameState.s.get("phase", "")) != "night":
		_place_day_toasts.call_deferred()   # a new line makes the column taller: keep it on screen at the bottom


## By day toasts sit under the top HUD. While a payment panel covers the middle the customer's subtitles move
## up there, so the toasts go to the bottom middle instead (they piled onto the subtitles before). On an
## expedition they go under the AMBUSH pill, which they covered.
func _place_day_toasts() -> void:
	if _paying():
		_toasts.position.y = get_viewport().get_visible_rect().size.y - _toasts.size.y - 24.0
	elif str(GameState.s.get("phase", "")) == "expedition":
		_toasts.position.y = CombatHud.AMBUSH_TOP + CombatHud.AMBUSH_H + 8.0
	else:
		_toasts.position.y = 90.0


## A line wider than the column widens it to the right: keep the column centered on its real width.
func _center_toasts() -> void:
	_toasts.reset_size()   # (a container keeps its widest size after the long line is gone)
	_toasts.position.x = (get_viewport().get_visible_rect().size.x - _toasts.size.x) * 0.5


## A payment panel (cash, e-wallet or utang) is open.
func _paying() -> bool:
	return _modal_kind.begins_with("cash") or _modal_kind.begins_with("ewallet") or _modal_kind.begins_with("utang")


# ------------------------------------------------------------------ payment modals

func _open_payment(c: Dictionary) -> void:
	_drop_modal()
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


## Right-click a pet: its panel (a modal; the player's view is locked while it is open).
func open_pet_panel(pid: String) -> void:
	if not PetRules.PETS.has(pid):
		return
	_drop_modal()
	_modal_kind = "pet"
	var p := PetPanel.new(pid)
	p.closed.connect(_close_modal)
	_modal = p
	add_child(_modal)
	modal_changed.emit(true)


## The Sungkit Machine and the sticker book (PlushPanel), over the game. `page`: "machine" or "book".
func open_plush(page := "machine") -> void:
	if not PlushRules.OPEN.has(str(GameState.s.phase)) or _modal_kind != "":
		return
	_modal_kind = "plush"
	var p := PlushPanel.new()
	p.page = page
	p.closed.connect(_close_modal)
	_modal = p
	add_child(_modal)
	modal_changed.emit(true)


## Where bursts of hearts and coins start: the upper middle of the screen.
func _fx_mid() -> Vector2:
	return get_viewport().get_visible_rect().size * Vector2(0.5, 0.3)


## The tower loadout screen (LoadoutPanel) as a modal over the game: browse every tower and its steps, put
## lines in the five slots. Open by day and in the night's build phase (loadout_open()). `page`: "towers" or
## "character".
func open_loadout(page := "towers") -> void:
	if not loadout_open():
		return
	_drop_modal()
	_modal_kind = "loadout"
	var lp := LoadoutPanel.new()
	lp.page = page
	lp.closed.connect(_close_modal)
	_modal = lp
	add_child(_modal)
	modal_changed.emit(true)


## A walk-in shop (ShopRules), from its door: the screen that already sells that kind of thing, on just that
## (towers and guns: the armory's pages; bikes and pet treats: the closing screen's cards). Only while the
## shops are open and nothing else is open; an id this does not know opens nothing (fail closed). Buying goes
## through the same requests as the closing screen and the armory, so the host checks and charges as before.
func open_shop(i: int) -> void:
	if i < 0 or i >= ShopRules.SHOPS.size() or not ShopRules.is_open(str(GameState.s.phase)) or _modal_kind != "":
		return
	var id := str(ShopRules.SHOPS[i].id)
	match id:
		"towers":
			open_loadout("towers")
		"guns":
			open_loadout("character")
		"vehicles", "pets":
			_drop_modal()
			_modal_kind = "shop"
			var sc := SummaryScreen.new()
			sc.shop = id
			sc.closed.connect(_close_modal)
			_modal = sc
			add_child(_modal)
			modal_changed.emit(true)


## The bag (InventoryPanel), over the game. `highlight`: an item to make stand out (just found). Any time in
## the game (user: "inventory that i can open anytime"), except a memory chapter.
func open_inventory(highlight := "") -> void:
	if str(GameState.s.phase) == "memory":
		return
	_drop_modal()
	_modal_kind = "inventory"
	var ip := InventoryPanel.new()
	ip.highlight = highlight if highlight != "" else _last_find
	ip.armory_ok = loadout_open()
	ip.closed.connect(_close_modal)
	ip.armory.connect(open_loadout)
	_modal = ip
	add_child(_modal)
	modal_changed.emit(true)


## I: open the bag, or close it if it is the open panel.
func toggle_inventory() -> void:
	if _modal_kind == "inventory":
		_close_modal()
	elif _modal_kind == "":
		open_inventory()


var _last_find := ""   # the latest chest find: highlighted the next time the bag opens


## A chest find: shown small, then it flies into the bag (ChestReveal), and marked there.
func show_find(id: String) -> void:
	if not (LootRules.BLUEPRINTS.has(id) or LootRules.MATERIALS.has(id)):
		return
	_last_find = id
	for c in get_children():
		if c is ChestReveal:
			c.leave()   # the one before goes into the bag now
	var cr := ChestReveal.new()
	cr.item = id
	cr.button = _loadout
	add_child(cr)
	Snd.play(self, "take", null, -4.0)


## Whether the armory (tower loadout) may open now: any time in the store's day, night and dawn (user: "can be
## accessed anytime even at the day to manage load out"); not in memories, expeditions or the menu.
func loadout_open() -> bool:
	return str(GameState.s.phase) in ["day", "night", "dawn", "summary"]


## The toast when a player tries to serve the tindera's window.
func _tindera_hint() -> String:
	return "%s has the window. Click her to serve it yourself." % StaffRules.STAFF.tindera.name


## A panel that covers the whole screen is open (not a payment, which leaves the store in view).
func full_screen_open() -> bool:
	return _modal_kind.begins_with("summary") or _modal_kind in ["dawn", "pet", "loadout", "inventory", "shop", "plush"]


func has_modal() -> bool:
	return _modal_kind != ""


## Make room for the panel about to open. It says nothing: modal_changed(false) made its listeners refresh, a
## refresh opened the payment panel again inside the call that was opening it, and the first one stayed on
## screen for good.
func _drop_modal() -> void:
	if is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null


func _close_modal() -> void:
	_drop_modal()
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
	var tray := _given_tray   # this panel's own: the next one replaces _given_tray while this one fades
	tray.draw.connect(func() -> void:
		var x := 6.0
		if _given_stack.is_empty():
			tray.draw_string(tray.get_theme_default_font(), Vector2(10, 42), "Counter: nothing yet",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("6b4a2f"))
		for v in _given_stack:
			var sz := Peso.size_of(v, 0.8)
			Peso.draw(tray, v, Rect2(Vector2(x, (70 - sz.y) * 0.5), sz))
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



func _open_summary() -> void:
	_drop_modal()
	_modal_kind = "summary"
	_modal = SummaryScreen.new()  # full-screen closing time (results, shop tabs, wallet, close store)
	add_child(_modal)
	modal_changed.emit(true)


## State changed while the summary is open (something bought): refresh its wallet and cards.
func _update_summary_shop() -> void:
	if _modal is SummaryScreen and is_instance_valid(_modal):
		_modal.refresh_if_changed()


## Sunrise: "We made it through the night" and the coming date in the middle of the screen while the creatures
## burn away; the dawn report opens after it. Not on the arcade or the finale (it has its own ending).
const SUNRISE_HOLD_MS := 4800
var _dawn_hold_until := 0


func _sunrise_card(night: Dictionary) -> void:
	var s: Dictionary = GameState.s
	if SiegeRules.on(s) or FinalBossRules.stage(s) != "":   # the finale ends with its own scene
		return
	_dawn_hold_until = Time.get_ticks_msec() + SUNRISE_HOLD_MS
	get_tree().create_timer(SUNRISE_HOLD_MS / 1000.0 + 0.05).timeout.connect(_refresh)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	var fell := bool(night.get("destroyed", false))
	var head := UiKit.label("We're still here" if fell else "We made it through the night", 44, GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_constant_override("outline_size", 14)
	box.add_child(head)
	var date := UiKit.label(TownRules.date_text(s, TownRules.night(s) + 1), 24, CREAM)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(date)
	add_child(box)
	box.modulate.a = 0.0
	head.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x * 0.5, 30)
	head.scale = Vector2(0.92, 0.92)
	var tw := box.create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(box, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(head, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.3)
	tw.tween_property(box, "modulate:a", 0.0, 0.7)
	tw.tween_callback(box.queue_free)
	var sfx := get_tree().root.get_node_or_null("Sfx")
	if sfx:
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			sfx.play("rooster", null, -6.0)
			sfx.play("dawn_swell", null, -8.0))


func _open_dawn() -> void:
	_drop_modal()
	_modal_kind = "dawn"
	_modal = SiegeOver.new() if SiegeRules.on(GameState.s) else DawnScreen.new()  # full-screen night report and the way on (portal or store)
	add_child(_modal)
	modal_changed.emit(true)


func _open_night() -> void:
	_drop_modal()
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