class_name PetPanel
extends Control
## Right-click a pet: a full panel. Left, a showroom box with the pet on a little stage (drag with the left
## mouse button to turn it any way, 360 degrees; the wheel zooms). Right, its name (rename it), bond, and tabs:
## Accessories, Pose, Talent (perk, night role, treats), Tricks (do one: the pet in the store does it too),
## Grooming. Every choice goes through GameState (synced), and the showroom pet shows it at once.

signal closed

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const ROSE := Color("ff9cc2")
const TABS := [["acc", "Accessories"], ["pose", "Pose"], ["talent", "Talent"], ["tricks", "Tricks"], ["groom", "Grooming"]]

var pid := "dog"
var _tab := "acc"
var _pet: PetActor
var _pivot: Node3D
var _cam: Camera3D
var _dist := 2.4
var _body_box: VBoxContainer
var _name_edit: LineEdit
var _bond_l: Label
var _tab_btns := {}


func _init(pet_id := "dog") -> void:
	pid = pet_id


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.06, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	margin.add_child(row)
	# Showroom.
	var show := UiKit.panel(GOLD, PLUM, 16)
	show.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show.size_flags_stretch_ratio = 1.1
	row.add_child(show)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_showroom_input)
	show.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = GraphicsQuality.preview_msaa(Viewport.MSAA_4X)
	svc.add_child(vp)
	StaffDemo.tune_preview(svc, vp)
	_build_stage(vp)
	# Info and tabs.
	var side := UiKit.panel(GOLD, PLUM, 24)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	side.add_child(col)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	_name_edit = LineEdit.new()
	_name_edit.text = PetRules.display_name(GameState.s, pid)
	_name_edit.max_length = 14
	_name_edit.custom_minimum_size = Vector2(260, 0)
	_name_edit.add_theme_font_size_override("font_size", 28)
	_name_edit.text_submitted.connect(func(t: String) -> void: GameState.request("pet_name", [pid, t]))
	name_row.add_child(_name_edit)
	name_row.add_child(_btn("Rename", GOLD, func() -> void: GameState.request("pet_name", [pid, _name_edit.text])))
	var x := _btn("Close", Color("e7a18f"), close)
	x.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	name_row.add_child(x)
	col.add_child(name_row)
	_bond_l = UiKit.label("", 18, ROSE, false)
	col.add_child(_bond_l)
	col.add_child(UiKit.label("Drag the pet to turn it around. Wheel to zoom.", 14, Color(CREAM, 0.6), false))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	for t in TABS:
		var b := _btn(t[1], CREAM, func() -> void:
			_tab = t[0]
			_refresh())
		_tab_btns[t[0]] = b
		tabs.add_child(b)
	col.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_body_box)
	GameState.changed.connect(_on_state_changed)
	_refresh()


func _exit_tree() -> void:
	if GameState.changed.is_connected(_refresh):
		GameState.changed.disconnect(_refresh)


func close() -> void:
	closed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


# ------------------------------------------------------------------ showroom

func _build_stage(vp: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("3b2a40")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1e0")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.2
	vp.add_child(sun)
	StaffDemo.tune_light(env, sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.2, 1.4, 1.5)
	fill.light_color = Color("ffd9e6")
	fill.light_energy = 0.8
	vp.add_child(fill)
	var floor := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.75
	cyl.bottom_radius = 0.8
	cyl.height = 0.08
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("f4d9a8")
	cyl.material = fm
	floor.mesh = cyl
	floor.position.y = -0.04
	vp.add_child(floor)
	_pivot = Node3D.new()
	vp.add_child(_pivot)
	_pet = PetActor.new()
	_pet.showroom = true
	_pivot.add_child(_pet)
	_pet.setup(pid)
	_pet.position = Vector3(0, 0, -0.1)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	vp.add_child(_cam)
	_place_cam()


func _place_cam() -> void:
	_cam.position = Vector3(0, 0.55 + _dist * 0.2, _dist)
	_cam.look_at(Vector3(0, 0.38, 0))


func _showroom_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_pivot.rotation.y += e.relative.x * 0.012
		_pivot.rotation.x = clampf(_pivot.rotation.x + e.relative.y * 0.01, -1.4, 1.4)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(0.8, _dist - 0.1)
			_place_cam()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(4.0, _dist + 0.1)
			_place_cam()


# ------------------------------------------------------------------ tabs

## Rebuilt only when what it shows changed: by day the state changes many times a second (customers), and a
## rebuild on each one made the panel's cards blink (user 2026-12-03, the same as the walk-in shops).
var _sig := ""


func _on_state_changed() -> void:
	var s: Dictionary = GameState.s
	var sig := var_to_str([s.get("money"), s.get("day"), s.get("pets"), s.get("treats"), s.get("pet_names"),
		s.get("pet_acc_v"), s.get("pet_carry"), s.get("treat_hold")])
	if sig != _sig:
		_sig = sig
		_refresh()


func _refresh() -> void:
	if not is_instance_valid(_body_box):
		return
	var s: Dictionary = GameState.s
	if not _name_edit.has_focus():
		_name_edit.text = PetRules.display_name(s, pid)
	var b := PetRules.bond(s, pid)
	_bond_l.text = "%s  ·  bond %s  %d/%d" % [PetRules.PETS[pid].kind, "♥".repeat(b) + "♡".repeat(PetRules.MAX_BOND - b), b, PetRules.MAX_BOND]
	for t in _tab_btns:
		(_tab_btns[t] as Button).modulate = Color.WHITE if t == _tab else Color(1, 1, 1, 0.6)
	if is_instance_valid(_pet):
		_pet.strike_pose(PetRules.pose(s, pid))
	for c in _body_box.get_children():
		c.queue_free()
	match _tab:
		"acc":
			# A picture of each accessory (its real model), not just its name (user: "use image of the accessory
			# instead of text").
			var wearing := PetRules.wearing(s, pid)
			var grid := GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 10)
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_body_box.add_child(grid)
			grid.add_child(_acc_tile("", "None", wearing == "", true, ""))
			for a in PetRules.ACC_ORDER:
				var info: Dictionary = PetRules.ACCESSORIES[a]
				var open := PetRules.unlocked_acc(s, pid).has(a)
				grid.add_child(_acc_tile(a, str(info.name), wearing == a, open, "" if open else "Bond %d" % int(info.bond)))
		"pose":
			for p in PetRules.POSES:
				_body_box.add_child(_choice(PetRules.POSE_NAMES[p], PetRules.pose(s, pid) == p, true, "",
					func() -> void: GameState.request("pet_pose", [pid, p])))
		"talent":
			_body_box.add_child(_text("[b]Perk[/b]: " + str(PetRules.PETS[pid].perk)))
			var f: Dictionary = PetRules.FIGHT.get(pid, {})
			if not f.is_empty():
				_body_box.add_child(_text("[b]At night[/b]: %s (every %d s, reach %d m). Grows stronger with bond." % [str(f.label), int(f.cooldown), int(f.range)]))
			for kind in PetRules.TREAT_ORDER:
				if (PetRules.TREATS[kind]["for"] as Array).has(pid):
					var n := PetRules.treats(s, kind)
					_body_box.add_child(_text("[b]Treats[/b]: %s x%d. Hold one up (K) and %s comes to you; click to give it (every third raises the bond)." % [
						PetRules.TREATS[kind].name, n, PetRules.display_name(s, pid)]))
					if n > 0:
						_body_box.add_child(_btn("Hold a %s" % str(PetRules.TREATS[kind].name).to_lower(), ROSE, func() -> void:
							GameState.request("hold_treat", [kind])
							close()))
		"tricks":
			var known := PetRules.tricks(s, pid)
			for t in PetRules.TRICK_ORDER:
				var info: Dictionary = PetRules.TRICKS[t]
				var open: bool = known.has(t)
				_body_box.add_child(_choice("Do it: " + str(info.name), false, open, "" if open else "bond %d" % int(info.bond),
					func() -> void:
						if is_instance_valid(_pet):
							_pet.do_trick(t)
						GameState.request("pet_trick", [pid, t])))
		"groom":
			for g in PetRules.GROOM_ORDER:
				_body_box.add_child(_choice(PetRules.GROOM[g].name, PetRules.groom(s, pid) == g, true, "",
					func() -> void: GameState.request("pet_groom", [pid, g])))
			if PetRules.COAT_PETS.has(pid):
				_body_box.add_child(_text("[b]Coat color[/b]"))
				var bnd := PetRules.bond(s, pid)
				for coat_id in PetRules.COAT_ORDER:
					var cneed := int(PetRules.COAT_SKINS[coat_id].bond)
					_body_box.add_child(_choice(PetRules.COAT_SKINS[coat_id].name, PetRules.coat(s, pid) == coat_id, bnd >= cneed,
						"" if bnd >= cneed else "bond %d" % cneed, func() -> void: GameState.request("pet_coat", [pid, coat_id])))


## One accessory as a picture tile: its model, its name, and why it is locked. Click to put it on.
func _acc_tile(acc: String, label: String, on: bool, open: bool, why: String) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 132)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not open
	b.tooltip_text = label if open else "%s (%s)" % [label, why]
	UiKit.paint(b, GOLD if on else Color("3a2a3f"), 6)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -6
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var pic: Control
	if acc == "":
		pic = UiKit.label("-", 40, PLUM if on else Color(CREAM, 0.5), false)
		(pic as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		(pic as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		pic = ModelThumb.new().setup("acc:" + acc, func() -> Node3D: return PetAccModels.build(acc))
		pic.modulate = Color.WHITE if open else Color(1, 1, 1, 0.35)
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	for line in [[label, 16, PLUM if on else CREAM], [why, 13, ROSE]]:
		if str(line[0]) == "":
			continue
		var l := UiKit.label(str(line[0]), int(line[1]), line[2], false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	b.pressed.connect(func() -> void: GameState.request("pet_acc", [pid, acc]))
	return b


func _choice(label: String, on: bool, open: bool, why: String, cb: Callable) -> Control:
	var b := _btn(label + ("   ✓" if on else "") + (("   (" + why + ")") if why != "" else ""), GOLD if on else CREAM, cb)
	b.disabled = not open
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _text(t: String) -> Control:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.text = t
	l.add_theme_font_size_override("normal_font_size", 17)
	l.add_theme_font_size_override("bold_font_size", 17)
	l.add_theme_color_override("default_color", CREAM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _btn(t: String, c: Color, cb: Callable) -> Button:
	var b := UiKit.button(t, c, "md")
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b
