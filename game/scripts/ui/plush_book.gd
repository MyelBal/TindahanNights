class_name PlushBook
extends Control
## The sticker book: one big turning model of the chosen friend on the left, ten cream stickers on the right.
## A missing friend is a dark silhouette and "???"; Flan, the secret, is only "..." until found.

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const ROSE := Color("ff9cc2")
const TURN := 0.6            # rad/s the model turns on its own
const TAP_PX := 8.0          # less travel than this is a tap (a boop), more is a drag (a turn)
const FAV_WAIT := 2.0        # the Carry me and Give buttons wait this long for the host's answer, then is free again
const THUMB_FIT := 0.84      # a sticker's picture: the toy fills about 70% of the card's width (ModelThumb's default is looser)
const STAGE_WARM := 3        # frames after a new model before the placeholder heart goes: the 3D view needs a few to show it

var _sel := ""
var _toy: PlushToy
var _stage_for := ""         # which friend, and whether found, the stage shows right now
var _pivot: Node3D
var _cam: Camera3D
var _svc: SubViewportContainer
var _holder: Label           # a faint heart on the stage until the model is drawn
var _stage_age := 0
var _thumbs := {}            # id -> its ModelThumb, while the picture is still on its way
var _vp: SubViewport
var _name_l: Label
var _what_l: Label
var _line_l: Label
var _fav_btn: Button
var _grid: GridContainer
var _drag := false
var _press_at := Vector2.ZERO
var _moved := 0.0
var _fav_wait := 0.0
var _give_btn: Button
var _give_wait := 0.0
var _cards := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sel = PlushRules.fav(GameState.s, GameState.my_seat())
	if _sel == "":
		_sel = "keso"
		for id: String in PlushRules.ORDER:
			if PlushRules.owns(GameState.s, id):
				_sel = id
				break
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	row.add_child(_left())
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.size_flags_stretch_ratio = 1.5
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 14)
	row.add_child(_grid)
	GameState.event.connect(_on_event)
	refresh()


func _left() -> Control:
	var panel := UiKit.panel(ROSE, PLUM, 16)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.custom_minimum_size = Vector2(0, 250)
	svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_stage_input)
	svc.resized.connect(_fit_stage)
	_svc = svc
	col.add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	svc.add_child(_vp)
	StaffDemo.tune_preview(svc, _vp)
	_build_stage()
	_holder = Label.new()   # a heart where the friend will be, so the stage is never an empty box
	_holder.text = "♥"
	_holder.add_theme_font_size_override("font_size", 150)
	_holder.add_theme_color_override("font_color", Color(ROSE, 0.3))
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_holder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_holder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.add_child(_holder)
	_name_l = UiKit.label("", 34, CREAM)
	_name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_name_l)
	_what_l = UiKit.label("", 20, ROSE)
	_what_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_what_l)
	_line_l = UiKit.label("", 18, Color(CREAM, 0.9), true, true)
	_line_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line_l.custom_minimum_size = Vector2(0, 52)
	col.add_child(_line_l)
	var buttons := HBoxContainer.new()   # side by side: a second row would squeeze the model
	buttons.add_theme_constant_override("separation", 8)
	col.add_child(buttons)
	_fav_btn = UiKit.button("Carry me", GOLD, "lg")
	_fav_btn.custom_minimum_size = Vector2(0, 64)
	_fav_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fav_btn.pressed.connect(_on_fav)
	buttons.add_child(_fav_btn)
	_give_btn = UiKit.button("Give ♥", ROSE, "lg")
	_give_btn.custom_minimum_size = Vector2(0, 64)
	_give_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_give_btn.pressed.connect(_on_give)
	buttons.add_child(_give_btn)
	return panel


func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("4a3350")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff1e0")
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.45, 0)
	sun.light_energy = 1.1
	_vp.add_child(sun)
	StaffDemo.tune_light(env, sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.2, 1.4, 1.6)
	fill.light_color = Color("ffd9e6")
	fill.light_energy = 0.8
	_vp.add_child(fill)
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.62
	cyl.bottom_radius = 0.66
	cyl.height = 0.06
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("f4d9a8")
	cyl.material = fm
	disc.mesh = cyl
	disc.position.y = -0.03
	_vp.add_child(disc)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_vp.add_child(_cam)
	_fit_stage()


## Frame the whole friend (and the disc it stands on) for the stage's current shape.
func _fit_stage() -> void:
	if _cam == null or _svc == null:
		return
	var aspect := _svc.size.x / maxf(1.0, _svc.size.y)
	PlushToy.frame(_cam, _sel if PlushRules.FRIENDS.has(_sel) else "keso", 1.0, aspect, 1.1, Vector3(0, 0.3, 1), 0.66)


func refresh() -> void:
	_fill_cards()
	_show_friend()


# ------------------------------------------------------------------ the stickers

func _fill_cards() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_cards.clear()
	_thumbs.clear()
	var mine := PlushRules.fav(GameState.s, GameState.my_seat())
	for i in PlushRules.ORDER.size():
		var id: String = PlushRules.ORDER[i]
		var card := _card(id, i, id == mine)
		_cards[id] = card
		_grid.add_child(card)


func _card(id: String, i: int, is_fav: bool) -> Control:
	var s: Dictionary = GameState.s
	var owned := PlushRules.owns(s, id)
	var secret := id == "flan" and not owned
	var rar: String = PlushRules.FRIENDS[id].rarity
	var card := Control.new()
	card.custom_minimum_size = Vector2(120, 150)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	card.rotation_degrees = (2.0 if i % 2 == 0 else -2.0) * (0.6 + 0.4 * float(i % 3))   # a sticker, stuck on a little crooked
	card.draw.connect(func() -> void: _draw_card(card, id, owned, is_fav, rar))
	card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_select(id))
	var inner := VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 6
	inner.offset_right = -6
	inner.offset_top = 6
	inner.offset_bottom = -6
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 0)
	card.add_child(inner)
	if secret:
		var dots := UiKit.label("...", 44, Color(PLUM, 0.55), false)
		dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dots.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dots.size_flags_vertical = Control.SIZE_EXPAND_FILL
		dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(dots)
		return card
	var shiny := owned and PlushRules.golden_now(s, id)
	var thumb := ModelThumb.new().setup("plush:%s%s" % [id, ":gold" if shiny else ""],
		func() -> Node3D: return PlushToy.make(id, 1.0, false, shiny), THUMB_FIT)
	if thumb.texture == null:
		_thumbs[id] = thumb
	thumb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	thumb.custom_minimum_size = Vector2(0, 90)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.modulate = Color.WHITE if owned else Color("2a1c30")
	inner.add_child(thumb)
	var nm := UiKit.label(str(PlushRules.FRIENDS[id].name) if owned else "???", 22, PLUM, false)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(nm)
	var n := PlushRules.count(s, id)
	if n >= 2:
		var x := UiKit.label("x%d" % n, 16, PLUM, false)
		x.mouse_filter = Control.MOUSE_FILTER_IGNORE
		x.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		x.offset_left = -44
		x.offset_top = 8
		x.offset_right = -10
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		card.add_child(x)
	return card


func _draw_card(card: Control, id: String, owned: bool, is_fav: bool, rar: String) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM if owned else Color(CREAM, 0.82)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 3)
	var chosen := id == _sel
	if is_fav:
		sb.border_color = GOLD
		sb.set_border_width_all(5)
	elif chosen:
		sb.border_color = ROSE
		sb.set_border_width_all(4)
	var shiny := owned and PlushRules.golden_now(GameState.s, id)
	if shiny:   # the gold frame: a thick warm border round warm paper
		sb.bg_color = Color("ffe9a0")
		sb.border_color = Color("e39b12")
		sb.set_border_width_all(7)
	card.draw_style_box(sb, Rect2(Vector2.ZERO, card.size))
	if shiny:
		card.draw_rect(Rect2(Vector2(9, 9), card.size - Vector2(18, 18)), Color("fffbe6"), false, 2.0)
		for at: Vector2 in [Vector2(18, card.size.y - 22), Vector2(card.size.x - 18, card.size.y - 22)]:
			card.draw_string(card.get_theme_default_font(), at - Vector2(8, -7), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("d98e04"))
	var waiting: ModelThumb = _thumbs.get(id)
	if waiting != null:   # the picture is not ready: a faint heart holds its place
		CuteFx.heart(card, Vector2(card.size.x * 0.5, card.size.y * 0.4), 22.0, Color(ROSE, 0.35))
	if owned and id != "flan":   # a coloured dot for its rarity, top left
		card.draw_circle(Vector2(18, 18), 7.0, PlushRules.COLORS[rar])
	if owned and id == "flan":
		CuteFx.heart(card, Vector2(18, 18), 9.0, Color("ffb36b"))


func _select(id: String) -> void:
	if id == _sel:
		return
	_sel = id
	CuteFx.sound(self, "click", "click", -8.0)
	for k: String in _cards:
		(_cards[k] as Control).queue_redraw()
	_show_friend()


# ------------------------------------------------------------------ the big model

func _show_friend() -> void:
	var s: Dictionary = GameState.s
	var owned := PlushRules.owns(s, _sel)
	var secret := _sel == "flan" and not owned
	var info: Dictionary = PlushRules.FRIENDS[_sel]
	var shiny := owned and PlushRules.golden_now(s, _sel)
	var key := "%s:%s:%s" % [_sel, owned, shiny]
	if key != _stage_for:   # a new model only when the friend (or whether it is found) changed
		_stage_for = key
		if _toy != null:
			_toy.queue_free()
			_toy = null
		_stage_age = 0
		_holder.visible = true
		_fit_stage()
		if not secret:
			_toy = PlushToy.make(_sel, 1.0, not owned, shiny)
			_pivot.add_child(_toy)
			_pivot.rotation.y = 0.0
	if secret:
		_name_l.text = "..."
		_what_l.text = ""
		_line_l.text = ""
	elif owned:
		_name_l.text = str(info.name)
		_what_l.text = str(info.what)
		_line_l.text = str(info.line)
	else:
		_name_l.text = "???"
		_what_l.text = "Not found yet"
		_line_l.text = "Try the Sungkit Machine."
	_what_l.add_theme_color_override("font_color", PlushRules.COLORS.get(str(info.rarity), ROSE))
	var carrying := PlushRules.fav(s, GameState.my_seat()) == _sel
	_fav_btn.text = "Put down" if carrying else "Carry me"
	_fav_btn.visible = owned
	_fav_btn.disabled = _fav_wait > 0.0
	var seat := GameState.my_seat()
	var given := PlushRules.gave_today(s, seat)
	_give_btn.visible = PlushRules.count(s, _sel) >= 2 and GameState.present_players().size() >= 2
	_give_btn.text = "Given today ♥" if given else "Give ♥"
	_give_btn.disabled = given or _give_wait > 0.0


func _stage_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_drag = true
			_press_at = e.position
			_moved = 0.0
		else:
			if _drag and _moved < TAP_PX and _toy != null:   # a tap, not a turn
				_toy.boop()
				CuteFx.sound(self, "squeak_" + _sel, "chirp", -6.0)
			_drag = false
	elif e is InputEventMouseMotion and _drag:
		_moved = maxf(_moved, (e.position - _press_at).length())
		_pivot.rotation.y += e.relative.x * 0.012


func _process(delta: float) -> void:
	if _toy != null and _stage_age < STAGE_WARM:
		_stage_age += 1
		_holder.visible = _stage_age < STAGE_WARM
	for id: String in _thumbs.keys():   # a sticker's picture landed: draw the card again, without the heart
		var t: ModelThumb = _thumbs[id]
		if not is_instance_valid(t) or t.texture != null:
			_thumbs.erase(id)
			if _cards.has(id):
				(_cards[id] as Control).queue_redraw()
	if not _drag:
		_pivot.rotation.y += delta * TURN
	if _fav_wait > 0.0:
		_fav_wait -= delta
		if _fav_wait <= 0.0:
			_fav_btn.disabled = false
	if _give_wait > 0.0:
		_give_wait -= delta
		if _give_wait <= 0.0:
			_show_friend()


func _on_give() -> void:
	var s: Dictionary = GameState.s
	var seat := GameState.my_seat()
	if _give_wait > 0.0 or PlushRules.gave_today(s, seat):
		return
	_give_wait = FAV_WAIT   # one request per press, like Carry me
	_give_btn.disabled = true
	GameState.request("plush_give", [PlushRules.gifts(s, seat), _sel])


func _on_fav() -> void:
	if _fav_wait > 0.0 or not PlushRules.owns(GameState.s, _sel):
		return
	var carrying := PlushRules.fav(GameState.s, GameState.my_seat()) == _sel
	_fav_wait = FAV_WAIT   # one request per press: the button stays down until the host answers
	_fav_btn.disabled = true
	GameState.request("plush_fav", ["" if carrying else _sel])


func _on_event(name: String, data: Dictionary) -> void:
	if name != "result" or int(data.get("peer", -1)) != Net.my_id():
		return
	if str(data.get("action", "")) == "plush_give":
		_give_wait = 0.0
		_show_friend()
	elif str(data.get("action", "")) == "plush_fav":
		_fav_wait = 0.0
		if str(data.get("result", "")) == "ok":
			CuteFx.sound(self, "heart_pop", "chime", -6.0)
		_fav_btn.disabled = false
