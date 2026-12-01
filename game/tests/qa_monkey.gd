extends Node
## A careless stranger at the keyboard, for QA runs (--monkey=SEED; tests/ is not in the exported game). Every
## step it clicks a random button, a random spot, presses or holds a random key, types, scrolls or drags. Once a
## second it checks that the state still makes sense and prints an INVARIANT line when it does not, with the
## last actions. --fuzz also sends the host random requests with random arguments.
## Run it with APPDATA pointing at an empty folder (tools/monkey.sh), so it never sees the real save, settings
## or memory capsule, and headless, so no real dialog opens.

const KEYS := [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_TAB,
	KEY_ESCAPE, KEY_ENTER, KEY_BACKSPACE, KEY_DELETE, KEY_F, KEY_G, KEY_H, KEY_I, KEY_J, KEY_K, KEY_L, KEY_M, KEY_N, KEY_O,
	KEY_P, KEY_Q, KEY_R, KEY_T, KEY_V, KEY_X, KEY_Y, KEY_Z, KEY_B, KEY_C, KEY_E, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6,
	KEY_7, KEY_8, KEY_9, KEY_0, KEY_F2, KEY_F3, KEY_KP_5, KEY_EQUAL]
const SKIP_TEXT := ["Quit game", "Fullscreen"]   # closing ends the run; a headless "fullscreen" window is 64 px wide
const PHASES := ["menu", "day", "summary", "night", "dawn", "memory", "expedition"]
const TRAIL := 14

var rng := RandomNumberGenerator.new()
var fuzz := false
var every := 0.06
var world: Node
var _t := 0.0
var _check_t := 0.0
var _held: Array = []
var _trail: Array = []
var _said := {}
var _seen := {}
var _n := 0
var _phase_t := 0.0
var _phase := ""
var _status_t := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	world = get_tree().current_scene
	get_tree().node_added.connect(_no_dialogs)
	print("MONKEY seed %d fuzz %s" % [rng.seed, fuzz])


## A file picker could reach the real disk: it never opens.
func _no_dialogs(n: Node) -> void:
	if n is FileDialog:
		(n as FileDialog).access = FileDialog.ACCESS_USERDATA
		(n as FileDialog).visibility_changed.connect(func() -> void:
			if n.visible:
				n.hide.call_deferred())


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.01) if Engine.time_scale < 1.0 else delta
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 1.0
		_check()
	_t -= dt
	if _t > 0.0:
		return
	_t = every
	_n += 1
	_act()


func _act() -> void:
	var r := rng.randf()
	if fuzz and r < 0.3:
		_request()
	elif r < 0.34:
		_button()
	elif r < 0.5:
		_click(Vector2(rng.randf() * _size().x, rng.randf() * _size().y))
	elif r < 0.78:
		var k: int = KEYS[rng.randi() % KEYS.size()]
		_key(k, true)
		if k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_SPACE] and rng.randf() < 0.8:
			_held.append([k, rng.randi_range(3, 30)])
		else:
			_key(k, false)
		_note("key %s" % OS.get_keycode_string(k))
	elif r < 0.9:
		var m := InputEventMouseMotion.new()
		m.position = Vector2(rng.randf() * _size().x, rng.randf() * _size().y)
		m.relative = Vector2(rng.randf_range(-200, 200), rng.randf_range(-120, 120))
		Input.parse_input_event(m)
	elif r < 0.95:
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_UP if rng.randf() < 0.5 else MOUSE_BUTTON_WHEEL_DOWN
		w.position = Vector2(rng.randf() * _size().x, rng.randf() * _size().y)
		w.pressed = true
		Input.parse_input_event(w)
	else:
		_type()
	for h in _held.duplicate():
		h[1] -= 1
		if h[1] <= 0:
			_key(h[0], false)
			_held.erase(h)


func _size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _note(what: String) -> void:
	_trail.append(what)
	if _trail.size() > TRAIL:
		_trail.pop_front()


func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _click(at: Vector2, twice := false) -> void:
	at = get_window().get_final_transform() * at   # events come in window pixels
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	Input.parse_input_event(mv)
	var b := MOUSE_BUTTON_LEFT if rng.randf() < 0.75 else MOUSE_BUTTON_RIGHT
	_note("click %d,%d %s" % [at.x, at.y, "L" if b == MOUSE_BUTTON_LEFT else "R"])
	for i in 2 if twice or rng.randf() < 0.25 else 1:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = b
			e.position = at
			e.global_position = at
			e.pressed = down
			e.double_click = down and i == 1
			Input.parse_input_event(e)


func _buttons(n: Node, out: Array) -> void:
	if n is Window and not n is Popup and n != get_tree().root:
		return
	for c in n.get_children():
		if c is CanvasItem and not (c as CanvasItem).visible:
			continue
		if c is BaseButton and not (c as BaseButton).disabled and (c as Control).is_visible_in_tree():
			out.append(c)
		_buttons(c, out)


func _button() -> void:
	var bs: Array = []
	_buttons(get_tree().root, bs)
	bs = bs.filter(func(b): return not (b is Button and SKIP_TEXT.has((b as Button).text)))
	if bs.is_empty():
		return
	var b: BaseButton = bs[rng.randi() % bs.size()]
	if b is Button and (b as Button).text == "Quit to title" and rng.randf() < 0.9:
		return   # else it rarely stays in a game long enough to break it
	var label: String = b.text.get_slice("\n", 0) if b is Button else str(b.name)
	_note("button '%s'" % label)
	_seen[label] = int(_seen.get(label, 0)) + 1
	_click((b as Control).get_global_rect().get_center(), rng.randf() < 0.4)


func _type() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit:
		var junk := ["", "   ", "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA", "ñ♥ %s %d {0}", "-1", "999999999999", "../../x", "[b]hi[/b]"]
		f.text = junk[rng.randi() % junk.size()]
		f.text_changed.emit(f.text)
		if rng.randf() < 0.5:
			f.text_submitted.emit(f.text)
		_note("type '%s'" % f.text.left(12))


func _arg(kind: String) -> Variant:
	if rng.randf() < 0.25:
		return [null, -1, 1 << 40, 3.7, NAN, INF, "", "x".repeat(300), true, [], {}, Vector3.ZERO, "kape", -99999][rng.randi() % 14]
	match kind:
		"product": return Catalog.ORDER[rng.randi() % Catalog.ORDER.size()]
		"pet": return PetRules.PETS.keys()[rng.randi() % PetRules.PETS.size()]
		"bool": return rng.randf() < 0.5
		"num": return rng.randf_range(-40.0, 40.0)
		"int": return rng.randi_range(-2, 60)
		"seen": return rng.randi_range(0, 4)
		"dict":
			var d := {}
			for i in rng.randi_range(0, 4):
				d[Catalog.ORDER[rng.randi() % Catalog.ORDER.size()]] = rng.randi_range(-2, 12)
			return d
	var words: Array = TowerRules.ALL + GunRules.GUNS.keys() + StaffRules.STAFF.keys() + StoreUpgrades.LINES.keys() + PetRules.TREATS.keys() \
		+ VehicleRules.VEHICLES.keys() + SkillRules.SKILLS.keys() + ["a", "b", "stay", "move", "id%d" % rng.randi_range(0, 40), "1_1", "2_-3", "sit", "bolo"]
	return words[rng.randi() % words.size()]


func _request() -> void:
	var a: String = RequestRules.SPEC.keys()[rng.randi() % RequestRules.SPEC.size()] if rng.randf() < 0.97 else "nonsense"
	if a in ["continue", "go_home", "skip_prep"] and rng.randf() < 0.8:
		return   # leave each phase some time
	var args: Array = []
	for k in RequestRules.SPEC.get(a, []):
		args.append(_arg(k))
	if rng.randf() < 0.05:
		args.append(1)
	_note("req %s %s" % [a, str(args).left(40)])
	for i in 2 if rng.randf() < 0.3 else 1:
		GameState.request(a, args)


func _bad(what: String) -> void:
	_said[what] = int(_said.get(what, 0)) + 1
	if int(_said[what]) <= 3:
		print("INVARIANT %s | day %s %s | %s" % [what, GameState.s.get("day"), GameState.s.get("phase"), " > ".join(_trail)])


func _check() -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():
		world = get_tree().current_scene
		return
	var s: Dictionary = GameState.s
	for k in ["money", "day", "rep", "store_hp"]:
		if not s.get(k) is int:
			_bad("%s is %s" % [k, type_string(typeof(s.get(k)))])
		elif int(s[k]) < 0:
			_bad("%s below zero" % k)
	if int(s.get("rep", 0)) > 100:
		_bad("rep above 100")
	if not PHASES.has(str(s.get("phase"))):
		_bad("phase %s" % s.get("phase"))
	for box in ["shelf", "bodega", "tray", "treats", "materials"]:
		for pid in s.get(box, {}):
			if not s[box][pid] is int or int(s[box][pid]) < 0:
				_bad("%s.%s = %s" % [box, pid, s[box][pid]])
	for k in s.get("towers", {}):
		if not TowerRules.pad_usable(s, int(k)):
			_bad("tower on pad %s, which is not usable" % k)
	if is_nan(float(s.get("clock", 0.0))) or float(s.get("clock", 0.0)) < 0.0:
		_bad("clock %s" % s.get("clock"))
	for p in world._players.get_children():
		var at: Vector3 = p.global_position
		if not at.is_finite():
			_bad("player not finite")
		elif at.y < -30.0 or at.y > 120.0:
			_bad("player at height %.0f" % at.y)
	if str(s.phase) != _phase:
		_phase = str(s.phase)
		_phase_t = 0.0
		print("MONKEY %s day %s money %s acts %d t=%.0f" % [_phase, s.get("day"), s.get("money"), _n, Time.get_ticks_msec() / 1000.0])
	_phase_t += 1.0
	_status_t += 1.0
	if fmod(_status_t, 20.0) < 1.0:
		print("MONKEY at t=%.0f %s clock %.2f %s" % [Time.get_ticks_msec() / 1000.0, s.phase, float(s.get("clock", 0.0)), _blockers()])
	if int(_phase_t) in [240, 480, 960]:
		print("STUCK? %s for %d s, day %s clock %.2f | paused %s modal %s | %s" % [_phase, _phase_t, s.get("day"), float(s.get("clock", 0.0)),
			get_tree().paused, world._store_ui.has_modal() if is_instance_valid(world._store_ui) else "-", " > ".join(_trail)])


## What is in the way now: the pause, an open panel, a covering screen.
func _blockers() -> String:
	var out := ["paused %s" % get_tree().paused]
	var ui: Node = world._store_ui
	if is_instance_valid(ui):
		out.append("modal %s" % (ui._modal.get_class() + str(ui._modal.get_script().get_global_name() if ui._modal.get_script() else "") if is_instance_valid(ui._modal) else "none"))
	for n in ["_pause", "_fullmap", "_hud", "_tower_ui", "_mem_ui"]:
		var x = world.get(n)
		if is_instance_valid(x):
			out.append("%s %s" % [n, x.visible])
	for c in get_tree().root.get_children() + world.get_children():
		if c is CanvasLayer and c.visible and c.get_script():
			out.append(str(c.get_script().resource_path.get_file()))
	return " ".join(out)


func _exit_tree() -> void:
	for h in _held:
		_key(h[0], false)
	print("MONKEY end: %d acts, %d different buttons, invariants %s" % [_n, _seen.size(), _said])
