class_name StaffPanel
extends Control
## The staff screen (like the tower loadout). Left: the roster, every position this store has or will have,
## each tile with its job in line art, tinted in the store's uniform, and whether they are working, on a day
## off, for hire, or waiting for a bigger store. Right: the picked worker's profile: full body in a live
## diorama (StaffDemo) doing their job, position and name, uniform, what they do as line-art skill cards,
## wage, and the buttons to hire them, give them a day off (no work, no wage) or call them back.

signal closed

const PLUM := Color("2b1d2e")
const CARD := Color("3a2a3f")
const CREAM := Color("fff4d6")
const DIM := Color("c9bfa8")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")
const GREEN := Color("7ee081")
const LOCK := Color("8a7f86")

var pick := "tindera"
var _grid: GridContainer
var _title: Label
var _sub: Label
var _uniform: Label
var _skills: VBoxContainer
var _pay: Label
var _actions: HBoxContainer
var _status: Label
var _demo: StaffDemo
var _head_sub: Label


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
	ht.add_child(UiKit.label("Staff", 36, GOLD))
	_head_sub = UiKit.label("", 16, DIM, false)
	ht.add_child(_head_sub)
	head.add_child(ht)
	_status = UiKit.label("", 16, GREEN, false)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)
	var close := UiKit.button("Done", GOLD, "md")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close)
	head.add_child(close)
	main.add_child(head)
	# Body: the roster on the left, the profile on the right.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(body)
	var left := UiKit.panel(GOLD, Color(PLUM, 0.96), 14)
	left.custom_minimum_size.x = 500
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	lv.add_child(UiKit.label("Roster", 20, CREAM))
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
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 16)
	right.add_child(split)
	# The full-body diorama.
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(400, 0)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = GraphicsQuality.preview_msaa(Viewport.MSAA_2X)
	svc.add_child(vp)
	StaffDemo.tune_preview(svc, vp)
	_demo = StaffDemo.new()
	vp.add_child(_demo)
	# The profile text.
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(pv)
	var title_row := HBoxContainer.new()
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = UiKit.label("", 30, GOLD)
	tv.add_child(_title)
	_sub = UiKit.label("", 17, CREAM, false)
	tv.add_child(_sub)
	title_row.add_child(tv)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 8)
	_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_actions)
	pv.add_child(title_row)
	_uniform = UiKit.label("", 15, DIM, false, true)
	pv.add_child(_uniform)
	var sk := UiKit.label("What they do", 18, CREAM)
	pv.add_child(sk)
	_skills = VBoxContainer.new()
	_skills.add_theme_constant_override("separation", 8)
	pv.add_child(_skills)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(gap)
	_pay = UiKit.label("", 16, DIM, false, true)
	pv.add_child(_pay)
	GameState.changed.connect(_on_state_changed)
	_refresh()


func _close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _tint(tier: int) -> Color:
	var u := StaffRules.uniform(tier)
	return (u[0] as Color).lightened(0.25) if not u.is_empty() else CREAM


static func role_icon(who: String) -> String:
	if who == "manager":
		return "clipboard"
	if who.begins_with("restocker"):
		return "lift"
	return "window" if StaffRules.STAFF.get(who, {}).has("window") else "serve"


## Rebuilt only when what it shows changed (a rebuild on every state change blinked by day, as the shops did).
var _sig := ""


func _on_state_changed() -> void:
	var s: Dictionary = GameState.s
	var sig := var_to_str([s.get("money"), s.get("day"), s.get("staff"), s.get("staff_off"), s.get("store_tier")])
	if sig != _sig:
		_sig = sig
		_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	var s := GameState.s
	var tier := int(s.get("store_tier", 1))
	var tname := str(StoreTiers.tier(s).name)
	var u := StaffRules.uniform(tier)
	_head_sub.text = "Who works at your %s. %s Click someone to see their profile." % [tname,
		"Everyone in their own clothes." if u.is_empty() else "Everyone in the %s uniform." % tname]
	for c in _grid.get_children():
		c.queue_free()
	for who in StaffRules.ORDER:
		_grid.add_child(_tile(who, s, tier))
	_show_profile(s, tier)


func _state(s: Dictionary, who: String) -> String:
	if bool(s.get("staff", {}).get(who, false)):
		if not StaffRules.available(s, who):
			return "away"   # hired for a bigger store than this one (should not happen; kept safe)
		if StaffRules.day_off(s, who):
			return "off"
		if who != "tindera" and WindowLines.CASHIERS.has(who) and WindowLines.window_of(s, who) < 0:
			return "nowin"   # every window is taken (players first): she waits for one
		return "working"
	return "hire" if StaffRules.available(s, who) else "locked"


func _tile(who: String, s: Dictionary, tier: int) -> Control:
	var st := _state(s, who)
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 112)
	b.focus_mode = Control.FOCUS_NONE
	var picked := who == pick
	UiKit.paint(b, ROSE if picked else (CARD if st != "locked" else Color("2a2230")), 8)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 8
	v.offset_bottom = -6
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic := SkillIcons.Icon.new()
	ic.kind = role_icon(who)
	ic.color = PLUM if picked else (_tint(tier) if st != "locked" else LOCK)
	ic.custom_minimum_size = Vector2(40, 40)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var ink := PLUM if picked else (CREAM if st != "locked" else DIM)
	var pos := UiKit.label(StaffRules.position(who), 14, ink, false)
	pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pos)
	var line := ""
	var lc := DIM
	match st:
		"working":
			line = "Working"
			lc = GREEN
		"off":
			line = "Day off"
			lc = GOLD
		"nowin":
			line = "No free window"
			lc = Color("e8a0a0")
		"hire":
			line = "Hire  ₱%d" % int(StaffRules.STAFF[who].hire)
			lc = CREAM
		_:
			var need := StaffRules.needs_tier(who)
			line = "Opens with %s" % str(StoreTiers.TIERS[clampi(need - 1, 0, StoreTiers.TIERS.size() - 1)].name)
			lc = LOCK
	var sl := UiKit.label(line, 12, PLUM.lightened(0.1) if picked else lc, false)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sl)
	b.pressed.connect(func() -> void:
		pick = who
		_refresh())
	return b


func _show_profile(s: Dictionary, tier: int) -> void:
	var who := pick
	var info: Dictionary = StaffRules.STAFF[who]
	var st := _state(s, who)
	_demo.show_worker(who, tier, st == "off", st == "locked")
	_title.text = StaffRules.position(who)
	_sub.text = str(info.name) + ("  ·  on a day off" if st == "off" else ("  ·  no free window: every window has someone" if st == "nowin" else ""))
	var u := StaffRules.uniform(tier)
	var tname := str(StoreTiers.tier(s).name)
	_uniform.text = ("Own clothes: the sari-sari store has no uniform." if u.is_empty()
		else "%s uniform: polo, collar and a name badge that says \"%s\"." % [tname, StaffRules.position(who)])
	for c in _skills.get_children():
		c.queue_free()
	for sk in StaffRules.skills(who):
		_skills.add_child(_skill_card(sk, tier, st == "locked"))
	_pay.text = "Wage ₱%d a day (none on a day off)  ·  Hiring fee ₱%d" % [StaffRules.wage(s, who), int(info.hire)]
	for c in _actions.get_children():
		c.queue_free()
	match st:
		"working", "nowin":
			var b := UiKit.button("Give a day off", Color("e8c27a"), "sm")
			b.pressed.connect(func() -> void:
				GameState.request("staff_off", [who, true])
				_status.text = "%s has the day off." % str(info.name))
			_actions.add_child(b)
		"off":
			var b := UiKit.button("Back to work", GREEN, "sm")
			b.pressed.connect(func() -> void:
				GameState.request("staff_off", [who, false])
				_status.text = "%s is back at work." % str(info.name))
			_actions.add_child(b)
		"hire":
			var b := UiKit.button("Hire  ₱%d" % int(info.hire), GREEN, "sm")
			b.disabled = int(s.money) < int(info.hire)
			b.pressed.connect(func() -> void:
				GameState.request("hire", [who])
				_status.text = "%s joined the store!" % str(info.name))
			_actions.add_child(b)
		_:
			var need := StaffRules.needs_tier(who)
			_actions.add_child(UiKit.label("Opens with %s" % str(StoreTiers.TIERS[clampi(need - 1, 0, StoreTiers.TIERS.size() - 1)].name), 16, ROSE, false))


func _skill_card(sk: Array, tier: int, faded: bool) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(CARD, 0.9)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.border_color = Color(GOLD, 0.25)
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	var ring := Panel.new()   # the icon on a round plate
	ring.custom_minimum_size = Vector2(60, 60)
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(PLUM, 1.0)
	rs.set_corner_radius_all(30)
	rs.border_color = Color(_tint(tier), 0.6) if not faded else LOCK
	rs.set_border_width_all(2)
	ring.add_theme_stylebox_override("panel", rs)
	h.add_child(ring)
	var ic := SkillIcons.Icon.new()
	ic.kind = str(sk[0])
	ic.color = CREAM if not faded else LOCK
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 9
	ic.offset_top = 9
	ic.offset_right = -9
	ic.offset_bottom = -9
	ring.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UiKit.label(str(sk[1]), 17, GOLD if not faded else DIM, false))
	tv.add_child(UiKit.label(str(sk[2]), 14, DIM, false, true))
	h.add_child(tv)
	return p
