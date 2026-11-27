class_name JoinSetup
extends Control
## The join screen, between the title menu's Join button and the game (user: "it will be prompted to ask when
## she click join"): your name (NameRules) and the host's invite code (online) or address (same Wi-Fi, Tailscale). Join emits `join` once; the button holds
## until the world answers (failed() lets the player try again). Back emits `back`.

signal join(address: String, player_name: String)
signal back

const ROSE := Color("ff7aa8")

var player_name := ""   # set before it enters the tree: the name typed last time
var address := ""       # set before it enters the tree: the address typed last time
var _started := false
var _name_edit: LineEdit
var _addr_edit: LineEdit
var _join_btn: Button
var _note: Label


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
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(UiKit.label("Join your partner", 34, ROSE))
	col.add_child(_heading("Your name (your partner sees it over your head)"))
	_name_edit = _field(player_name, "Your name", NameRules.MAX_LEN)
	col.add_child(_name_edit)
	col.add_child(_heading("Invite code or address (on their Host screen, with a Copy button)"))
	_addr_edit = _field(address, "e.g. K7QM-2D9X-4HRT-0BCA or 192.168.1.20", 64)
	col.add_child(_addr_edit)
	_note = UiKit.label("", 16, UiKit.CREAM.darkened(0.15), false, true)
	col.add_child(_note)
	# Round 6: which side can host is decided by the internet line, not by the player; say it here too.
	col.add_child(UiKit.label("Who hosts? The one whose Host screen shows an invite code. If neither does, both "
		+ "install Tailscale (free), sign in to the same account, and join the host's Tailscale address.",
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
	_join_btn = UiKit.button("Join", ROSE, "lg")
	_join_btn.pressed.connect(_on_join)
	buttons.add_child(_join_btn)
	_name_edit.text_changed.connect(func(_t: String) -> void: _refresh())
	_addr_edit.text_changed.connect(func(_t: String) -> void: _refresh())
	_name_edit.text_submitted.connect(func(_t: String) -> void: _addr_edit.grab_focus())
	_addr_edit.text_submitted.connect(func(_t: String) -> void: _on_join())
	_refresh()
	if is_inside_tree():
		(_name_edit if not NameRules.ok(player_name) else _addr_edit).grab_focus.call_deferred()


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
		_note.text = "Paste the invite code or address your partner sent you."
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
	join.emit(_addr_edit.text.strip_edges(), NameRules.clean(_name_edit.text))


## The world could not join (bad address, no host there): let the player fix it and try again.
func failed(reason: String) -> void:
	_started = false
	_join_btn.text = "Join"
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
