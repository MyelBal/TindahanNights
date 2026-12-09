class_name DevPanel
extends CanvasLayer
## The command center (developer mode, DevMode). On the title: open any December night, solo or hosted, on the
## dev save (DevRules.SAVE). In a game: a DEV button and a quick Skip for what is on screen (the day, the night,
## the morning, a memory or chapter); the panel also calls a boss in, adds coins and lists what every night
## brings. The game's buttons act on the host only: a partner's game shows the list and says so.

signal jump(day: int, night: bool, host: bool)
signal action(name: String, arg: String)
## The in-game panel opened or closed: the world gives the cursor and the phone controls back.
signal shown(open: bool)

const PURPLE := Color("c58bff")
const ROSE := Color("ff8fb1")
## Where the DEV button sits: the left edge, under the minimap and the goal line on a phone.
const BAR_Y := 0.30

var in_game := false
var _day := 1
var _panel: PanelContainer
var _quick: Button
var _clear: Button
var _cheat: Button
var _state: Label
var _days: Array[Button] = []


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS   # its buttons work while it holds a solo game paused
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	if in_game:
		var bar := HBoxContainer.new()
		bar.add_theme_constant_override("separation", 8)
		bar.anchor_top = BAR_Y
		bar.anchor_bottom = BAR_Y
		bar.offset_left = 12
		root.add_child(bar)
		var dev := UiKit.button("DEV", PURPLE, "sm")
		dev.pressed.connect(toggle)
		bar.add_child(dev)
		_quick = UiKit.button("", UiKit.GOLD, "sm")
		_quick.visible = false
		_quick.pressed.connect(func() -> void: action.emit("skip", ""))
		bar.add_child(_quick)
		_clear = UiKit.button("Clear wave", ROSE, "sm")
		_clear.visible = false
		_clear.pressed.connect(func() -> void: action.emit("clear", ""))
		bar.add_child(_clear)
	_panel = UiKit.panel(UiKit.GOLD, Color(UiKit.PLUM, 0.97), 18)
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 40
	_panel.offset_top = 24
	_panel.offset_right = -40
	_panel.offset_bottom = -24
	root.add_child(_panel)
	_build()
	_panel.visible = not in_game


func toggle() -> void:
	_show(not _panel.visible)


## F10 on a PC: the panel without freeing the mouse first.
func _unhandled_input(event: InputEvent) -> void:
	if in_game and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		toggle()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _panel.visible


func _show(on: bool) -> void:
	_panel.visible = on
	shown.emit(on)


func _process(_d: float) -> void:
	if not in_game:
		return
	var s: Dictionary = GameState.s
	var phase := str(s.get("phase", ""))
	var t := DevRules.skip_label(phase)
	_quick.visible = t != "" and GameState.is_host()
	_clear.visible = phase == "night" and GameState.is_host()
	if _quick.text != t:
		_quick.text = t
	if _panel.visible:
		_state.text = "December %d  ·  %s  ·  ₱%d" % [int(s.get("day", 1)), phase, int(s.get("money", 0))]
		if _cheat:
			_cheat.text = "%d damage: %s" % [DevRules.CHEAT_DAMAGE, "ON" if GameState.dev_damage else "OFF"]


func _build() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	var title := UiKit.label("Command center", 26, UiKit.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := UiKit.button("Close", Color("e7a18f"), "sm")
	close.pressed.connect(func() -> void:
		if in_game:
			_show(false)
		else:
			queue_free())
	head.add_child(close)
	v.add_child(head)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	sc.add_child(body)
	if in_game:
		_game_controls(body)
	else:
		_title_controls(body)
	body.add_child(UiKit.label("THE MONTH, NIGHT BY NIGHT (every act on time)", 16, UiKit.MUTED.lightened(0.3), false))
	for row in DevRules.calendar(DevRules.memory_titles()):
		body.add_child(_row(row))


## The title: pick a date, then open it at the morning or at nightfall, solo or hosting.
func _title_controls(body: VBoxContainer) -> void:
	body.add_child(UiKit.label("Open a day (its own dev save; your real save is never touched)", 18, UiKit.CREAM, false, true))
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for n in range(1, DevRules.LAST_DAY + 1):
		# Boss nights gold: the act boss comes with that night's last wave.
		var b := UiKit.button(str(n), UiKit.GOLD if not CampaignRules.bosses_on_time(n).is_empty() else UiKit.CREAM, "sm")
		b.custom_minimum_size.x = 52
		b.toggle_mode = true
		b.button_pressed = n == _day
		b.pressed.connect(_pick_day.bind(n))
		_days.append(b)
		grid.add_child(b)
	body.add_child(grid)
	var go := HFlowContainer.new()
	go.add_theme_constant_override("h_separation", 8)
	go.add_theme_constant_override("v_separation", 8)
	for spec in [["Solo: morning", false, false, UiKit.CREAM], ["Solo: night", true, false, PURPLE],
			["Host: morning", false, true, UiKit.GOLD], ["Host: night", true, true, ROSE]]:
		var b := UiKit.button(str(spec[0]), spec[3], "md")
		b.pressed.connect(func() -> void: jump.emit(_day, bool(spec[1]), bool(spec[2])))
		go.add_child(b)
	body.add_child(go)


func _pick_day(n: int) -> void:
	_day = n
	for i in _days.size():
		_days[i].set_pressed_no_signal(i + 1 == n)


## In a game: what is on screen now, the skips, a boss, coins.
func _game_controls(body: VBoxContainer) -> void:
	_state = UiKit.label("", 20, UiKit.CREAM, false)
	body.add_child(_state)
	if not GameState.is_host():
		body.add_child(UiKit.label("Only the host's command center can change the game.", 18, ROSE, false, true))
		return
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for spec in [["Skip what is on screen", "skip", UiKit.GOLD], ["Clear wave + next", "clear", ROSE],
			["+₱1000", "money", Color("7ee081")], ["", "damage", PURPLE]]:
		var b := UiKit.button(str(spec[0]), spec[2], "md")
		b.pressed.connect(func() -> void: action.emit(str(spec[1]), ""))
		row.add_child(b)
		if spec[1] == "damage":
			_cheat = b
	body.add_child(row)
	body.add_child(UiKit.label("A day opened from the title's command center has every gun and tower line unlocked.", 16, UiKit.MUTED.lightened(0.3), false, true))
	body.add_child(UiKit.label("Call in a boss (at night):", 18, UiKit.CREAM, false))
	var bosses := HFlowContainer.new()
	bosses.add_theme_constant_override("h_separation", 8)
	bosses.add_theme_constant_override("v_separation", 8)
	for kind in DevRules.boss_kinds():
		var b := UiKit.button(DevRules.boss_name(str(kind)), ROSE, "sm")
		b.pressed.connect(func() -> void: action.emit("boss", str(kind)))
		bosses.add_child(b)
	body.add_child(bosses)


func _row(r: Dictionary) -> Control:
	var bosses: Array = r.bosses
	var mems: Array = r.memories
	var text := "Dec %d  ·  %s  ·  %d waves" % [int(r.day), str(r.act), int(r.waves)]
	if not bosses.is_empty():
		text += "  ·  BOSS: " + ", ".join(PackedStringArray(bosses))
	if not mems.is_empty():
		text += "  ·  " + ("MONTHSARY: " if int(r.day) == DevRules.MONTHSARY_DAY else "MEMORY after the night: ") + ", ".join(PackedStringArray(mems))
	var color := UiKit.CREAM
	if not mems.is_empty():
		color = ROSE
	elif not bosses.is_empty():
		color = UiKit.GOLD
	return UiKit.label(text, 16, color, false, true)
