class_name HostSetup
extends Control
## The host screen, between the title menu's Host button and the game (user: "put all necessary there in that
## hosting screen ... game mode (more can be coming soon), then difficulty and such"): the game mode, the
## difficulty, and this PC's addresses with a Copy button each, so the partner can be sent the right one
## before the game starts (it used to sit in a corner of the game, over the minimap, and could not be copied).
## Start hosting emits `start` once (the button holds until the world answers); Back emits `back`.
## Play online (user: "making this available online not just LAN"): the router's answer (Net.online) and the
## invite code to copy, or what to do when the router cannot open the game to the internet (set_online).

signal start(mode: String, difficulty: String)
signal back

const ROSE := Color("ff7aa8")
## Room kept above and below the panel (its own margins and shadow, and some air): past this it scrolls.
const FIT_MARGIN := 120.0
## Net's static helpers (addresses), through its script so this screen also loads without the autoload.
const NetScript := preload("res://autoload/net.gd")

const MODES := [
	{"id": "campaign", "name": "Campaign", "blurb": "Run the store together through the towns, their nights and bosses.", "open": true},
	{"id": "siege", "name": "Endless Siege", "blurb": "No store, no mornings: waves until you fall. Ten minutes, one score.", "open": true},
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
var _mode_note: Label
var _copied: Label
## Set before it enters the tree, then through set_online(): Net.online ({state, external_ip}) and the code.
var online := {}
var invite_code := ""
## Version 1 plays on one network (Net.LAN_ONLY): no online part, LAN addresses only. Set before it enters the
## tree (the tests build the online screen too).
var lan_only: bool = NetScript.LAN_ONLY
var _online_note: Label
var _code_row: HBoxContainer
var _code_label: Label
var _scroll: ScrollContainer
var _col: VBoxContainer
var _buttons: HBoxContainer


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
	# Taller than the screen (other adapters unfolded) scrolls inside the panel instead of running off it.
	# Back / Start hosting stay under the scroll, always in reach (a phone held sideways shows half the form).
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)
	var col := VBoxContainer.new()
	_col = col
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	_scroll.add_child(col)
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
		b.pressed.connect(func() -> void:
			mode = str(m.id)
			_mode_note.text = str(m.blurb))   # a phone has no tooltips
		modes.add_child(b)
	_mode_note = UiKit.label(str(MODES[0].blurb), 16, UiKit.CREAM.darkened(0.15), false, true)
	col.add_child(_mode_note)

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

	if lan_only:
		# Version 1: one network. The partner's Join screen lists this game by itself (LanBeacon); the address
		# is the fallback when the network keeps devices apart.
		col.add_child(_heading("Same Wi-Fi or hotspot"))
		col.add_child(UiKit.label("Your partner's Join screen finds this game by itself. If it does not show "
			+ "there, they type this address:", 16, UiKit.CREAM.darkened(0.15), false, true))
	else:
		col.add_child(_heading("Your address (your partner types it in Join)"))
	var ips := addresses if not addresses.is_empty() else NetScript.local_addresses()
	if lan_only:
		ips = PackedStringArray(Array(ips).filter(func(ip: String) -> bool: return NetScript.address_kind(ip) == "lan"))
	if ips.is_empty():
		col.add_child(UiKit.label("No Wi-Fi found. Connect this %s to Wi-Fi, or to your partner's hotspot, first."
			% ("phone" if _phone() else "PC"), 18, ROSE, false, true))
	# The first is this PC's real Wi-Fi/Ethernet address (Net.pick_lan), and a Tailscale one is what a partner in
	# another house types when the router cannot open the game. The rest are virtual adapters (WSL, Hyper-V),
	# which look the same but a partner usually cannot reach: folded behind a button so the screen fits.
	var others: PackedStringArray = []
	for i in ips.size():
		if i == 0 or NetScript.address_kind(ips[i]) == "tailscale":
			col.add_child(_address_row(ips[i], 24 if i == 0 else 20))
		else:
			others.append(ips[i])
	if not others.is_empty():
		var fold := VBoxContainer.new()
		fold.visible = false
		fold.add_child(_heading("Other adapters (only if the one above does not connect)"))
		for ip in others:
			fold.add_child(_address_row(ip, 17))
		var show_text := "Show other adapters (%d)" % others.size()
		var toggle := UiKit.button(show_text, UiKit.CREAM, "sm")
		toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		toggle.pressed.connect(func() -> void:
			fold.visible = not fold.visible
			toggle.text = "Hide other adapters" if fold.visible else show_text)
		col.add_child(toggle)
		col.add_child(fold)

	if not lan_only:
		_build_online(col)
	_copied = UiKit.label("", 16, Color("7ee081"))
	col.add_child(_copied)
	col.add_child(UiKit.label(_network_tip(), 15, UiKit.CREAM.darkened(0.25), false, true))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	outer.add_child(buttons)
	_buttons = buttons
	var back_btn := UiKit.button("Back", UiKit.CREAM, "md")
	back_btn.pressed.connect(func() -> void:
		if not _started:
			back.emit())
	buttons.add_child(back_btn)
	_start_btn = UiKit.button("Start hosting", UiKit.GOLD, "lg")
	_start_btn.pressed.connect(_on_start)
	buttons.add_child(_start_btn)
	_refresh_start()
	col.minimum_size_changed.connect(_fit)
	_fit()
	if is_inside_tree() and not NameRules.ok(player_name):
		_name_edit.grab_focus.call_deferred()


## Play online (not in version 1, Net.LAN_ONLY): the invite code and what the router said.
func _build_online(col: VBoxContainer) -> void:
	col.add_child(_heading("Play online (your partner is in another house)"))
	_code_row = HBoxContainer.new()
	_code_row.add_theme_constant_override("separation", 12)
	_code_label = UiKit.label("", 24, UiKit.CREAM)
	_code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_row.add_child(_code_label)
	var copy_code := UiKit.button("Copy", Color("7ee081"), "md")
	copy_code.pressed.connect(func() -> void:
		if invite_code != "":
			_copy(invite_code))
	_code_row.add_child(copy_code)
	col.add_child(_code_row)
	_online_note = UiKit.label("", 16, UiKit.CREAM.darkened(0.15), false, true)
	col.add_child(_online_note)
	_refresh_online()


## The network help under the addresses: Windows asks about its firewall; a phone has none to set.
func _network_tip() -> String:
	if _phone():
		return "Both on the same Wi-Fi, or one turns on their phone's hotspot and the other joins it."
	return ("On this PC: the Wi-Fi network set to Private, and Tindahan Nights allowed in the firewall when "
		+ "Windows asks (UDP ports %d and %d).") % [NetScript.DEFAULT_PORT, LanRules.LAN_PORT]


static func _phone() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


## As tall as the content, up to the screen less FIT_MARGIN; past that the content scrolls. A ScrollContainer
## takes no height from its content, so it is set here whenever the content's size changes.
func _fit() -> void:
	var room := INF
	if is_inside_tree():
		var h := get_viewport_rect().size.y
		# A short screen (a phone's sideways canvas) keeps less air around the panel.
		room = h - (FIT_MARGIN if h > 700.0 else 48.0) - _buttons.get_combined_minimum_size().y - 12.0
	_scroll.custom_minimum_size.y = minf(_col.get_combined_minimum_size().y, room)


## The router answered (or the code changed): show the code, or why there is none and what to do.
func set_online(info: Dictionary, code: String) -> void:
	online = info
	invite_code = code
	_refresh_online()


func _refresh_online() -> void:
	if _online_note == null:
		return   # not built yet: _ready() shows what was set
	_code_row.visible = invite_code != ""
	_code_label.text = "Invite code   %s" % invite_code
	_online_note.text = online_message(str(online.get("state", "")), invite_code != "")


## What the Host screen says for each router answer (PortOpener states): first whether this PC can host for a
## partner in another house, then what to do (user test 2026-11-27 round 6: "say plainly which side can host").
## There is no relay server (the game stays free), so a PC that cannot be reached cannot host over the internet;
## the partner hosts instead, or both use Tailscale (free), whose relay plays with a short freeze now and then.
## Unknown states read as "could not check" rather than promising a code that will not work.
static func online_message(state: String, has_code: bool) -> String:
	const OTHER_WAYS := "If it does not work, ask your partner to host instead, or both install Tailscale (free), " \
		+ "sign in to the same account, and your partner types your Tailscale address."
	match state:
		"checking":
			return "Asking your router to open the game to the internet..."
		"open":
			return "You can host online. Send this code to your partner; they paste it in Join. It changes every time you host."
		"refused":
			var how := "In the router's settings, forward UDP port %d to this PC" % NetScript.DEFAULT_PORT
			return ("Your router would not open the game by itself. %s, then send the code. %s" % [how, OTHER_WAYS]) \
				if has_code else ("Your router would not open the game by itself. %s. %s" % [how, OTHER_WAYS])
		"cgnat":
			return "This PC cannot host online: your internet provider shares one address with other homes, so a " \
				+ "partner in another house cannot reach it. Ask your partner to host (it works if their Host screen " \
				+ "shows an invite code), or both install Tailscale (free), sign in to the same account, and your " \
				+ "partner types your Tailscale address. Same Wi-Fi works either way."
		"no_router":
			return "Your router did not answer (UPnP may be off in its settings), so this PC may not be reachable " \
				+ "online. Turn UPnP on and host again. " + OTHER_WAYS + " Same Wi-Fi works either way."
	return "Could not check the internet connection. Same Wi-Fi and Tailscale still work. " + OTHER_WAYS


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
