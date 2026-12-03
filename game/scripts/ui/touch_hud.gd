class_name TouchHud
extends CanvasLayer
## The on-screen controls (Touch routes every finger here first).
##
## Overhead fight ("tp"): a floating move stick anywhere on the left (pushed to the rim it runs); the fire
## stick bottom right: held still it locks onto the nearest creature and fires (auto-aim), dragged it aims
## where it points and fires; a finger on the open ground turns the view, two pinch to zoom and twist.
## First person ("fp", "store"): the right side is a look pad, and the fire button looks too while held
## (like phone shooters). Around the fire button: reload, jump, dash, use, heal, melee, throw, kidlat,
## sights and lock, each only when it means something now (TouchRules.buttons). Top right: pause, the
## "more" drawer (ride, pets, treats, loadout, call next wave, speed...), view and bag. The guns and towers
## are the game's own hotbar, the big map is a tap on the minimap: both take a finger like any button.
##
## It reads the moment from World.touch_context() every frame and presses the game's own actions
## (Game.KEYS), so the game reacts exactly as to the keyboard. Taps on menus and panels never reach it: a
## finger that lands on a visible Control goes to the mouse (Touch), as do taps on the ground in build mode.

const CREAM := Color("fff4d6")
const INK := Color(0.08, 0.06, 0.10)
const FIRE := Color("d8352f")
const GOLD := Color("ffd166")
const ROSE := Color("ff7aa8")

## Glyphs drawn with Icons (the rest are drawn here or as text).
const ICON := {"reload": "reload", "dash": "dash", "heal": "heal", "melee": "bolo", "throw": "tsinelas",
	"kidlat": "kidlat", "lock": "lock", "fire": "bullet"}
const LABEL := {"use": "USE", "jump": "JUMP", "ads": "AIM", "view": "VIEW", "bag": "BAG", "more": "•••",
	"pause": "II", "carry": "CARRY", "wear": "WEAR", "q": "Q", "e": "E"}
## The "more" drawer: [label, action, shown when ctx[key] is true].
const DRAWER := [["Ride", "ride", "ride"], ["Call pets", "pets", "pets"], ["Throw ball", "ball", "pets"],
	["Next treat", "treat", "treat"], ["Inventory", "bag", "night"], ["Loadout", "loadout", "loadout"],
	["Call next wave", "skip", "next_wave"], ["Speed 1x / 2x", "speed", "fight"], ["Next target", "lock_next", "lock_chain"],
	["Shutter", "shutter", "day"]]

## Sizes, in inches of screen (times the control-size setting). A thumb's pad is about 0.4"; the fire
## button is the biggest thing on the screen, the ring round it a little smaller, the top row smaller still.
const FIRE_R := 0.32
const INNER_R := 0.2
const INNER_AT := 0.82       # the inner ring's distance from the fire button's centre
const OUTER_R := 0.18
const OUTER_AT := 1.36
const OUTER_TO := 250.0      # degrees: the outer ring stops short of straight up (the top row is there)
const TOP_R := 0.17
const TOP_STEP := 0.42
const MOVE_R := 0.55         # the move stick's ring
const FIRE_REACH := 0.9      # how far the fire stick aims
const ROW_H := 0.26          # a drawer row

var _ctx: Dictionary = {}
var _canvas: Control
var _u := 160.0                 # UI pixels per inch, times the size setting
var _safe := Rect2()
var _btn := {}                  # name -> {"c": Vector2, "r": float}
var _drawer_open := false
var _drawer_rects: Array = []   # [Rect2, action]

# Fingers (index -> role).
var _role := {}                 # "move", "fire", "look", "cam", "btn:<name>", "drawer"
var _move_origin := Vector2.ZERO
var _move_pos := Vector2.ZERO
var _move_val := Vector2.ZERO
var _fire_origin := Vector2.ZERO
var _fire_pos := Vector2.ZERO
var _fire_aimed := false
var _cam_pts := {}              # camera fingers: index -> last position
var _pressed_btn := {}          # name -> true while a finger holds it (drawn pressed)


func _ready() -> void:
	layer = 45   # over the game's HUD (the panels still win: a finger on one goes to the mouse)
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)


func _process(_delta: float) -> void:
	var t := _touch()
	var sc := get_tree().current_scene
	var ctx: Dictionary = sc.touch_context() if sc != null and sc.has_method("touch_context") else {}
	if t.device_in_use:
		ctx = {}
	if str(ctx.get("mode", "")) != str(_ctx.get("mode", "")):
		release_all()   # a new moment (a panel opened, the view changed): nothing stays held across it
		_drawer_open = false
	_ctx = ctx
	_u = t.ui_per_inch() * t.control_size
	_safe = t.safe_rect()
	_layout()
	_canvas.queue_redraw()


func _touch() -> Node:
	return get_node("/root/Touch")


# ---------------------------------------------------------------- layout

func _layout() -> void:
	_btn.clear()
	var names := TouchRules.buttons(_ctx)
	if names.is_empty():
		return
	var m := 0.12 * _u
	var fire_c := _safe.end - Vector2(m + FIRE_R * _u, m + FIRE_R * _u)
	var main := "fire" if names.has("fire") else ("use" if names.has("use") else "")
	if main != "":
		_btn[main] = {"c": fire_c, "r": FIRE_R * _u}
	# The rest round the main button, from the left round to straight up: an inner ring of four, then an outer
	# one. Each ring spreads its buttons over its arc, so two buttons sit as far apart as four would.
	var ring := ["reload", "jump", "dash", "use", "ads", "lock", "heal", "melee", "throw", "kidlat", "carry", "wear",
		"q", "e"].filter(func(n: String) -> bool: return names.has(n) and n != main)
	var inner := ring.slice(0, 4)
	var outer := ring.slice(4)
	for k in inner.size():
		var a := deg_to_rad(180.0 + 90.0 * float(k) / 3.0)
		_btn[inner[k]] = {"c": fire_c + Vector2(cos(a), sin(a)) * INNER_AT * _u, "r": INNER_R * _u}
	for k in outer.size():
		var a := deg_to_rad(lerpf(180.0, OUTER_TO, float(k) / float(maxi(1, outer.size() - 1))))
		_btn[outer[k]] = {"c": fire_c + Vector2(cos(a), sin(a)) * OUTER_AT * _u, "r": OUTER_R * _u}
	# The small round buttons along the top right, right to left.
	var x := _safe.end.x - m - TOP_R * _u
	var y := _safe.position.y + m + TOP_R * _u
	for n in ["pause", "more", "view", "bag"]:
		if names.has(n):
			_btn[n] = {"c": Vector2(x, y), "r": TOP_R * _u}
			x -= TOP_STEP * _u
	_drawer_rects.clear()
	if _drawer_open and _btn.has("more"):
		# Rows down from under the top row, right-aligned to the screen; a second column to the left when they
		# would run off the bottom.
		var w := 1.5 * _u
		var top := y + (TOP_R + 0.15) * _u
		var fit := maxi(1, int((_safe.end.y - m - top) / ((ROW_H + 0.04) * _u)))
		var i := 0
		for d in DRAWER:
			if not _ctx.get(d[2], false):
				continue
			var col := i / fit
			var row := i % fit
			var r := Rect2(Vector2(_safe.end.x - m - w - col * (w + 0.08 * _u), top + row * (ROW_H + 0.04) * _u), Vector2(w, ROW_H * _u))
			_drawer_rects.append([r, d[1], d[0]])
			i += 1


## The move stick's resting place (drawn faintly so a new player sees where to put the thumb).
func _move_home() -> Vector2:
	return Vector2(_safe.position.x + 1.0 * _u, _safe.end.y - 0.95 * _u)


# ---------------------------------------------------------------- fingers

## A finger touched down at `p`: take it if it lands on a control. Called by Touch for every new finger.
func claim(i: int, p: Vector2) -> bool:
	if _ctx.is_empty() or str(_ctx.get("mode", "")) == "":
		return false
	# 1. The drawer's rows, then the buttons (drawn over everything, so they win over panels under them).
	for d in _drawer_rects:
		if (d[0] as Rect2).has_point(p):
			_role[i] = "drawer"
			_touch().buzz(12, 0.3)
			_touch().tap(d[1])
			_drawer_open = false
			return true
	# The nearest button the finger is on (a little past its edge counts: thumbs land wide).
	var best := ""
	var best_k := 1.25
	for n in _btn:
		var b: Dictionary = _btn[n]
		var k := p.distance_to(b.c) / float(b.r)
		if k <= best_k:
			best = n
			best_k = k
	if best != "":
		_press_button(i, best, p)
		return true
	if _drawer_open:   # a touch anywhere else closes the drawer
		_drawer_open = false
	# 2. A menu or panel under the finger: it is the mouse's.
	if _touch().gui_at(p):
		return false
	var mode := str(_ctx.mode)
	# 3. The left side moves (everywhere but the top strip, where the game's HUD sits).
	if mode != "down" and p.x < _safe.position.x + _safe.size.x * 0.42 and p.y > _safe.position.y + 0.7 * _u:
		_role[i] = "move"
		_move_origin = _clamp_ring(p, MOVE_R * _u)
		_move_pos = p
		_move_val = Vector2.ZERO
		return true
	# 4. The rest of the screen looks (first person) or turns the camera (overhead); build mode taps the ground.
	if mode in ["fp", "store"]:
		_role[i] = "look"
		return true
	if mode in ["tp", "walk"] or (mode == "build" and not _cam_pts.is_empty()):
		_role[i] = "cam"
		_cam_pts[i] = p
		return true
	return false


## Build mode: a finger on the ground is the mouse (a tap builds), but a second finger joining it turns both
## into a pinch on the view. True when `first` (the mouse-finger, at `first_at`) and `second` are now camera
## fingers (Touch then cancels the mouse press).
func pinch_from_pointer(first: int, first_at: Vector2, second: int, second_at: Vector2) -> bool:
	if str(_ctx.get("mode", "")) != "build" or _touch().gui_at(first_at) or _touch().gui_at(second_at):
		return false
	_role[first] = "cam"
	_role[second] = "cam"
	_cam_pts[first] = first_at
	_cam_pts[second] = second_at
	return true


func _press_button(i: int, n: String, p: Vector2) -> void:
	_role[i] = "btn:" + n
	_pressed_btn[n] = true
	_touch().buzz(10, 0.25)
	match n:
		"fire":
			_fire_origin = _btn["fire"].c
			_fire_pos = p
			_fire_aimed = false
			# Overhead, held still: lock onto the nearest creature ("aim" held = lock on) and fire at it. Not
			# while aiming the kidlat: there the aim button cancels it, and the fire button casts.
			if str(_ctx.mode) == "tp" and not _ctx.get("kidlat_aiming", false):
				_touch().press("aim", true)
			_touch().press("shoot", true)
		"more":
			_drawer_open = not _drawer_open
		"pause":
			for down in [true, false]:   # Esc: the pause menu (or closes what is open)
				var k := InputEventKey.new()
				k.device = InputEvent.DEVICE_ID_EMULATION
				k.keycode = KEY_ESCAPE
				k.physical_keycode = KEY_ESCAPE
				k.pressed = down
				Input.parse_input_event(k)
		_:
			var action: String = TouchRules.ACTIONS.get(n, "")
			if action == "":
				return
			if TouchRules.HELD.has(n):
				_touch().press(action, true)
			else:
				_touch().tap(action)


## A finger moved (`rel`: since the last event).
func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var role := str(_role.get(i, ""))
	match role:
		"move":
			_move_pos = p
			_set_move(TouchRules.stick(_move_origin, p, MOVE_R * _u))
		"look":
			_look(rel)
		"cam":
			_cam_drag(i, p, rel)
		"btn:fire":
			_fire_pos = p
			if str(_ctx.mode) in ["fp", "store"]:
				_look(rel)   # first person: the thumb on the trigger also aims
				return
			var v := TouchRules.stick(_fire_origin, p, FIRE_REACH * _u)
			if not _fire_aimed and p.distance_to(_fire_origin) > TouchRules.AIM_TRAVEL * FIRE_REACH * _u:
				_fire_aimed = true
				_touch().press("aim", false)   # aiming by hand now: let the auto-aim lock go
			if _fire_aimed:
				_set_aim(v)


func release(i: int, _p: Vector2) -> void:
	var role := str(_role.get(i, ""))
	_role.erase(i)
	if role == "move":
		_set_move(Vector2.ZERO)
	elif role == "cam":
		_cam_pts.erase(i)
	elif role.begins_with("btn:"):
		var n := role.trim_prefix("btn:")
		_pressed_btn.erase(n)
		if n == "fire":
			_touch().press("shoot", false)
			_touch().press("aim", false)
			_set_aim(Vector2.ZERO)
		elif TouchRules.HELD.has(n):
			_touch().press(TouchRules.ACTIONS[n], false)


## Let go of everything held (Touch: the app left the screen, a gamepad took over; a new moment).
func release_all() -> void:
	for i in _role.keys():
		release(i, Vector2.ZERO)
	_role.clear()
	_cam_pts.clear()
	_pressed_btn.clear()
	_set_move(Vector2.ZERO)
	_set_aim(Vector2.ZERO)
	for a in ["shoot", "aim", "interact", "jump", "cam_left", "cam_right"]:
		if Input.is_action_pressed(a):
			_touch().press(a, false)


func _set_move(v: Vector2) -> void:
	_move_val = v
	_axis("move_left", "move_right", v.x)
	_axis("move_up", "move_down", v.y)
	var run := TouchRules.sprinting(v)
	if run != Input.is_action_pressed("sprint"):
		if run:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")


func _set_aim(v: Vector2) -> void:
	_axis("aim_left", "aim_right", v.x)
	_axis("aim_up", "aim_down", v.y)


static func _axis(neg: String, pos: String, x: float) -> void:
	if x < -0.001:
		Input.action_press(neg, -x)
		Input.action_release(pos)
	elif x > 0.001:
		Input.action_press(pos, x)
		Input.action_release(neg)
	else:
		Input.action_release(neg)
		Input.action_release(pos)


## First-person look: one inch of finger turns the view about 60 degrees at the default speed.
func _look(rel: Vector2) -> void:
	var me: Node = _ctx.get("player")
	if me != null and is_instance_valid(me) and me.has_method("add_look"):
		me.add_look(rel * (420.0 / maxf(_u, 1.0)) * float(_touch().look_sens))


## Overhead: one finger turns and tilts the view; two pinch (zoom) and twist (turn).
func _cam_drag(i: int, p: Vector2, rel: Vector2) -> void:
	var rig: Node = _ctx.get("rig")
	if rig == null or not is_instance_valid(rig):
		return
	if _cam_pts.size() >= 2:
		var ids := _cam_pts.keys()
		var other: int = ids[1] if ids[0] == i else ids[0]
		var a0: Vector2 = _cam_pts[i]
		var b: Vector2 = _cam_pts[other]
		var g := TouchRules.pinch(a0, b, p, b)
		rig.zoom(float(g.zoom))
		rig.orbit(Vector2(-rad_to_deg(float(g.twist)) / 0.3, 0.0))
	else:
		rig.orbit(rel * (150.0 / maxf(_u, 1.0)))
	_cam_pts[i] = p


## Keep a stick's ring inside the safe area.
func _clamp_ring(p: Vector2, r: float) -> Vector2:
	return Vector2(clampf(p.x, _safe.position.x + r, _safe.end.x - r), clampf(p.y, _safe.position.y + r, _safe.end.y - r))


# ---------------------------------------------------------------- drawing

func _draw_all() -> void:
	if _btn.is_empty():
		return
	var t := _touch()
	var a := float(t.opacity)
	var ci := _canvas
	# The move stick: where the thumb is, or faintly at rest.
	var moving := _role.values().has("move")
	var home := _move_origin if moving else _move_home()
	var rr := MOVE_R * _u
	ci.draw_circle(home, rr, Color(INK, 0.22 * a))
	ci.draw_arc(home, rr, 0, TAU, 48, Color(CREAM, (0.5 if moving else 0.25) * a), 3.0, true)
	var knob := TouchRules.knob(_move_origin, _move_pos, rr) if moving else home
	ci.draw_circle(knob, 0.24 * _u, Color(CREAM, (0.75 if moving else 0.35) * a))
	if moving and TouchRules.sprinting(_move_val):
		ci.draw_arc(home, rr + 6.0, 0, TAU, 48, Color(GOLD, 0.8 * a), 4.0, true)
	for n in _btn:
		_draw_button(n, _btn[n], a)
	# The fire stick's reach while it is held overhead.
	if _pressed_btn.has("fire") and str(_ctx.get("mode", "")) == "tp":
		var fr := FIRE_REACH * _u
		ci.draw_arc(_fire_origin, fr, 0, TAU, 48, Color(FIRE, 0.45 * a), 3.0, true)
		if _fire_aimed:
			ci.draw_circle(TouchRules.knob(_fire_origin, _fire_pos, fr), 0.2 * _u, Color(FIRE, 0.7 * a))
	if not _drawer_rects.is_empty():
		var font := ThemeDB.fallback_font
		for d in _drawer_rects:
			var r: Rect2 = d[0]
			ci.draw_rect(r, Color(INK, 0.82))
			ci.draw_rect(r, Color(GOLD, 0.7), false, 2.0)
			ci.draw_string(font, r.position + Vector2(0.12 * _u, r.size.y * 0.68), str(d[2]), HORIZONTAL_ALIGNMENT_LEFT,
				r.size.x - 0.16 * _u, int(0.11 * _u), CREAM)


func _draw_button(n: String, b: Dictionary, a: float) -> void:
	var ci := _canvas
	var c: Vector2 = b.c
	var r: float = b.r
	var down := _pressed_btn.has(n)
	var tint := FIRE if n == "fire" else (ROSE if n in ["use", "carry", "wear"] else INK)
	ci.draw_circle(c, r, Color(tint, (0.62 if down else 0.38) * a))
	ci.draw_arc(c, r, 0, TAU, 40, Color(CREAM, (0.9 if down else 0.55) * a), 2.5 if r > 0.25 * _u else 2.0, true)
	# Cooldown: the part still recharging is shaded (World.touch_context "cd": name -> 0..1 left).
	var cd := float(_ctx.get("cd", {}).get(n, 0.0))
	if cd > 0.01:
		ci.draw_arc(c, r * 0.5, -PI * 0.5, -PI * 0.5 + TAU * cd, 32, Color(INK, 0.6 * a), r, false)
	var ink := Color(CREAM, (1.0 if down else 0.85) * a)
	var icon_box := Rect2(c - Vector2(r, r) * 0.55, Vector2(r, r) * 1.1)
	if ICON.has(n):
		Icons.draw(ci, ICON[n], icon_box, ink)
	elif n == "jump":
		var u := r * 0.42
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-u, u * 0.3), c + Vector2(0, -u), c + Vector2(u, u * 0.3)]), ink)
		ci.draw_rect(Rect2(c + Vector2(-u * 0.9, u * 0.6), Vector2(u * 1.8, u * 0.3)), ink)
	elif n == "ads":
		ci.draw_arc(c, r * 0.42, 0, TAU, 24, ink, 2.0, true)
		ci.draw_line(c - Vector2(r * 0.6, 0), c + Vector2(r * 0.6, 0), ink, 2.0)
		ci.draw_line(c - Vector2(0, r * 0.6), c + Vector2(0, r * 0.6), ink, 2.0)
	elif n == "pause":
		ci.draw_rect(Rect2(c + Vector2(-r * 0.32, -r * 0.38), Vector2(r * 0.2, r * 0.76)), ink)
		ci.draw_rect(Rect2(c + Vector2(r * 0.12, -r * 0.38), Vector2(r * 0.2, r * 0.76)), ink)
	else:
		var text: String = LABEL.get(n, n.to_upper())
		var font := ThemeDB.fallback_font
		var fs := int(r * (0.62 if text.length() <= 2 else (0.46 if text.length() <= 4 else 0.36)))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(font, c + Vector2(-w * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	# The prompt the game shows for USE ("Talk", "Revive"): a small label above the button.
	if n == "use" and str(_ctx.get("use_label", "")) != "":
		var font := ThemeDB.fallback_font
		var fs2 := int(0.16 * _u)
		var lt := str(_ctx.use_label)
		var w2 := font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
		ci.draw_string_outline(font, c + Vector2(-w2 * 0.5, -r - 6.0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, 4, Color(INK, a))
		ci.draw_string(font, c + Vector2(-w2 * 0.5, -r - 6.0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(GOLD, a))
