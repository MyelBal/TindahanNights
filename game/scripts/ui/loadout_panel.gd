class_name LoadoutPanel
extends Control
## The armory: the only place towers are unlocked (O any time in the store's day, night and dawn, or the dawn
## summary's Towers card). Top: the five slots you bring to the night (keys 1-5); click one to pick it. Left:
## every tower line, owned or locked. Right: the chosen tower in a live diorama (TowerDemo), its four steps
## (Level 1, Level 2, Evolve A, Evolve B) with power, range, cost and effects, and the buttons to put it in the
## picked slot, take it out, unlock it, or buy its blueprint.

signal closed

const PLUM := Color("2b1d2e")
const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const GREEN := Color("7ee081")
const LOCK := Color("8a7f86")

var _slot := 0            # the loadout slot being filled
var _pick := "turret"     # the tower shown on the right
var _step := 0            # which ladder row the diorama shows (0..3)
var _slots_row: HBoxContainer
var _grid: GridContainer
var _title: Label
var _blurb: Label
var _steps_box: VBoxContainer
var _actions: HBoxContainer
var _status: Label
var _demo: TowerDemo
## A purchase sent to the host and not answered yet ("" when none): its button stays disabled so a double click
## cannot send it twice (the host's rules are idempotent too: a second unlock answers "owned").
var _pending := ""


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
	main.add_theme_constant_override("separation", 14)
	m.add_child(main)
	# Header.
	var head := HBoxContainer.new()
	var ht := VBoxContainer.new()
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ht.add_child(UiKit.label("Armory", 36, GOLD))
	ht.add_child(UiKit.label("Unlock towers and pick the five you bring to the night (keys 1-5). Pick a slot, then a tower.", 16, DIM, false))
	head.add_child(ht)
	_status = UiKit.label("", 16, GREEN, false)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)
	var close := UiKit.button("Done", GOLD, "md")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close)
	head.add_child(close)
	main.add_child(head)
	# The five slots.
	_slots_row = HBoxContainer.new()
	_slots_row.add_theme_constant_override("separation", 12)
	main.add_child(_slots_row)
	# Body: towers on the left, details on the right.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(body)
	var left := UiKit.panel(GOLD, Color(PLUM, 0.96), 14)
	left.custom_minimum_size.x = 470
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(UiKit.label("All towers", 20, CREAM))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_grid)
	var right := UiKit.panel(ROSE, Color(PLUM, 0.96), 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	var title_row := HBoxContainer.new()
	_title = UiKit.label("", 26, GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	title_row.add_child(_actions)
	rv.add_child(title_row)
	_blurb = UiKit.label("", 16, DIM, false, true)
	rv.add_child(_blurb)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(split)
	# The live diorama.
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(420, 300)
	svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	StaffDemo.tune_preview(svc, vp)
	_demo = TowerDemo.new()
	vp.add_child(_demo)
	_steps_box = VBoxContainer.new()
	_steps_box.add_theme_constant_override("separation", 6)
	_steps_box.custom_minimum_size.x = 330
	split.add_child(_steps_box)
	var lo := TowerRules.loadout(GameState.s)
	_pick = str(lo[0]) if not lo.is_empty() else "turret"
	GameState.changed.connect(_on_state_changed)
	GameState.event.connect(_on_event)
	_refresh()


## The host answered my unlock or blueprint purchase: the buttons may be used again (a refusal, such as not
## enough money, changes no state, so _refresh alone would never clear the pending purchase).
func _on_event(name: String, data: Dictionary) -> void:
	if name != "result" or int(data.get("peer", 0)) != Net.my_id() or not str(data.get("action", "")) in ["tower_unlock", "tower_bp"]:
		return
	_pending = ""
	if str(data.get("result", "")) not in ["ok", "owned"]:
		_status.text = "Not enough money." if str(data.get("result", "")) == "money" else "Can't do that yet."
	_refresh()


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


## By day the state changes many times a second (customers): rebuilding the panel on each one restarted the
## diorama before its tower could fire (user: "the towers are not shooting the mobs when i open it at
## morning"). Only what the armory shows counts.
var _sig := ""


func _on_state_changed() -> void:
	var s := GameState.s
	var sig := var_to_str([s.get("money"), s.get("day"), TowerRules.loadout(s), s.get("tower_owned", []), s.get("blueprints", {}), s.get("towers_v")])
	if sig != _sig:
		_sig = sig
		_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	var s := GameState.s
	if _pending != "" and (TowerRules.owned(s, _pending) or LootRules.has_bp(s, _pending)):
		_pending = ""
	var lo := TowerRules.loadout(s)
	# Slots.
	for c in _slots_row.get_children():
		c.queue_free()
	for i in TowerRules.LOADOUT_SIZE:
		var t: String = str(lo[i]) if i < lo.size() else ""
		_slots_row.add_child(_slot_tile(i, t))
	# Collection.
	for c in _grid.get_children():
		c.queue_free()
	for t in TowerRules.ALL:
		_grid.add_child(_tower_tile(t, lo))
	_show_details()


func _slot_tile(i: int, t: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 86)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggle_mode = true
	b.button_pressed = i == _slot
	var on := i == _slot
	UiKit.paint(b, Color(GOLD if on else CARD, 1.0), 10)
	b.focus_mode = Control.FOCUS_NONE
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -8
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	b.add_child(h)
	var ink := PLUM if on else CREAM
	h.add_child(UiKit.label(str(i + 1), 28, ink, false))
	if t != "":
		var ic := UiKit.IconRect.new()
		ic.kind = t
		ic.color = TowerModels.ACCENT.get(t, GOLD) if not on else PLUM
		ic.custom_minimum_size = Vector2(40, 40)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(ic)
	var name_l := UiKit.label(str(TowerRules.TOWERS[t].name) if t != "" else "empty", 15, ink, false, true)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(name_l)
	for c in h.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(func() -> void:
		_slot = i
		if t != "":
			_pick = t
			_step = 0
		_refresh())
	return b


func _tower_tile(t: String, lo: Array) -> Control:
	var s := GameState.s
	var owned := TowerRules.owned(s, t)
	var b := Button.new()
	b.custom_minimum_size = Vector2(140, 96)
	b.focus_mode = Control.FOCUS_NONE
	var picked := t == _pick
	UiKit.paint(b, ROSE if picked else (CARD if owned else Color("2a2230")), 8)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -6
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic := UiKit.IconRect.new()
	ic.kind = t if owned else "lock"
	ic.color = (TowerModels.ACCENT.get(t, GOLD) if owned else LOCK) if not picked else PLUM
	ic.custom_minimum_size = Vector2(34, 34)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var ink := PLUM if picked else (CREAM if owned else DIM)
	var nl := UiKit.label(str(TowerRules.TOWERS[t].name), 14, ink, false)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	var tag := ("Slot %d" % (lo.find(t) + 1)) if lo.has(t) else ("" if owned else TowerRules.lock_tag(GameState.s, t))
	if tag != "":
		var tl := UiKit.label(tag, 12, (PLUM if picked else (GOLD if owned else LOCK)), false)
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tl)
	b.pressed.connect(func() -> void:
		_pick = t
		_step = 0
		_refresh())
	return b


func _show_details() -> void:
	var s := GameState.s
	var t := _pick
	var info: Dictionary = TowerRules.TOWERS[t]
	var rows := TowerRules.ladder(t)
	var row: Dictionary = rows[clampi(_step, 0, rows.size() - 1)]
	_title.text = str(row.name) if _step >= 2 else str(info.name)
	_blurb.text = "%s  %s" % [str(info.desc), "" if _step < 2 else "\n%s: %s" % [row.name, row.blurb]]
	_demo.show_tower(t, int(row.level), str(row.branch))
	# The four steps; click one to see it in the diorama.
	for c in _steps_box.get_children():
		c.queue_free()
	for i in rows.size():
		_steps_box.add_child(_step_card(i, rows[i]))
	# Actions.
	for c in _actions.get_children():
		c.queue_free()
	var lo := TowerRules.loadout(s)
	if TowerRules.owned(s, t):
		if lo.find(t) == _slot:
			var out := UiKit.button("Take out of slot %d" % (_slot + 1), Color("e8a0a0"), "sm")
			out.disabled = lo.size() <= 1
			out.pressed.connect(func() -> void: _equip("", _slot))
			_actions.add_child(out)
		else:
			var put := UiKit.button(("Put in slot %d" % (_slot + 1)) if lo.find(t) < 0 else ("Move to slot %d" % (_slot + 1)), GOLD, "sm")
			put.pressed.connect(func() -> void: _equip(t, _slot))
			_actions.add_child(put)
	else:
		var u: Dictionary = TowerRules.UNLOCKS[t]
		var need := ""
		if int(s.get("day", 1)) < int(u.day):
			need = "From day %d" % int(u.day)
		elif u.has("bp") and not LootRules.has_bp(s, str(u.bp)):
			need = "Needs its blueprint"
			var bp := str(u.bp)
			if TowerRules.BP_PRICE.has(bp):   # rare in expedition chests, or bought here
				var price := int(TowerRules.BP_PRICE[bp])
				var buy := UiKit.button("Buy blueprint  ₱%d" % price, ROSE, "sm")
				buy.disabled = int(s.money) < price or _pending != ""
				buy.pressed.connect(func() -> void:
					if _pending != "":
						return
					_pending = bp
					buy.disabled = true
					GameState.request("tower_bp", [bp])
					_status.text = "%s blueprint bought." % str(info.name))
				_actions.add_child(buy)
		if need != "":
			_actions.add_child(UiKit.label(need, 16, ROSE, false))
		else:
			var un := UiKit.button("Unlock  ₱%d" % int(u.cost), GREEN, "sm")
			un.disabled = int(s.money) < int(u.cost) or _pending != ""
			un.pressed.connect(func() -> void:
				if _pending != "":
					return
				_pending = t
				un.disabled = true
				GameState.request("tower_unlock", [t])
				_status.text = "%s unlocked!" % str(info.name))
			_actions.add_child(un)


func _step_card(i: int, row: Dictionary) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	var on := i == _step
	UiKit.paint(b, GOLD if on else CARD, 8)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -8
	v.offset_top = 4
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ink := PLUM if on else CREAM
	var cost_word := "Build" if i == 0 else ("Upgrade" if i == 1 else "Evolve")
	var top := UiKit.label("%s  ·  %s" % [row.tag, row.name] if i >= 2 else str(row.tag), 16, ink, false)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var line := "%s  ·  range %.1f m  ·  %s ₱%d" % [row.power, float(row.range), cost_word, int(row.cost)]
	var l2 := UiKit.label(line, 13, PLUM.lightened(0.15) if on else DIM, false)
	l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l2)
	if str(row.effects) != "":
		var l3 := UiKit.label(str(row.effects), 13, PLUM.lightened(0.15) if on else Color(GOLD, 0.85), false)
		l3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l3)
	b.pressed.connect(func() -> void:
		_step = i
		_show_details())
	return b


func _equip(t: String, slot: int) -> void:
	GameState.request("tower_equip", [t, slot])
	_status.text = ("Slot %d: %s" % [slot + 1, TowerRules.TOWERS[t].name]) if t != "" else "Slot %d emptied" % (slot + 1)
	if t != "":
		_slot = mini(slot + 1, TowerRules.LOADOUT_SIZE - 1)   # straight on to the next slot
