class_name PauseMenu
extends CanvasLayer
## Esc menu, full screen: a side panel of tabs (Resume, How to play, Campaign, Settings, Controls, Credits,
## Quit to title, Quit game) and the chosen page beside it, scrolling inside its own panel so nothing runs off
## the screen. Pauses the game only in solo (online play keeps running).

signal resume
signal quit_to_menu
signal tutorial_pressed

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const RED := Color("d8352f")

var _root: Control
var _page: VBoxContainer
var _scroll: ScrollContainer
var _tabs := {}          # tab name -> Button (the selected one is lit)
var _prev_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.06, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var phone := get_node_or_null("/root/Touch") != null and bool(get_node("/root/Touch").active)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14 if phone else 40)
	_root.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	margin.add_child(row)
	# Side panel: the tabs.
	var side := UiKit.panel(GOLD, PLUM, 14 if phone else 24)
	side.custom_minimum_size = Vector2(260 if phone else 300, 0)
	row.add_child(side)
	# (Scrolls on a short phone screen; on a PC it all fits.)
	var side_scroll := ScrollContainer.new()
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(side_scroll)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6 if phone else 10)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(tabs)
	tabs.add_child(_title("PAUSED"))
	tabs.add_child(_tab("Resume", GOLD, close, "play"))
	tabs.add_child(_tab("How to play", Color("8fd3c7"), func() -> void: tutorial_pressed.emit(), "book"))
	tabs.add_child(_tab("Campaign", Color("c9f2b0"), _campaign_page, "flag"))
	tabs.add_child(_tab("Our story", Color("ff9cc2"), _story_page, "heart"))
	tabs.add_child(_tab("Talaan", Color("c9b6ff"), _book_page, "book"))
	tabs.add_child(_tab("Settings", CREAM, _settings_page, "gear"))
	tabs.add_child(_tab("Controls", CREAM, _controls_page, "keys"))
	tabs.add_child(_tab("Credits", Color("ffb3c7"), _credits_page, "heart"))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	tabs.add_child(_tab("Quit to title", Color("e7a18f"), func() -> void:
		close()
		quit_to_menu.emit(), "door"))
	tabs.add_child(_tab("Quit game", RED.lightened(0.2), func() -> void:
		get_tree().paused = false
		var w := get_tree().current_scene
		if w and w.has_method("safe_quit"):
			w.safe_quit()
		else:
			get_tree().quit(), "power"))
	# The page: fills the rest of the screen and scrolls inside its panel.
	var body := UiKit.panel(GOLD, PLUM, 28)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 12)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_page)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		get_tree().paused = true
	_settings_page()


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = _prev_mouse
	resume.emit()


## Clear the page for tab `tab` (lit in the side panel) and scroll back to the top.
func _clear(tab := "") -> void:
	for c in _page.get_children():
		c.queue_free()
	_scroll.scroll_vertical = 0
	for t in _tabs:
		(_tabs[t] as Button).modulate = Color.WHITE if t == tab else Color(1, 1, 1, 0.62)


func _tab(t: String, c: Color, cb: Callable, icon := "") -> Button:
	var b := _btn(t, c, cb, icon)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs[t] = b
	return b


func _main_page() -> void:
	_settings_page()


func _campaign_page() -> void:
	_clear("Campaign")
	var s: Dictionary = get_tree().root.get_node("GameState").s
	_page.add_child(_title("CAMPAIGN"))
	var cur := CampaignRules.current(s)
	var active := CampaignRules.perk_summary(s)
	var chs := CampaignRules.chapters(s)
	_page.add_child(UiKit.label("Perks earned %d/%d:  %s" % [mini(cur, chs.size()), chs.size(),
		", ".join(active) if not active.is_empty() else "none yet (finish a chapter)"], 16, GOLD, false, true))
	for i in chs.size():
		var ch: Dictionary = chs[i]
		var done := i < cur
		var perk: Dictionary = CampaignRules.PERKS[ch.perk]
		var line := "%d. %s   %s" % [i + 1, ch.title, ("DONE   perk: %s, %s" % [perk.name, str(perk.text).left(1).to_lower() + str(perk.text).substr(1)]) if done else (
			"%d/%d" % [mini(CampaignRules.progress(s, ch.goal), int(ch.target)), ch.target] if i == cur else "perk: %s" % perk.name)]
		var l := UiKit.label(line, 17, Color("c9f2b0") if done else (GOLD if i == cur else CREAM.darkened(0.35)), false)
		_page.add_child(l)
		if i == cur:
			_page.add_child(UiKit.label("    " + CampaignRules.goal_text(ch) + "   reward ₱%d and the perk %s: %s" % [ch.reward, perk.name, perk.text], 15, CREAM, false))


func _story_page() -> void:
	_clear("Our story")
	StoryPage.fill(_page, self)


func _book_page() -> void:
	_clear("Talaan")
	BookPage.fill(_page, get_tree().root.get_node("GameState").s)


func _settings_page() -> void:
	_clear("Settings")
	var game := get_tree().root.get_node("Game")
	_page.add_child(_title("SETTINGS"))
	_page.add_child(_slider("Master volume", 0.0, 1.0, game.volume, func(v: float) -> void: game.volume = v, "speaker"))
	_page.add_child(_slider("Music", 0.0, 1.0, game.music_volume, func(v: float) -> void: game.music_volume = v, "note"))
	_page.add_child(_slider("Sound effects", 0.0, 1.0, game.sfx_volume, func(v: float) -> void: game.sfx_volume = v, "speaker"))
	var touch := _touch()
	if touch == null:
		_page.add_child(_slider("Mouse sensitivity", 0.3, 2.5, game.mouse_sens, func(v: float) -> void: game.mouse_sens = v, "mouse"))
		# The pointer changes when the menu closes (World._refresh_cursor runs then).
		_page.add_child(_toggle("Store: point and click (right mouse held turns)", game.store_click,
			func(on: bool) -> void: game.store_click = on, "mouse"))
	_page.add_child(_quality_picker(game))
	_page.add_child(_toggle("Minimap turns with you", game.minimap_rotate, func(on: bool) -> void: game.minimap_rotate = on, "map"))
	_page.add_child(_toggle("Screen shake", game.screen_shake, func(on: bool) -> void: game.screen_shake = on, "screen"))
	if touch == null:
		_page.add_child(_toggle("Fullscreen", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,
			func(on: bool) -> void: game.fullscreen = on, "screen"))
		return
	# A phone: the touch controls' own settings (Touch saves each one as it changes).
	_page.add_child(_title("TOUCH CONTROLS"))
	_page.add_child(_btn("Edit touch controls (move, resize)", GOLD, _edit_touch_controls, "gear"))
	_page.add_child(_toggle("Left-handed", touch.left_handed, func(on: bool) -> void: touch.left_handed = on, "keys"))
	_page.add_child(_slider("Button size", 0.7, 1.5, touch.control_size, func(v: float) -> void: touch.control_size = v, "keys"))
	_page.add_child(_slider("See-through", 0.25, 1.0, touch.opacity, func(v: float) -> void: touch.opacity = v, "screen"))
	_page.add_child(_slider("Look speed (first person)", 0.3, 3.0, touch.look_sens, func(v: float) -> void: touch.look_sens = v, "mouse"))
	_page.add_child(_toggle("Vibration", touch.vibration, func(on: bool) -> void: touch.vibration = on, "power"))
	_page.add_child(_toggle("Smooth 60 fps (off: 30, saves battery)", touch.fps_cap == 60,
		func(on: bool) -> void: touch.fps_cap = 60 if on else 30, "play"))
	_page.add_child(_ui_size_picker(touch))


## The Touch autoload when the phone controls are on, else null.
func _touch() -> Node:
	var t := get_node_or_null("/root/Touch")
	return t if t != null and t.active else null


## The layout editor over the game; this menu steps aside until Done.
func _edit_touch_controls() -> void:
	var t := _touch()
	if t == null:
		return
	_root.visible = false
	t.open_layout_editor(func() -> void: _root.visible = true)


## Text size on a phone: Small / Medium / Large (redraws the whole UI at once).
func _ui_size_picker(touch: Node) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(UiKit.label("Text and menu size", 17, CREAM, false))
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	box.add_child(btns)
	for i in 3:
		var b := UiKit.button(["Small", "Medium", "Large"][i], GOLD if i == int(touch.ui_size) else UiKit.MUTED, "sm")
		b.custom_minimum_size = Vector2(110, 44)
		b.pressed.connect(func() -> void:
			touch.ui_size = i
			_settings_page())
		btns.add_child(b)
	return box


## Credits: who made it, the engine and the fonts, with their full license texts (scrolls).
func _credits_page() -> void:
	_clear("Credits")
	_page.add_child(_title("CREDITS"))
	var l := Label.new()
	l.text = Credits.text()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", CREAM)
	_page.add_child(l)


## Every key, grouped by what you are doing so they never mix (user: "group them so they dont mix
## together"): [group title, icon, accent, [[key, action], ...]]. Each key is listed once.
## The same page on a phone: what the on-screen controls do.
const TOUCH_GROUPS := [
	["Move & look", "map", Color("7ee081"), [["Left thumb", "Move. Push to the edge of the ring to run."],
		["Right side", "Drag to turn the view; two fingers pinch to zoom."], ["USE", "Talk, take, serve, revive (hold)."],
		["JUMP / dash", "The buttons round the fire button."]]],
	["Fight", "pistol", Color("ff8a5b"), [["FIRE", "Hold: locks on the nearest creature and shoots."],
		["Drag FIRE", "The bullet leans: aim by hand."], ["Gun", "Bottom middle: pick a gun from the half circle."],
		["Skills", "Heal, melee, slipper, kidlat: they shade while they recharge."],
		["USE at night", "Shows to revive, climb the ladder or pat."]]],
	["Build", "build", Color("ffd166"), [["Build mode", "The button at the bottom."], ["A pad", "Tap a glowing pad: pick a tower."],
		["A tower", "Tap it: upgrade, evolve, target, sell."], ["Open ground", "Tap it to close the panel."]]],
	["Menus", "gear", Color("bfe3ef"), [["•••", "More: ride, pets, treats, inventory, speed..."], ["II", "Pause. The Back gesture too."],
		["Minimap", "Tap it for the big map."], ["Settings", "Edit touch controls: move and resize any button."],
		["Hold a button", "Keep a finger on it to read more."]]],
]

const CONTROL_GROUPS := [
	["Move & interact", "map", Color("7ee081"), [["W A S D", "Move"], ["Shift", "Run (hold)"], ["C", "Dash"],
		["Space", "Jump"], ["F", "Interact, revive a partner (hold)"], ["X", "Ride"], ["T", "First person (night, forest)"]]],
	["Fight", "pistol", Color("ff8a5b"), [["Mouse", "Aim / look"], ["Left click", "Shoot / use"], ["R", "Reload"],
		["1 - 4", "Switch gun"], ["Right mouse (hold)", "Lock on (third person)"], ["Ctrl", "Lock on (first person)"], ["Tab", "Next target"], ["V", "Walis sweep"], ["H", "Heal pulse"]]],
	["Night & towers", "build", GOLD, [["N", "Start the night / call the next wave"], ["B", "Build mode"],
		["1 - 5", "Pick a tower (in build mode)"], ["J", "Fight at 2x speed"], ["O", "Armory: towers, guns, gear"], ["I", "Inventory: chest finds (the Armory button is in it)"]]],
	["Store & pets", "heart", Color("ff9cc2"), [["G", "Shutter the window"], ["Y", "Call your pets"],
		["Z", "Throw a ball (pets fetch, outside)"], ["K", "Hold up a pet treat"], ["P", "Pick up / put down a pet"],
		["Right click", "Pet panel (in the store)"]]],
	["Camera & screen", "screen", Color("8fd3ff"), [["Q / E", "Rotate camera"], ["Middle drag", "Turn and tilt camera"],
		["Wheel", "Zoom"], ["M", "Map"], ["Esc", "Pause"], ["F2 / F3", "FPS counter / graphics quality"]]],
]


## The controls, one card per group (CONTROL_GROUPS), two cards a row.
func _controls_page() -> void:
	_clear("Controls")
	_page.add_child(_title("CONTROLS"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	for g in (TOUCH_GROUPS if _touch() != null else CONTROL_GROUPS):
		grid.add_child(_control_card(g[0], g[1], g[2], g[3]))
	_page.add_child(grid)
	if _touch() != null:
		_page.add_child(_btn("Edit touch controls (move, resize)", GOLD, _edit_touch_controls, "gear"))


func _control_card(title: String, icon: String, accent: Color, rows: Array) -> Control:
	var card := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(PLUM.lightened(0.08), 0.95)
	cs.border_color = Color(accent, 0.55)
	cs.set_border_width_all(2)
	cs.set_corner_radius_all(12)
	cs.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", cs)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var ic := UiKit.IconRect.new()
	ic.kind = icon
	ic.color = accent
	ic.custom_minimum_size = Vector2(22, 22)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ic)
	var hl := Label.new()
	hl.text = title.to_upper()
	hl.add_theme_font_size_override("font_size", 18)
	hl.add_theme_color_override("font_color", accent)
	head.add_child(hl)
	v.add_child(head)
	var rows_grid := GridContainer.new()
	rows_grid.columns = 2
	rows_grid.add_theme_constant_override("h_separation", 12)
	rows_grid.add_theme_constant_override("v_separation", 5)
	for row in rows:
		var key := PanelContainer.new()
		var ks := StyleBoxFlat.new()
		ks.bg_color = accent
		ks.set_corner_radius_all(5)
		ks.border_color = accent.darkened(0.4)
		ks.border_width_bottom = 3
		ks.content_margin_left = 8
		ks.content_margin_right = 8
		key.add_theme_stylebox_override("panel", ks)
		key.custom_minimum_size = Vector2(104, 0)
		var kl := Label.new()
		kl.text = row[0]
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 15)
		kl.add_theme_color_override("font_color", PLUM)
		key.add_child(kl)
		rows_grid.add_child(key)
		var l := Label.new()
		l.text = row[1]
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", CREAM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(200, 0)
		rows_grid.add_child(l)
	v.add_child(rows_grid)
	return card


func _title(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", GOLD)
	return l


func _slider(label: String, lo: float, hi: float, value: float, on_change: Callable, icon := "") -> Control:
	var box := VBoxContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if icon != "":
		var ic := UiKit.IconRect.new()
		ic.kind = icon
		ic.color = GOLD
		ic.custom_minimum_size = Vector2(20, 20)
		row.add_child(ic)
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", CREAM)
	row.add_child(l)
	box.add_child(row)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(380, 44 if _touch() != null else 24)   # a thumb needs a taller grip
	s.value_changed.connect(on_change)
	box.add_child(s)
	return box


## Graphics: four levels side by side (the chosen one gold), with a line saying what it trades. Applies
## at once to the running scene and is saved.
func _quality_picker(game: Node) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var ic := UiKit.IconRect.new()
	ic.kind = "screen"
	ic.color = GOLD
	ic.custom_minimum_size = Vector2(20, 20)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := Label.new()
	l.text = "Graphics" if _touch() != null else "Graphics (F3 to try)"
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", CREAM)
	row.add_child(l)
	box.add_child(row)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	box.add_child(btns)
	var hint := UiKit.label(GraphicsQuality.HINTS[int(game.quality)], 14, CREAM.darkened(0.3), false)
	for i in GraphicsQuality.NAMES.size():
		var b := UiKit.button(GraphicsQuality.NAMES[i], GOLD if i == int(game.quality) else UiKit.MUTED, "sm")
		b.custom_minimum_size.x = 92
		b.pressed.connect(func() -> void:
			game.quality = i
			var w := get_tree().current_scene
			if w and w.has_method("set_quality"):
				w.set_quality(i)
			_settings_page())   # redraw so the gold moves
		btns.add_child(b)
	box.add_child(hint)
	return box


## A settings on/off switch in the menu style, with a gold icon at the left.
func _toggle(t: String, on: bool, cb: Callable, icon := "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if icon != "":
		var ic := UiKit.IconRect.new()
		ic.kind = icon
		ic.color = GOLD
		ic.custom_minimum_size = Vector2(20, 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
	var c := CheckButton.new()
	c.text = t
	c.button_pressed = on
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_font_size_override("font_size", 18)
	c.add_theme_color_override("font_color", CREAM)
	c.add_theme_color_override("font_hover_color", GOLD)
	c.add_theme_color_override("font_pressed_color", CREAM)
	c.toggled.connect(cb)
	row.add_child(c)
	return row


func _btn(t: String, c: Color, cb: Callable, icon := "") -> Button:
	var b := UiKit.button(t, c, "md")
	b.pressed.connect(cb)
	if icon != "":
		UiKit.add_icon(b, icon)
	return b