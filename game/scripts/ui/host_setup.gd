class_name HostSetup
extends Control
## The host screen, between the title menu's Host button and the game (user: "put all necessary there in that
## hosting screen ... game mode (more can be coming soon), then difficulty and such"): the game mode, the
## difficulty, and this PC's addresses with a Copy button each, so the partner can be sent the right one
## before the game starts (it used to sit in a corner of the game, over the minimap, and could not be copied).
## Start hosting emits `start` once (the button holds until the world answers); Back emits `back`.

signal start(mode: String, difficulty: String)
signal back

const ROSE := Color("ff7aa8")
## Net's static helpers (addresses), through its script so this screen also loads without the autoload.
const NetScript := preload("res://autoload/net.gd")

const MODES := [
	{"id": "campaign", "name": "Campaign", "blurb": "Run the store together through the towns, their nights and bosses.", "open": true},
	{"id": "endless", "name": "Endless", "blurb": "One town, nights that never stop getting harder.", "open": false},
	{"id": "daily", "name": "Daily challenge", "blurb": "The same night for everyone, a new one each day.", "open": false},
]

var mode := "campaign"
var difficulty := "normal"
var player_name := ""   # set before it enters the tree (the name typed last time); the field keeps it current
var _name_edit: LineEdit
var addresses: PackedStringArray = []   # set before it enters the tree; empty = read this PC's (Net.local_addresses)
var _started := false
var _start_btn: Button
var _mode_group := ButtonGroup.new()
var _diff_group := ButtonGroup.new()
var _diff_note: Label
var _copied: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UiKit.panel(UiKit.GOLD, Color(UiKit.PLUM, 0.96), 26)
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(UiKit.label("Host a game", 34, UiKit.GOLD))
	# The host's own name, shown to the partner over their head (NameRules).
	col.add_child(_heading("Your name (your partner sees it over your head)"))
	_name_edit = LineEdit.new()
	_name_edit.text = player_name
	_name_edit.placeholder_text = "Your name"
	_name_edit.max_length = NameRules.MAX_LEN
	_name_edit.custom_minimum_size = Vector2(0, 46)
	_name_edit.add_theme_font_size_override("font_size", 22)
	_name_edit.text_changed.connect(func(t: String) -> void:
		player_name = NameRules.clean(t)
		_refresh_start())
	col.add_child(_name_edit)

	col.add_child(_heading("Game mode"))
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	col.add_child(modes)
	for m in MODES:
		var b := _toggle(str(m.name) if m.open else "%s\n(coming soon)" % m.name, UiKit.GOLD, _mode_group)
		b.disabled = not m.open
		b.button_pressed = m.id == mode
		b.tooltip_text = str(m.blurb)
		b.pressed.connect(func() -> void: mode = str(m.id))
		modes.add_child(b)

	col.add_child(_heading("Difficulty"))
	var diffs := HBoxContainer.new()
	diffs.add_theme_constant_override("separation", 10)
	col.add_child(diffs)
	for d in DifficultyRules.ORDER:
		var b := _toggle(str(DifficultyRules.LEVELS[d].name), Color("8fd3c7"), _diff_group)
		b.button_pressed = d == difficulty
		b.pressed.connect(func() -> void:
			difficulty = d
			_diff_note.text = str(DifficultyRules.LEVELS[d].blurb))
		diffs.add_child(b)
	_diff_note = UiKit.label(str(DifficultyRules.LEVELS[difficulty].blurb), 16, UiKit.CREAM.darkened(0.15), false, true)
	col.add_child(_diff_note)

	col.add_child(_heading("Your address (your partner types it in Join)"))
	var ips := addresses if not addresses.is_empty() else NetScript.local_addresses()
	if ips.is_empty():
		col.add_child(UiKit.label("No network found. Connect this PC to Wi-Fi first.", 18, ROSE))
	# The first is this PC's real Wi-Fi/Ethernet address (Net.pick_lan); the rest are other adapters (WSL,
	# Hyper-V, VPN), which look the same but a partner usually cannot reach: smaller, under their own heading.
	for i in ips.size():
		if i == 1:
			col.add_child(_heading("Other adapters (only if the one above does not connect)"))
		col.add_child(_address_row(ips[i], 24 if i == 0 else 17))
	_copied = UiKit.label("", 16, Color("7ee081"))
	col.add_child(_copied)
	col.add_child(UiKit.label("On this PC: the Wi-Fi network set to Private, and Tindahan Nights allowed in the firewall when Windows asks. Port %d." % NetScript.DEFAULT_PORT,
		15, UiKit.CREAM.darkened(0.25), false, true))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(buttons)
	var back_btn := UiKit.button("Back", UiKit.CREAM, "md")
	back_btn.pressed.connect(func() -> void:
		if not _started:
			back.emit())
	buttons.add_child(back_btn)
	_start_btn = UiKit.button("Start hosting", UiKit.GOLD, "lg")
	_start_btn.pressed.connect(_on_start)
	buttons.add_child(_start_btn)
	_refresh_start()
	if is_inside_tree() and not NameRules.ok(player_name):
		_name_edit.grab_focus.call_deferred()


## Hosting needs a name: the button waits for one.
func _refresh_start() -> void:
	if _started or _start_btn == null:
		return
	_start_btn.disabled = not NameRules.ok(player_name)
	_start_btn.tooltip_text = "" if NameRules.ok(player_name) else "Type your name first."


## One start per press: the button holds (and says so) so a double click cannot host twice.
func _on_start() -> void:
	if _started or not NameRules.ok(player_name):
		return
	_started = true
	_start_btn.disabled = true
	_start_btn.text = "Starting..."
	start.emit(mode, difficulty)


## The world could not host (port busy): let the host try again.
func failed(reason: String) -> void:
	_started = false
	_start_btn.text = "Start hosting"
	_refresh_start()
	_copied.text = reason
	_copied.add_theme_color_override("font_color", ROSE)


func _address_row(ip: String, font: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var kind := NetScript.address_kind(ip)
	var tag := "Tailscale" if kind == "tailscale" else ("Same Wi-Fi" if font > 20 else "Adapter")
	var l := UiKit.label("%s   %s" % [tag, ip], font, UiKit.CREAM if font > 20 else UiKit.CREAM.darkened(0.2))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var copy := UiKit.button("Copy", Color("7ee081"), "md" if font > 20 else "sm")
	copy.pressed.connect(_copy.bind(ip))
	row.add_child(copy)
	return row


func _copy(ip: String) -> void:
	DisplayServer.clipboard_set(ip)
	_copied.text = "Copied %s. Paste it to your partner." % ip


func _heading(text: String) -> Label:
	return UiKit.label(text.to_upper(), 15, UiKit.GOLD.darkened(0.1))


func _toggle(text: String, color: Color, group: ButtonGroup) -> Button:
	var b := UiKit.button(text, color, "md")
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = Vector2(160, 54)
	# The picked one wears a gold outline (as Him / Her on the title), not just a pressed-in face.
	var on := (b.get_theme_stylebox("pressed") as TactileBox).duplicate() as TactileBox
	on.line = UiKit.GOLD
	on.line_width = 4
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	return b
