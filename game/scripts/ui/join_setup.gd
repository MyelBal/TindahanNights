class_name JoinSetup
extends Control
## The join screen, between the title menu's Join button and the game (user: "it will be prompted to ask when
## she click join"): your name (NameRules) and the host's invite code (online) or address (same Wi-Fi, Tailscale). Join emits `join` once; the button holds
## until the world answers (failed() lets the player try again). Back emits `back`.

signal join(address: String, player_name: String)
signal back

## Net's constants, through its script so this screen also loads without the autoload (as HostSetup).
const NetScript := preload("res://autoload/net.gd")

const ROSE := Color("ff7aa8")

var player_name := ""   # set before it enters the tree: the name typed last time
var address := ""       # set before it enters the tree: the address typed last time
var _started := false
var _name_edit: LineEdit
var _addr_edit: LineEdit
var _join_btn: Button
var _note: Label
## Version 1 (Net.LAN_ONLY): the games found on this Wi-Fi, one button each (LanBeacon asks every second).
var lan_only: bool = NetScript.LAN_ONLY   # set before it enters the tree
var _beacon: LanBeacon
var _found: VBoxContainer
var _search: Label
var _search_t := 0.0
var _scroll: ScrollContainer
var _col: VBoxContainer
var _buttons: HBoxContainer
## Room kept above and below the panel; past this it scrolls (a phone held sideways is short).
const FIT_MARGIN := 48.0
## Nothing found for this long: say why that happens and what to do.
const HELP_AFTER_SEC := 6.0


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
	var panel := UiKit.panel(ROSE, Color(UiKit.PLUM, 0.96), 26)
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	# Back / Join stay under the scroll, always in reach (as HostSetup).
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(_scroll)
	var col := VBoxContainer.new()
	_col = col
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	_scroll.add_child(col)
	col.add_child(UiKit.label("Join your partner", 34, ROSE))
	col.add_child(_heading("Your name (your partner sees it over your head)"))
	_name_edit = _field(player_name, "Your name", NameRules.MAX_LEN)
	col.add_child(_name_edit)
	if lan_only:
		# Last time's address from another network (an invite code, Tailscale) cannot work here: start empty.
		var last: Dictionary = NetScript.parse_address(address)
		if not last.get("ok", false) or NetScript.address_kind(str(last.host)) != "lan":
			address = ""
		col.add_child(_heading("Games on this Wi-Fi"))
		_found = VBoxContainer.new()
		_found.add_theme_constant_override("separation", 8)
		col.add_child(_found)
		_search = UiKit.label("", 16, UiKit.CREAM.darkened(0.15), false, true)
		col.add_child(_search)
		col.add_child(_heading("Or type the address on their Host screen"))
		_addr_edit = _field(address, "e.g. 192.168.1.20", 64)
	else:
		col.add_child(_heading("Invite code or address (on their Host screen, with a Copy button)"))
		_addr_edit = _field(address, "e.g. K7QM-2D9X-4HRT-0BCA or 192.168.1.20", 64)
	col.add_child(_addr_edit)
	_note = UiKit.label("", 16, UiKit.CREAM.darkened(0.15), false, true)
	col.add_child(_note)
	if not lan_only:
		# Round 6: which side can host is decided by the internet line, not by the player; say it here too.
		col.add_child(UiKit.label("Who hosts? The one whose Host screen shows an invite code. If neither does, both "
			+ "install Tailscale (free), sign in to the same account, and join the host's Tailscale address.",
			15, UiKit.CREAM.darkened(0.25), false, true))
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
	_join_btn = UiKit.button("Join", ROSE, "lg")
	_join_btn.pressed.connect(_on_join)
	buttons.add_child(_join_btn)
	_name_edit.text_changed.connect(func(_t: String) -> void: _refresh())
	_addr_edit.text_changed.connect(func(_t: String) -> void: _refresh())
	_name_edit.text_submitted.connect(func(_t: String) -> void: _addr_edit.grab_focus())
	_addr_edit.text_submitted.connect(func(_t: String) -> void: _on_join())
	_refresh()
	col.minimum_size_changed.connect(_fit)
	_fit()
	if lan_only:
		_beacon = LanBeacon.new()
		add_child(_beacon)
		_beacon.changed.connect(_list_found)
		_beacon.find()
		_list_found()
	if is_inside_tree() and not _phone():   # a phone would pop its keyboard over the list
		(_name_edit if not NameRules.ok(player_name) else _addr_edit).grab_focus.call_deferred()


## As tall as the content, up to the screen less FIT_MARGIN; past that it scrolls (as HostSetup).
func _fit() -> void:
	var room := INF
	if is_inside_tree():
		room = get_viewport_rect().size.y - FIT_MARGIN - _buttons.get_combined_minimum_size().y - 12.0
	_scroll.custom_minimum_size.y = minf(_col.get_combined_minimum_size().y, room)


func _process(delta: float) -> void:
	if _search == null or _beacon == null:
		return
	_search_t += delta
	if not _beacon.hosts.is_empty():
		_search.text = ""
	elif _search_t < HELP_AFTER_SEC:
		_search.text = "Looking for your partner's game" + ".".repeat(1 + int(_search_t * 2.0) % 3)
	else:
		_search.text = "Not here yet? Your partner presses Start hosting first. Both must be on the same Wi-Fi " \
			+ "(or one's phone hotspot). Guest Wi-Fi and some routers keep devices apart: use a hotspot then." \
			+ ("" if _phone() else " On a PC, allow Tindahan Nights in the Windows firewall.")


## One button per game found: the host's name and day. Another version cannot play with this one, so its
## button says so and stays off.
func _list_found() -> void:
	if _found == null:
		return
	for c in _found.get_children():
		c.queue_free()
	var keys := _beacon.hosts.keys()
	keys.sort()
	for k in keys:
		var h: Dictionary = _beacon.hosts[k]
		var who := str(h.name) if str(h.name) != "" else "Your partner"
		var text := "%s   Day %d" % [who, int(h.day)] if int(h.day) > 0 else "%s   new game" % who
		if not h.same_version:
			text += "   (version %s: update both to the same)" % h.version
		var b := UiKit.button(text, ROSE if h.same_version else UiKit.CREAM.darkened(0.3), "md")
		b.disabled = not h.same_version or _started
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(_join_found.bind(LanRules.address_for(h, NetScript.DEFAULT_PORT)))
		_found.add_child(b)


## A found game tapped: its address goes in the box and the join starts (once a name is typed).
func _join_found(addr: String) -> void:
	if _started:
		return
	_addr_edit.text = addr
	_refresh()
	if NameRules.ok(_name_edit.text):
		_on_join()
	else:
		if is_inside_tree():
			_name_edit.grab_focus()


static func _phone() -> bool:
	return OS.has_feature("android") or OS.has_feature("ios")


## Join needs a name and an address; a hint says which is missing.
func _refresh() -> void:
	if _started:
		return
	var has_name := NameRules.ok(_name_edit.text)
	var has_addr := _addr_edit.text.strip_edges() != ""
	_join_btn.disabled = not (has_name and has_addr)
	if not has_name:
		_note.text = "Type your name first."
	elif not has_addr:
		_note.text = "Tap your partner's game above, or type its address." if lan_only \
			else "Paste the invite code or address your partner sent you."
	else:
		_note.text = ""
	_note.add_theme_color_override("font_color", UiKit.CREAM.darkened(0.15))


## One join per press: the button holds (and says so) so a double click cannot connect twice.
func _on_join() -> void:
	if _started or _join_btn.disabled:
		return
	_started = true
	_join_btn.disabled = true
	_join_btn.text = "Joining..."
	_list_found()   # the found games' buttons hold too
	join.emit(_addr_edit.text.strip_edges(), NameRules.clean(_name_edit.text))


## The world could not join (bad address, no host there): let the player fix it and try again.
func failed(reason: String) -> void:
	_started = false
	_join_btn.text = "Join"
	_list_found()
	_refresh()
	_note.text = reason
	_note.add_theme_color_override("font_color", ROSE)


func _field(text: String, hint: String, max_len: int) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.max_length = max_len
	e.custom_minimum_size = Vector2(0, 48)
	e.add_theme_font_size_override("font_size", 22)
	return e


func _heading(text: String) -> Label:
	return UiKit.label(text.to_upper(), 15, UiKit.GOLD.darkened(0.1))
