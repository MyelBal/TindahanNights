class_name TouchHud
extends CanvasLayer
## The on-screen controls (Touch routes every finger here first).
##
## Overhead fight ("tp"): a floating move stick anywhere on the left (pushed to the rim it runs); the fire
## button bottom right: held still it locks onto the nearest creature and fires (auto-aim), and its bullet
## icon drags inside its ring to aim by hand. A finger on the open ground turns the view, two pinch to zoom
## and twist. First person ("fp", "store"): the right side is a look pad, and the fire button looks too while
## held (like phone shooters). Round the fire button: reload, jump, dash, use, heal, melee, throw, kidlat,
## sights and lock, each only when it means something now (TouchRules.buttons). Top right: pause, the "more"
## drawer (ride, pets, treats, loadout, call next wave, speed...), and view (night) or bag (day). Bottom
## centre: the gun in hand; a tap opens a half circle of all the guns. The big map is a tap on the minimap; in
## build mode a tap on a pad opens the tower cards (TowerUI).
##
## It reads the moment from World.touch_context() every frame and presses the game's own actions
## (Game.KEYS), so the game reacts exactly as to the keyboard. A finger that lands on a visible menu, panel
## or button goes to the mouse (Touch) instead.
##
## All of it is designed for the right hand; left-handed (Touch.left_handed) mirrors each place as it is
## handed out (`_hand`), here and nowhere else.
##
## Every button can be moved and resized (TouchLayoutEditor sets `editing`): its place is kept in
## Touch.layout by layout key, in inches from the nearest screen corner (TouchRules.layout_entry), so a
## layout fits any phone.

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
## Round the main button, in this order: an inner ring of four, then an outer one.
const RING := ["reload", "jump", "dash", "use", "ads", "lock", "heal", "melee", "throw", "kidlat", "carry", "wear",
	"q", "e"]
## The top-right row, by slot from the right. View (night) and bag (day) never show together: one slot.
const TOP_SLOT := {"pause": 0, "more": 1, "view": 2, "bag": 2}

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
const KNOB_TRAVEL := 0.62    # the fire icon drags this share of the fire button's radius (it stays inside)
const GUN_R := 0.2
const WHEEL_AT := 0.78       # the gun wheel's radius
const WHEEL_R := 0.18
const ROW_H := 0.26          # a drawer row
const TAP_SLOP := 0.08       # a finger that moves less than this (inches) and lifts within TAP_MS tapped
const TAP_MS := 280

## Layout editing: every button shows (this moment's, from a sample), a finger drags one, nothing presses.
var editing := false:
	set(v):
		editing = v
		release_all()
		_drawer_open = false
		_wheel_open = false
		selected = ""
## Editing: the layout key of the button picked last (the editor's Smaller / Bigger act on it).
var selected := ""

var _ctx: Dictionary = {}
var _canvas: Control
var _u := 160.0                 # UI pixels per inch, times the size setting
var _safe := Rect2()
var _btn := {}                  # name -> {"c": Vector2, "r": float, "key": layout key}
var _drawer_open := false
var _drawer_t := 0.0            # 0..1: the drawer sliding in
var _drawer_rects: Array = []   # [Rect2, action, label]
var _wheel_open := false
var _wheel_t := 0.0             # 0..1: the gun wheel opening
var _wheel_items: Array = []    # {"c", "r", "slot", "id", "lock"}

# Fingers (index -> role).
var _role := {}                 # "move", "look", "cam", "btn:<name>", "drawer", "wheel", "edit"
var _look_tap := {}             # finger -> {p, ms, far}: a "look" finger that may be a tap on the store
var _move_origin := Vector2.ZERO
var _move_pos := Vector2.ZERO
var _move_val := Vector2.ZERO
var _move_down_ms := 0          # build mode: when the move finger landed (a quick still tap is a click)
var _move_far := false          # ...and whether it has travelled
var _fire_origin := Vector2.ZERO
var _fire_pos := Vector2.ZERO
var _fire_aimed := false
var _fire_lock := false         # the fire button pressed "aim" (overhead auto-aim): its release lets it go
var _ads_on := false            # the AIM toggle: the sights are up (a tap puts them up, the next takes them down)
var _cam_pts := {}              # camera fingers: index -> last position
var _pressed_btn := {}          # name -> true while a finger holds it (drawn pressed)
var _edit := {}                 # editing: finger -> {"key", "grab": finger minus the button's centre, "s"}
var _press_k := {}              # name -> 0..1: the press animation
var _appear := {}               # name -> 0..1: a button growing in when its moment starts


func _ready() -> void:
	layer = 45   # over the game's HUD (the panels still win: a finger on one goes to the mouse)
	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)


func _process(delta: float) -> void:
	var t := _touch()
	var ctx: Dictionary
	if editing:
		ctx = _edit_ctx()
	else:
		var sc := get_tree().current_scene
		ctx = sc.touch_context() if sc != null and sc.has_method("touch_context") else {}
		if t.device_in_use:
			ctx = {}
	if str(ctx.get("mode", "")) != str(_ctx.get("mode", "")):
		release_all()   # a new moment (a panel opened, the view changed): nothing stays held across it
		_drawer_open = false
		_wheel_open = false
	_ctx = ctx
	_u = t.ui_per_inch() * t.control_size
	_safe = t.safe_rect()
	_layout()
	_animate(delta)
	_assist(delta)
	_canvas.queue_redraw()


func _touch() -> Node:
	return get_node("/root/Touch")


## The editor's sample moment: a first-person fight with every skill, so every button shows.
func _edit_ctx() -> Dictionary:
	var guns: Array = []
	for g in GunRules.ORDER.slice(0, 5):
		guns.append({"id": g, "lock": ""})
	return {"mode": "fp", "can_view": true, "heal": true, "melee": true, "throw": true, "kidlat": true,
		"gun": GunRules.ORDER[0], "gun_list": guns}


# ---------------------------------------------------------------- layout

func _layout() -> void:
	_btn.clear()
	_wheel_items.clear()
	_drawer_rects.clear()
	var names := TouchRules.buttons(_ctx)
	if names.is_empty():
		return
	var m := 0.12 * _u
	var fire_c := _safe.end - Vector2(m + FIRE_R * _u, m + FIRE_R * _u)
	var main := "fire" if names.has("fire") else ("use" if names.has("use") else "")
	if main != "":
		_put(main, "main", fire_c, FIRE_R)
	# The rest round the main button, from the left round to straight up: an inner ring of four, then an outer
	# one. Each ring spreads its buttons over its arc, so two buttons sit as far apart as four would.
	var ring := RING.filter(func(n: String) -> bool: return names.has(n) and n != main)
	var inner := ring.slice(0, 4)
	var outer := ring.slice(4)
	for k in inner.size():
		var a := deg_to_rad(180.0 + 90.0 * float(k) / 3.0)
		_put(inner[k], inner[k], fire_c + Vector2(cos(a), sin(a)) * INNER_AT * _u, INNER_R)
	for k in outer.size():
		var a := deg_to_rad(lerpf(180.0, OUTER_TO, float(k) / float(maxi(1, outer.size() - 1))))
		_put(outer[k], outer[k], fire_c + Vector2(cos(a), sin(a)) * OUTER_AT * _u, OUTER_R)
	# The small round buttons along the top right.
	var top_y := _safe.position.y + m + TOP_R * _u
	for n in TOP_SLOT:
		if names.has(n):
			var x := _safe.end.x - m - TOP_R * _u - float(TOP_SLOT[n]) * TOP_STEP * _u
			_put(n, "top2" if TOP_SLOT[n] == 2 else n, Vector2(x, top_y), TOP_R)
	if names.has("gun"):
		_put("gun", "gun", Vector2(_safe.get_center().x, _safe.end.y - m - GUN_R * _u), GUN_R)
	if editing:
		_put("stick", "stick", _hand(_move_home()), MOVE_R)
	if _drawer_open and _btn.has("more"):
		# Rows down from under the "more" button, right-aligned to the screen; a second column to the left when
		# they would run off the bottom.
		var w := 1.5 * _u
		var top := float(_btn.more.c.y) + (TOP_R + 0.15) * _u
		var step := (ROW_H + 0.04) * _u
		var fit := maxi(1, int((_safe.end.y - m - top) / step))
		var i := 0
		for d in DRAWER:
			if not _ctx.get(d[2], false):
				continue
			var x := _safe.end.x - m - w - float(i / fit) * (w + 0.08 * _u)
			var row := Rect2(Vector2(x, top + float(i % fit) * step), Vector2(w, ROW_H * _u))
			# ("more" is already on the hand's side; the rows are measured from the right edge, so they flip.)
			_drawer_rects.append([TouchRules.hand_rect(row, _safe, bool(_touch().left_handed)), d[1], d[0]])
			i += 1
	if _wheel_open and _btn.has("gun"):
		# The guns on a half circle over the gun button, left to right (kept on the screen if it was moved).
		var g: Dictionary = _btn.gun
		var list: Array = _ctx.get("gun_list", [])
		var r := WHEEL_R * _u
		for k in list.size():
			var a := deg_to_rad(lerpf(180.0, 360.0, float(k) / float(maxi(1, list.size() - 1))) if list.size() > 1 else 270.0)
			var c := (Vector2(g.c) + Vector2(cos(a), sin(a)) * WHEEL_AT * _u).clamp(_safe.position + Vector2(r, r), _safe.end - Vector2(r, r))
			_wheel_items.append({"c": c, "r": r, "slot": k, "id": str(list[k].id), "lock": str(list[k].lock)})


## A right-handed place where it goes for the hand in use, and back again (the mirror undoes itself).
func _hand(p: Vector2) -> Vector2:
	return TouchRules.hand(p, _safe, bool(_touch().left_handed))


## Button `n` at `c` (radius `r_in` inches), or where the player put it (Touch.layout[key]).
func _put(n: String, key: String, c: Vector2, r_in: float) -> void:
	var e: Dictionary = _touch().layout.get(key, {})
	if not e.is_empty():
		c = TouchRules.layout_pos(e, _safe, _u)
	_btn[n] = {"c": _hand(c), "r": r_in * _u * float(e.get("s", 1.0)), "key": key}


## Where the bag is on this phone: its own button, or the drawer that holds it (INF: neither shows now).
func bag_at() -> Vector2:
	for n in ["bag", "more"]:
		if _btn.has(n):
			return _btn[n].c
	return Vector2.INF


## The move stick's resting place (drawn faintly so a new player sees where to put the thumb).
func _move_home() -> Vector2:
	var e: Dictionary = _touch().layout.get("stick", {})
	if not e.is_empty():
		return _hand(TouchRules.layout_pos(e, _safe, _u))
	return _hand(Vector2(_safe.position.x + 1.0 * _u, _safe.end.y - 0.95 * _u))


func _move_r() -> float:
	return MOVE_R * _u * float(_touch().layout.get("stick", {}).get("s", 1.0))


# ---------------------------------------------------------------- fingers

## A finger touched down at `p`: take it if it lands on a control. Called by Touch for every new finger.
func claim(i: int, p: Vector2) -> bool:
	if editing:
		return _edit_claim(i, p)
	if _ctx.is_empty() or str(_ctx.get("mode", "")) == "":
		return false
	# 1. The open gun wheel: a gun, or anywhere else closes it (a tap on the gun button too).
	if _wheel_open:
		_wheel_open = false
		for it in _wheel_items:
			if p.distance_to(it.c) <= float(it.r) * 1.3:
				_role[i] = "wheel"
				_touch().buzz(12, 0.3)
				var sc := get_tree().current_scene
				if sc != null and sc.has_method("pick_gun"):
					sc.pick_gun(int(it.slot))
				return true
		if _btn.has("gun") and p.distance_to(_btn.gun.c) <= float(_btn.gun.r) * 1.25:
			_role[i] = "wheel"
			return true
	# 2. The drawer's rows, then the buttons (drawn over everything, so they win over panels under them).
	for d in _drawer_rects:
		if (d[0] as Rect2).has_point(p):
			_role[i] = "drawer"
			_touch().buzz(12, 0.3)
			_touch().tap(d[1])
			_drawer_open = false
			return true
	var best := _nearest(p)
	if best != "":
		_press_button(i, best, p)
		return true
	if _drawer_open:   # a touch anywhere else closes the drawer
		_drawer_open = false
	# 3. A menu or panel under the finger: it is the mouse's.
	if _touch().gui_at(p):
		return false
	var mode := str(_ctx.mode)
	# 4. The stick's side moves (everywhere but the top strip, where the game's HUD sits).
	if TouchRules.has_stick(mode) and _hand(p).x < _safe.position.x + _safe.size.x * 0.42 and p.y > _safe.position.y + 0.7 * _u:
		_role[i] = "move"
		_move_origin = _clamp_ring(p, _move_r())
		_move_pos = p
		_move_val = Vector2.ZERO
		_move_down_ms = Time.get_ticks_msec()
		_move_far = false
		return true
	# 5. The rest of the screen looks (first person) or turns the camera (overhead); build mode taps the ground.
	if mode in ["fp", "store"]:
		_role[i] = "look"
		_look_tap[i] = {"p": p, "ms": Time.get_ticks_msec(), "far": false}
		return true
	if mode in ["tp", "walk"] or (mode == "build" and not _cam_pts.is_empty()):
		_role[i] = "cam"
		_cam_pts[i] = p
		return true
	return false


## The button under `p` (a little past its edge counts: thumbs land wide); the nearest when two are close.
func _nearest(p: Vector2) -> String:
	var best := ""
	var best_k := 1.25
	for n in _btn:
		var b: Dictionary = _btn[n]
		var k := p.distance_to(b.c) / maxf(1.0, float(b.r))
		if k <= best_k:
			best = n
			best_k = k
	return best


## Build mode: a finger on the ground is the mouse (a tap picks a pad), but a second finger joining it turns
## both into a pinch on the view. True when `first` (the mouse-finger, at `first_at`) and `second` are now
## camera fingers (Touch then cancels the mouse press).
func pinch_from_pointer(first: int, first_at: Vector2, second: int, second_at: Vector2) -> bool:
	if editing or str(_ctx.get("mode", "")) != "build" or _touch().gui_at(first_at) or _touch().gui_at(second_at):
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
			_fire_lock = str(_ctx.mode) == "tp" and not _ctx.get("kidlat_aiming", false)
			if _fire_lock:
				_touch().press("aim", true)
			_touch().press("shoot", true)
		"ads":
			_ads_on = not _ads_on
			_touch().press("aim", _ads_on)
		"more":
			_drawer_open = not _drawer_open
			_drawer_t = 0.0
		"gun":
			_wheel_open = true
			_wheel_t = 0.0
		"pause":
			var sc := get_tree().current_scene
			if sc != null and sc.has_method("open_pause"):
				sc.open_pause()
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
		"edit":
			var e: Dictionary = _edit[i]
			_touch().set_layout(e.key, TouchRules.layout_entry(_hand(p - Vector2(e.grab)), _safe, _u, float(e.s)))
		"move":
			_move_pos = p
			_move_far = _move_far or p.distance_to(_move_origin) > TAP_SLOP * _u
			_set_move(TouchRules.stick(_move_origin, p, _move_r()))
		"look":
			_look(rel)
			if _look_tap.has(i) and p.distance_to(_look_tap[i].p) > TAP_SLOP * _u:
				_look_tap[i].far = true
		"cam":
			_cam_drag(i, p, rel)
		"btn:fire":
			_fire_pos = p
			if str(_ctx.mode) in ["fp", "store"]:
				_look(rel)   # first person: the thumb on the trigger also aims
				return
			# Overhead: the bullet icon drags inside the button; the way it leans is the way the gun aims.
			var reach := float(_btn["fire"].r) if _btn.has("fire") else FIRE_R * _u
			if not _fire_aimed and p.distance_to(_fire_origin) > TouchRules.AIM_TRAVEL * reach:
				_fire_aimed = true
				_fire_lock = false
				_touch().press("aim", false)   # aiming by hand now: let the auto-aim lock go
			if _fire_aimed:
				_set_aim(TouchRules.stick(_fire_origin, p, reach))


func release(i: int, _p: Vector2) -> void:
	var role := str(_role.get(i, ""))
	_role.erase(i)
	if role == "edit":
		_edit.erase(i)
		_touch().save_layout()
	elif role == "move":
		_set_move(Vector2.ZERO)
		# Build mode: the pads on the left half sit under the move stick's zone. A quick tap that did not
		# travel was meant for the pad: it clicks there (a hold or a drag walks, as anywhere).
		if str(_ctx.get("mode", "")) == "build" and not _move_far and Time.get_ticks_msec() - _move_down_ms < TAP_MS:
			_touch().click_at(_move_pos)
	elif role == "look":
		# The store: a quick still tap uses what is under the finger (a shelf, a box, the window), the way a
		# finger points at things; a drag only turns the view.
		var tap: Dictionary = _look_tap.get(i, {})
		_look_tap.erase(i)
		if str(_ctx.get("mode", "")) == "store" and not tap.is_empty() and not tap.far \
				and Time.get_ticks_msec() - int(tap.ms) < TAP_MS:
			var sc := get_tree().current_scene
			if sc != null and sc.has_method("tap_use") and sc.tap_use(tap.p):
				_touch().buzz(10, 0.25)
	elif role == "cam":
		_cam_pts.erase(i)
	elif role.begins_with("btn:"):
		var n := role.trim_prefix("btn:")
		_pressed_btn.erase(n)
		if n == "fire":
			_touch().press("shoot", false)
			if _fire_lock:   # never the AIM toggle's sights: firing while aimed keeps them up
				_fire_lock = false
				_touch().press("aim", false)
			_set_aim(Vector2.ZERO)
		elif TouchRules.HELD.has(n):
			_touch().press(TouchRules.ACTIONS[n], false)


## Let go of everything held (Touch: the app left the screen, a gamepad took over; a new moment).
func release_all() -> void:
	_look_tap.clear()   # a finger let go by a new moment is not a tap
	_ads_on = false     # (the loop below releases "aim")
	_fire_lock = false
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
		_finger_moved += rel.length()
		var slow := TouchRules.look_friction(_creature_angles(me)) if str(_ctx.get("mode", "")) == "fp" else 1.0
		me.add_look(rel * (420.0 / maxf(_u, 1.0)) * float(_touch().look_sens) * slow)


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


# ---------------------------------------------------------------- editing

## Editing: a finger on a button picks it and drags it; on empty space it unpicks. The editor's own panel
## (a GUI) keeps its fingers.
func _edit_claim(i: int, p: Vector2) -> bool:
	if _touch().gui_at(p):
		return false
	var n := _nearest(p)
	if n == "":
		selected = ""
		return true
	var b: Dictionary = _btn[n]
	selected = str(b.key)
	_role[i] = "edit"
	_edit[i] = {"key": b.key, "grab": p - Vector2(b.c), "s": float(_touch().layout.get(b.key, {}).get("s", 1.0))}
	_touch().buzz(8, 0.2)
	return true


## Editing: the picked button `selected` a step bigger or smaller (Touch.layout, saved).
func resize_selected(by: float) -> void:
	if selected == "":
		return
	for n in _btn:
		if str(_btn[n].key) == selected:
			var s := float(_touch().layout.get(selected, {}).get("s", 1.0))
			_touch().set_layout(selected, TouchRules.layout_entry(_hand(Vector2(_btn[n].c)), _safe, _u, s + by))
			_touch().save_layout()
			return


## Editing: the picked button's size as a share of its design (1.0 = 100%), or 0 when none is picked.
func selected_size() -> float:
	return float(_touch().layout.get(selected, {}).get("s", 1.0)) if selected != "" else 0.0


# ---------------------------------------------------------------- drawing

## A finger that moved this far (pixels) in a frame is aiming by hand: no help that frame.
const ASSIST_MOVE := 6.0
var _finger_moved := 0.0


func _assist(delta: float) -> void:
	var moved := _finger_moved
	_finger_moved = 0.0
	if moved > ASSIST_MOVE or str(_ctx.get("mode", "")) != "fp" or _ctx.get("lock_on", false) or not _pressed_btn.has("fire"):
		return
	var me: Variant = _ctx.get("player")
	if me == null or not is_instance_valid(me):
		return
	var turn := TouchRules.aim_assist(_creature_angles(me), delta)
	if turn != Vector2.ZERO:   # add_look SUBTRACTS its argument times LOOK_SENS
		me.add_look(-turn * (PI / 180.0) / Player.LOOK_SENS)


func _creature_angles(me: Player) -> Array:
	var out: Array = []
	var scene := get_tree().current_scene
	var enemies := scene.get_node_or_null("Enemies") if scene != null else null
	if enemies == null:
		return out
	var eye := me.fps_cam.global_position
	var look := -me.fps_cam.global_transform.basis.z
	var yaw := atan2(-look.x, -look.z)
	var pitch := asin(clampf(look.y, -1.0, 1.0))
	for e: Node3D in enemies.get_children():
		if e.global_position.distance_to(eye) > TouchRules.ASSIST_RANGE or not Player._alive(e):
			continue
		var d := (Player.body_center(e) - eye).normalized()
		out.append(Vector2(rad_to_deg(wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI)), rad_to_deg(asin(clampf(d.y, -1.0, 1.0)) - pitch)))
	return out


## No game controls are up (a panel, the pause menu, closing time).
func is_idle() -> bool:
	return _ctx.is_empty()


func _animate(delta: float) -> void:
	for n in _btn:
		_appear[n] = minf(1.0, float(_appear.get(n, 0.0)) + delta * 7.0)
		var held: bool = _pressed_btn.has(n) or (editing and str(_btn[n].key) == selected)
		_press_k[n] = move_toward(float(_press_k.get(n, 0.0)), 1.0 if held else 0.0, delta * 12.0)
	for n in _appear.keys():
		if not _btn.has(n):
			_appear.erase(n)
			_press_k.erase(n)
	_drawer_t = move_toward(_drawer_t, 1.0 if _drawer_open else 0.0, delta * 8.0)
	_wheel_t = move_toward(_wheel_t, 1.0 if _wheel_open else 0.0, delta * 7.0)


func _draw_all() -> void:
	if _btn.is_empty():
		return
	var t := _touch()
	var a := float(t.opacity)
	var ci := _canvas
	# The move stick: where the thumb is, or faintly at rest (none where it does nothing: TouchRules.has_stick).
	if editing or TouchRules.has_stick(str(_ctx.get("mode", ""))):
		var moving := _role.values().has("move")
		var home := _move_origin if moving else (Vector2(_btn.stick.c) if _btn.has("stick") else _move_home())
		var rr := float(_btn.stick.r) if _btn.has("stick") else _move_r()
		ci.draw_circle(home, rr, Color(INK, 0.22 * a))
		ci.draw_arc(home, rr, 0, TAU, 48, Color(CREAM, (0.5 if moving else 0.25) * a), 3.0, true)
		var knob := TouchRules.knob(_move_origin, _move_pos, rr) if moving else home
		ci.draw_circle(knob, rr * 0.44, Color(CREAM, (0.75 if moving else 0.35) * a))
		if moving and TouchRules.sprinting(_move_val):
			ci.draw_arc(home, rr + 6.0, 0, TAU, 48, Color(GOLD, 0.8 * a), 4.0, true)
		if editing and _btn.has("stick"):
			_edit_ring("stick", home, rr)
	for n in _btn:
		if n != "stick" and not (n == "gun" and gun_in_notch()):
			_draw_button(n, _btn[n], a)
	_draw_drawer(a)
	_draw_wheel(a)


func _draw_button(n: String, b: Dictionary, a: float) -> void:
	var ci := _canvas
	var c: Vector2 = b.c
	var grow := _ease_out(float(_appear.get(n, 1.0)))
	var k := float(_press_k.get(n, 0.0))
	var r: float = float(b.r) * lerpf(0.6, 1.0, grow) * (1.0 - 0.07 * k)
	a *= grow
	var down := _pressed_btn.has(n)
	# A switch that is on (the sights up, the lock on) is filled gold with dark ink and says ON under it, so
	# it reads as switched on at a glance, not just pressed (user 2026-12-03).
	var on := switched_on(n)
	var tint := GOLD if on else (FIRE if n == "fire" else (ROSE if n in ["use", "carry", "wear"] else INK))
	ci.draw_circle(c, r, Color(tint, (0.88 if on else lerpf(0.38, 0.62, k)) * a))
	# A soft halo while pressed, and the ring.
	if k > 0.01:
		ci.draw_arc(c, r + 4.0, 0, TAU, 40, Color(GOLD if n != "fire" else Color("ffb199"), 0.5 * k * a), 3.0, true)
	if on:
		ci.draw_arc(c, r + 5.0, 0, TAU, 40, Color(GOLD, 0.9 * a), 3.0, true)
	ci.draw_arc(c, r, 0, TAU, 40, Color(CREAM, lerpf(0.55, 0.9, k) * a), 2.5 if r > 0.25 * _u else 2.0, true)
	# Cooldown: the part still recharging is shaded (World.touch_context "cd": name -> 0..1 left).
	var cd := float(_ctx.get("cd", {}).get(n, 0.0))
	if cd > 0.01:
		ci.draw_arc(c, r * 0.5, -PI * 0.5, -PI * 0.5 + TAU * cd, 32, Color(INK, 0.6 * a), r, false)
	var ink := Color(INK, a) if on else Color(CREAM, (1.0 if down else 0.85) * a)
	# The fire button's bullet follows the thumb inside the ring while it aims by hand (overhead).
	var ic := c
	if n == "fire" and down and _fire_aimed and str(_ctx.get("mode", "")) == "tp":
		ic = TouchRules.knob(c, c + (_fire_pos - _fire_origin), r * KNOB_TRAVEL)
		ci.draw_line(c, ic, Color(CREAM, 0.35 * a), 3.0, true)
	var icon_box := Rect2(ic - Vector2(r, r) * 0.55, Vector2(r, r) * 1.1)
	if n == "gun":
		Icons.draw(ci, str(_ctx.get("gun", "pistol")), icon_box.grow(-r * 0.05), ink)
		# A small caret: it opens.
		var tip := c + Vector2(0, -r * 0.78)
		ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-r * 0.16, r * 0.1), tip + Vector2(0, -r * 0.08),
			tip + Vector2(r * 0.16, r * 0.1)]), Color(GOLD, a))
	elif ICON.has(n):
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
	if on:
		_outlined(c + Vector2(0, r + 0.16 * _u), "ON", int(0.12 * _u), GOLD, a)
	# The prompt the game shows for USE ("Talk", "Revive"): a small label above the button.
	if n == "use" and str(_ctx.get("use_label", "")) != "":
		_outlined(c + Vector2(0, -r - 6.0), str(_ctx.use_label), int(0.16 * _u), Color(GOLD, a), a)
	if editing:
		_edit_ring(str(b.key), c, r)


## The gun button at its own place is drawn by the vitals notch (VitalsNotch, as its medallion): here it is only
## the touch area. Moved by the player, or while editing the layout, it is drawn here as any button.
func gun_in_notch() -> bool:
	return not editing and _btn.has("gun") and not _touch().layout.has("gun")


## 0..1: how far button `n` is pressed in (the press animation), for whoever draws it.
func press_of(n: String) -> float:
	return float(_press_k.get(n, 0.0))


## A button that switches something on stays lit while it is on: AIM (the sights, TouchHud's own toggle) and
## LOCK (the first-person lock-on, World.touch_context "lock_on").
func switched_on(n: String) -> bool:
	match n:
		"ads":
			return _ads_on
		"lock":
			return bool(_ctx.get("lock_on", false))
	return false


## Editing: a dashed gold outline round each button, solid and with its size on the picked one.
func _edit_ring(key: String, c: Vector2, r: float) -> void:
	var on := key == selected
	var n := 28
	for j in n:
		if on or j % 2 == 0:
			var a0 := TAU * j / n
			_canvas.draw_arc(c, r + 7.0, a0, a0 + TAU / n, 4, Color(GOLD, 0.95 if on else 0.6), 2.0 if on else 1.5, true)
	if on:
		_outlined(c + Vector2(0, r + 26.0), "%d%%" % int(round(selected_size() * 100.0)), int(0.13 * _u), GOLD, 1.0)


func _draw_drawer(a: float) -> void:
	if _drawer_rects.is_empty():
		return
	var e := _ease_out(_drawer_t)
	var font := ThemeDB.fallback_font
	for j in _drawer_rects.size():
		var d: Array = _drawer_rects[j]
		# Rows slide in from their screen edge one after another.
		var lag := clampf(e * 1.4 - 0.08 * j, 0.0, 1.0)
		var r: Rect2 = d[0]
		r.position.x += (1.0 - lag) * 0.6 * _u * (-1.0 if bool(_touch().left_handed) else 1.0)
		var al := lag * maxf(a, 0.85)
		_canvas.draw_rect(r, Color(INK, 0.86 * al))
		_canvas.draw_rect(Rect2(r.position, Vector2(4.0, r.size.y)), Color(GOLD, al))
		_canvas.draw_rect(r, Color(GOLD, 0.55 * al), false, 1.5)
		_canvas.draw_string(font, r.position + Vector2(0.12 * _u, r.size.y * 0.66), str(d[2]), HORIZONTAL_ALIGNMENT_LEFT,
			r.size.x - 0.16 * _u, int(0.11 * _u), Color(CREAM, al))


func _draw_wheel(a: float) -> void:
	if _wheel_items.is_empty() or not _btn.has("gun"):
		return
	var e := _ease_out_back(_wheel_t)
	var g: Vector2 = _btn.gun.c
	var arc_r := WHEEL_AT * _u * e
	# The half-disc behind the guns.
	var pts := PackedVector2Array([g])
	for j in 25:
		pts.append(g + Vector2.from_angle(PI + PI * j / 24.0) * (arc_r + WHEEL_R * _u + 10.0))
	_canvas.draw_colored_polygon(pts, Color(INK, 0.55 * clampf(_wheel_t * 1.5, 0.0, 1.0)))
	for it in _wheel_items:
		var c := g.lerp(Vector2(it.c), e)
		var r := float(it.r) * lerpf(0.4, 1.0, clampf(_wheel_t * 1.3, 0.0, 1.0))
		var locked: bool = str(it.lock) != ""
		var here: bool = str(it.id) == str(_ctx.get("gun", ""))
		_canvas.draw_circle(c, r, Color(INK if not here else Color("3a2a10"), 0.85))
		_canvas.draw_arc(c, r, 0, TAU, 32, Color(GOLD if here else CREAM, 0.95 if here else 0.5), 3.0 if here else 2.0, true)
		Icons.draw(_canvas, str(it.id), Rect2(c - Vector2(r, r) * 0.62, Vector2(r, r) * 1.24), Color(CREAM, 0.3 if locked else 1.0))
		if locked:
			Icons.draw(_canvas, "lock", Rect2(c + Vector2(r * 0.15, r * 0.15), Vector2(r, r) * 0.6), GOLD)
		var num := str(int(it.slot) + 1)
		_outlined(c + Vector2(-r * 0.7, -r * 0.55), num, int(0.1 * _u), Color(GOLD, 1.0), 1.0)


func _outlined(at: Vector2, text: String, fs: int, col: Color, a: float) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := at + Vector2(-w * 0.5, 0)
	_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(INK, a))
	_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


static func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


## Overshoots a touch past 1 and settles (the gun wheel springs open).
static func _ease_out_back(x: float) -> float:
	var t := clampf(x, 0.0, 1.0) - 1.0
	return 1.0 + 2.2 * t * t * t + 1.2 * t * t
