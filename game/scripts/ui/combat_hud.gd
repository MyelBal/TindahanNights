class_name CombatHud
extends Control
## Night HUD in the brand style: bottom-left vitals (heart + red health bar with a damage trail, gun with
## ammo pips and reload progress, skill tiles with cooldown sweeps and key badges) and a bottom-center
## hotbar. Fight mode: the hotbar holds your guns (click or 1-4). Build mode: it holds the towers; picking
## one shows a hologram at the cursor that snaps to free pads.

signal slot_pressed(index: int)

const PLUM := Color("2b1d2e")
const GOLD := Color("ffd166")
const CREAM := Color("fff4d6")
const RED := Color("e8433d")
const RED_LIGHT := Color("ff7a6e")
const MUTED := Color("7a6f68")
const SLOT := 64.0
## Phone layout (TouchHud): the minimap's side in the top-left corner (world.gd), and the width the round
## buttons take along the top right.
const TOUCH_MAP := 140.0
const TOUCH_TOP_RESERVE := 290.0
const GAP := 10.0
## How far the PC hotbar (and what sits over it) moved up to make room for the vitals notch under it.
const BOTTOM_LIFT := 85.0

var player: Node
var build := false
## In the forest the top bar shows the expedition (emblem, HOME compass, finds) instead of the night.
var expedition := false
var selected_tower := ""
var _trail := 100.0
var _pump_t := -1.0        # seconds since a reload ended (VitalsNotch's pump), -1 none
var _was_reloading := false
var _hurt_t := -1.0        # seconds since the last hit (the health wing flashes), -1 none
var _last_hp := -1
var _bar: Control
var _store_trail := 1.0
var _shake := 0.0
var _last_store := -1
## The expedition's AMBUSH pill, under the top row; StoreUi puts its toasts below it.
const AMBUSH_TOP := 100.0
const AMBUSH_H := 34.0
var _floats: Array = []   # {text, pos, vel, t, color}
var _last_money := -99999
## Redraw pacing: the HUD repaints at most REDRAW_HZ times a second, at once when a number it shows changes.
const REDRAW_HZ := 30.0
var _since_draw := 1.0
var _draw_sig := []
## Style boxes by (color, radius, antialiasing): _round_rect used to build a new one per call, dozens a frame.
var _boxes := {}
## The hotbar's slots, rebuilt only when what they show changes (see _slots_key).
var _slots_cache: Array = []
var _slots_sig := []
## Overtime arrows: the straggler list is refreshed 5 times a second, not every frame, and capped.
const STRAGGLER_MAX := 20
const STRAGGLER_REFRESH_MSEC := 200
var _stragglers: Array = []
var _stragglers_stamp := -STRAGGLER_REFRESH_MSEC


## Money that changed: a "+₱" floats up from the money widget, a "-₱" falls down from it.
func money_float(delta_money: int) -> void:
	if delta_money == 0:
		return
	var up := delta_money > 0
	_floats.append({"text": ("+₱%d" if up else "-₱%d") % absi(delta_money), "pos": money_anchor() + Vector2(randf_range(-8, 8), 0),
		"vel": Vector2(0, -16 if up else 70), "t": 1.4, "color": Color("9be38b") if up else Color("ff8a7a")})


## Beside the money pill, not on it: the pill touches the top of the screen, and a "+₱" rising from its
## middle went under it and off the screen.
func money_anchor() -> Vector2:
	var mr: Rect2 = _top_rects().money
	return Vector2(mr.end.x + 10, mr.position.y + 24)


## The phone controls are on (Touch autoload): the HUD makes room for them (TouchHud) and drops what the
## buttons already show (the skill slots, the key badges, the lock-on hint).
func _touch_on() -> bool:
	var t := get_node_or_null("/root/Touch")
	return t != null and bool(t.active)


## Where the night's top bar sits: centred on a PC; on a phone, narrower and between the minimap (top left)
## and the pause / more / view buttons (top right), so none of them cover it.
func _top_rects() -> Dictionary:
	if not _touch_on():
		var cx := size.x * 0.5
		return {"emblem": Rect2(cx - 430, 18, 170, 52), "timer": Rect2(cx - 430, HudRows.PC_TIMER_Y, 170, HudRows.PC_TIMER_H),
			"store": Rect2(cx - 240, 22, 480, 34), "money": Rect2(cx + 260, 22, 150, 34)}
	var safe: Rect2 = get_node("/root/Touch").safe_rect()
	var left := safe.position.x + TOUCH_MAP + 24.0
	var right := safe.end.x - TOUCH_TOP_RESERVE
	var w := 140.0 + 14.0 + 280.0 + 14.0 + 120.0
	var x := maxf(left, (left + right - w) * 0.5)
	var y := safe.position.y + HudRows.TOUCH_TOP
	# Left-handed the map and the round buttons swap corners: the group moves with them, still reading left to right.
	x = (get_node("/root/Touch").hand_rect(Rect2(x, y, w, 0.0)) as Rect2).position.x
	return {"emblem": Rect2(x, y, 140, 52), "timer": Rect2(x, y + HudRows.TIMER_DROP, 140, 30),
		"store": Rect2(x + 154 + 16, y + 4, 280 - 16, 34), "money": Rect2(x + 448, y + 4, 120, 34)}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.gui_input.connect(_bar_input)
	_bar.draw.connect(_draw_bar)
	add_child(_bar)


func _process(delta: float) -> void:
	if not visible:
		return
	var night: Dictionary = GameState.s.get("night", {})
	var shp := int(GameState.s.get("store_hp", StoreRules.STORE_HP_MAX))
	var shp_max := StoreRules.store_hp_max(GameState.s)
	if _last_store >= 0 and shp < _last_store:
		_shake = 0.35
	_last_store = shp
	_shake = maxf(0.0, _shake - delta)
	var frac := clampf(float(shp) / shp_max, 0.0, 1.0)
	_store_trail = move_toward(_store_trail, frac, delta * 0.4) if _store_trail > frac else frac
	var money := int(GameState.s.get("money", 0))
	if _last_money != -99999 and money != _last_money:
		money_float(money - _last_money)
	_last_money = money
	for f in _floats:
		f.t = float(f.t) - delta
		f.pos = f.pos + f.vel * delta
		f.vel = f.vel * (1.0 - 1.5 * delta)
	_floats = _floats.filter(func(f): return float(f.t) > 0.0)
	if is_instance_valid(player):
		_trail = move_toward(_trail, float(player.hp), maxf(10.0, (_trail - float(player.hp)) * 2.5) * delta) if _trail > float(player.hp) else float(player.hp)
		var reloading: bool = float(player.reload_t) > 0.0
		if _was_reloading and not reloading:
			_pump_t = 0.0   # the magazine is back in: pump
		_was_reloading = reloading
		if _last_hp >= 0 and int(player.hp) < _last_hp:
			_hurt_t = 0.0
		_last_hp = int(player.hp)
	_pump_t = _pump_t + delta if _pump_t >= 0.0 and _pump_t + delta < VitalsNotch.PUMP_SEC else -1.0
	_hurt_t = _hurt_t + delta if _hurt_t >= 0.0 and _hurt_t + delta < VitalsNotch.HURT_SEC else -1.0
	var n := _slots().size()   # 4 guns, or 5+ towers in build mode
	var w := SLOT * n + GAP * (n - 1)
	_bar.position = Vector2((size.x - w) * 0.5, size.y - SLOT - 22 - BOTTOM_LIFT)
	# A phone has no hotbar: the gun wheel (TouchHud) picks guns, a tap on a pad picks towers.
	_bar.visible = not _touch_on()
	_bar.size = Vector2(w, SLOT)
	# Repaint at 30 Hz, or at once when a shown number changes (the animated bits are smooth enough at 30).
	_since_draw += delta
	var sig := [money, shp, n, selected_tower, build, expedition, size, int(_pump_t * 30.0), int(_hurt_t * 30.0)]
	if is_instance_valid(player):
		sig.append_array([int(player.hp), int(player.ammo), player.gun, int(float(player.reload_t) * 30.0) if player.reload_t > 0.0 else -1,
			ceili(float(player.melee_cd)), ceili(float(player.dash_cd)), ceili(float(player.heal_cd)), ceili(float(player.kidlat_cd)),
			bool(player.kidlat_aiming)])
	if HudPacing.redraw_due(_draw_sig, sig, _since_draw, REDRAW_HZ):
		_draw_sig = sig
		_since_draw = 0.0
		queue_redraw()
		_bar.queue_redraw()


## True when the screen point is on the hotbar (world clicks there are ignored).
func hotbar_has_point(p: Vector2) -> bool:
	return visible and _bar.visible and Rect2(_bar.global_position, _bar.size).has_point(p)


func _slots() -> Array:
	# Cached: this ran twice a frame. It is rebuilt only when what the slots show changes.
	var s: Dictionary = GameState.s
	var sig := [build, selected_tower, int(s.get("money", 0)), s.get("guns", {}).hash(),
		(player.gun if is_instance_valid(player) else ""), (TowerRules.loadout(s, GameState.my_seat()) if build else [])]
	if sig == _slots_sig and not _slots_cache.is_empty():
		return _slots_cache
	_slots_sig = sig
	_slots_cache = _build_slots()
	return _slots_cache


func _build_slots() -> Array:
	var out := []
	if build:
		for t in TowerRules.loadout(GameState.s, GameState.my_seat()):
			var cost := TowerRules.build_cost(t)
			out.append({"icon": t, "label": "₱%d" % cost, "on": t == selected_tower, "ok": int(GameState.s.money) >= cost})
		while out.size() < TowerRules.LOADOUT_SIZE:   # empty slots: filled by unlocking lines in the Armory
			out.append({"icon": "", "label": "", "on": false, "ok": false, "empty": true})
	else:
		for g in GunRules.ORDER:
			var owned: bool = GameState.s.get("guns", {}).has(g)
			out.append({"icon": g if owned else "lock", "label": GunRules.GUNS[g].name if owned else GunRules.lock_tag(GameState.s, g),
				"on": is_instance_valid(player) and player.gun == g, "ok": owned})
	return out


func _bar_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := int(e.position.x / (SLOT + GAP))
		if i >= 0 and i < _slots().size() and e.position.x - i * (SLOT + GAP) <= SLOT:
			slot_pressed.emit(i)
			_bar.accept_event()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	_draw_stragglers()
	_draw_lock()
	_draw_floats()
	_draw_kidlat_hint()
	# --- top bar: night and wave, store health, money (or the forest's)
	if expedition:
		_draw_forest_top()
	else:
		_draw_top()
	var lay := _draw_notch()
	if _touch_on():
		if build and not TowerUI.open:   # (the PC shows this over its hotbar; a phone has none)
			var f := get_theme_default_font()
			var hint := "BUILD   tap a glowing pad for a tower, a tower to upgrade it"
			var hy := float(lay.medal_c.y) - float(lay.medal) - 16.0   # over the gun button in the notch
			draw_string_outline(f, Vector2(0, hy), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, 5, Ornate.INK)
			draw_string(f, Vector2(0, hy), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, CREAM)
	else:
		_draw_skills()


## The vitals notch at the bottom centre (VitalsNotch): health, the gun and its rounds. Returns its layout.
func _draw_notch() -> Dictionary:
	var phone := {}
	if _touch_on():
		# Round the gun button where TouchHud puts it by default (a moved button does not drag the notch along).
		var t := get_node("/root/Touch")
		var safe: Rect2 = t.safe_rect()
		var u: float = float(t.ui_per_inch()) * float(t.control_size)
		var r := TouchHud.GUN_R * u
		phone = {"center": Vector2(safe.get_center().x, safe.end.y - 0.12 * u - r), "r": r}
	var lay := VitalsNotch.layout(size, phone)
	var st: Dictionary = player._gun_stats()
	var d := lay.duplicate()
	d.merge({"hp": int(player.hp), "trail": _trail, "hurt_t": _hurt_t, "gun": str(player.gun), "ammo": int(player.ammo),
		"mag": int(st.mag), "reload": (1.0 - float(player.reload_t) / maxf(0.01, float(st.reload))) if float(player.reload_t) > 0.0 else -1.0,
		"pump_t": _pump_t, "key": "" if _touch_on() else "R", "font": get_theme_default_font()})
	if not phone.is_empty():
		var hud: TouchHud = get_node("/root/Touch").hud
		if hud != null and (hud.editing or Touch.layout.has("gun")):
			d["medal"] = 0.0   # the player moved the gun button away (or is moving it): TouchHud draws it
		elif hud != null:
			d["press"] = hud.press_of("gun")
			d["wheel"] = hud.gun_in_notch()   # (no gun button in build mode: the medallion shows, without the caret)
	VitalsNotch.draw(self, d)
	return lay


## The PC skill slots with their keys, bottom left (health and the rounds: the vitals notch, bottom centre).
func _draw_skills() -> void:
	var f := get_theme_default_font()
	var x := 24.0
	var sy := size.y - 78.0
	var st: Dictionary = player._gun_stats()
	var ms := GunRules.melee_stats(GameState.s)
	var gs: Dictionary = GameState.s
	var skills := [[GunRules.melee(gs), "V", player.melee_cd, float(ms.cd), "whirl"],
		["dash", "C", player.dash_cd, float(SkillRules.stats(gs, "dash").cd), "dash"],
		["heal", "H", player.heal_cd, float(SkillRules.stats(gs, "heal").cd), "heal"], ["reload", "R", player.reload_t, float(st.reload), ""]]
	if GunRules.has_kidlat(gs):
		skills.append(["kidlat", "L", float(player.kidlat_cd), float(SkillRules.stats(gs, "kidlat").cd), "kidlat"])
	if GunRules.has_tsinelas(gs):   # slippers left (ready while any are left; the bar shows the next one coming back)
		skills.append(["tsinelas", "G", 0.0 if int(player.slippers) > 0 else float(player.slipper_t), float(SkillRules.stats(gs, "tsinelas").recharge), "tsinelas"])
	Ornate.plate(self, Rect2(x - 12, sy - 14, skills.size() * 54 + 16, 46 + 42))
	for i in skills.size():
		var sk: Array = skills[i]
		var r := Rect2(x + i * 54, sy, 46, 46)
		var ready: bool = float(sk[2]) <= 0.0
		Ornate.slot(self, r, false, ready)
		Icons.draw(self, sk[0], r.grow(-9), CREAM if ready else Color(CREAM, 0.35))
		if not ready:
			var frac := clampf(float(sk[2]) / float(sk[3]), 0.0, 1.0)
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * frac)), Color(0, 0, 0, 0.45))
			draw_string(f, r.position + Vector2(0, 30), "%.0f" % ceilf(float(sk[2])), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, CREAM)
		_key_badge(Vector2(r.position.x + r.size.x * 0.5, r.end.y + 2), sk[1])
		if str(sk[4]) != "" and SkillRules.level(gs, str(sk[4])) > 1:   # the skill's level, in its colour
			var sid := str(sk[4])
			draw_string(f, r.position + Vector2(3, 13), "Lv%d" % SkillRules.level(gs, sid), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, SkillRules.stats(gs, sid).color)
		if sk[0] == "kidlat" and bool(player.kidlat_aiming):
			draw_rect(r.grow(2), SkillRules.stats(gs, "kidlat").color, false, 2.0)
		if sk[0] == "tsinelas":
			draw_string(f, r.position + Vector2(r.size.x - 14, 14), str(int(player.slippers)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)


## Overtime: red arrows at the screen edge (or over them, when on screen) pointing at the last creatures.
## Kidlat aim mode: what the buttons do, over the hotbar.
func _draw_kidlat_hint() -> void:
	if not bool(player.kidlat_aiming):
		return
	var f := get_theme_default_font()
	var c: Color = SkillRules.stats(GameState.s, "kidlat").color
	var text := "KIDLAT   FIRE: strike   KIDLAT: cancel" if _touch_on() else "KIDLAT   Left click: strike   L or right click: cancel"
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 36.0
	var r := Rect2((size.x - w) * 0.5, size.y - SLOT - 76 - BOTTOM_LIFT, w, 34)
	_round_rect(r, Color(0.08, 0.06, 0.12, 0.8), 10)
	draw_rect(r, Color(c, 0.9), false, 2.0)
	draw_string(f, r.position + Vector2(18, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, c.lightened(0.5))


func _draw_stragglers() -> void:
	var nn: Dictionary = GameState.s.get("night", {})
	if int(nn.get("left", 999)) > 40 or int(nn.get("prep", 0)) > 0:   # the last 40 s before sunrise
		return
	var w := get_tree().current_scene
	var enemies := w.get_node_or_null("Enemies") if w else null
	var cam := get_viewport().get_camera_3d()
	if enemies == null or cam == null:
		return
	var f := get_theme_default_font()
	var me: Node3D = player
	var now := Time.get_ticks_msec()
	if now - _stragglers_stamp >= STRAGGLER_REFRESH_MSEC:   # the list changes slowly: 5 times a second, no sort, capped
		_stragglers_stamp = now
		_stragglers.clear()
		for e in enemies.get_children():
			if e.visible and e.get("health") and not e.health.is_dead():
				_stragglers.append(e)
				if _stragglers.size() >= STRAGGLER_MAX:
					break
	var pulse := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.01)
	for e in _stragglers:   # a bobbing red arrow over each straggler's head (only where it is on screen)
		if not is_instance_valid(e) or not e.visible:
			continue
		var p3: Vector3 = (e.aim_point() if e.has_method("aim_point") else e.global_position + Vector3(0, 0.9, 0)) + Vector3(0, 1.5, 0)
		if cam.is_position_behind(p3):
			continue
		var sp := cam.unproject_position(p3)
		if not Rect2(Vector2.ZERO, size).has_point(sp):
			continue
		var at := sp + Vector2(0, -12.0 + sin(Time.get_ticks_msec() * 0.008) * 6.0)
		var dir := Vector2.DOWN
		var tip := at + dir * 26.0
		var side := dir.orthogonal() * 17.0
		draw_colored_polygon(PackedVector2Array([tip, at - dir * 10.0 + side, at - dir * 4.0, at - dir * 10.0 - side]), Color(RED, pulse))
		var dist := int(e.global_position.distance_to(me.global_position))
		draw_string(f, at - dir * 30.0 - Vector2(20, -6), "%dm" % dist, HORIZONTAL_ALIGNMENT_CENTER, 40, 14, CREAM)


## Lock-on brackets around the locked creature, with its name.
func _draw_lock() -> void:
	var t = player.get("lock_target")
	var cam := get_viewport().get_camera_3d()
	if t == null or not is_instance_valid(t) or cam == null:
		var fp := bool(player.get("fps"))
		var hint := ("Lock on: waiting for the next one   " + ("[Ctrl] off" if fp else "release [Right mouse] to stop")) \
			if bool(player.get("lock_chain")) else ("[Ctrl] lock on   [Tab] next target" if fp else "Hold [Right mouse] to lock on   [Tab] next target")
		_lock_hint(hint, Color(CREAM, 0.6))
		return
	var p: Vector3 = (t as Node3D).global_position + Vector3(0, 1.1, 0)
	if cam.is_position_behind(p):
		return
	var c := cam.unproject_position(p)
	var r := 34.0 + sin(Time.get_ticks_msec() * 0.01) * 3.0
	var col := Color("ff5c5c")
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var corner := c + Vector2(sx * r, sy * r)
			draw_line(corner, corner - Vector2(sx * 12, 0), col, 3.0)
			draw_line(corner, corner - Vector2(0, sy * 12), col, 3.0)
	draw_circle(c, 3.0, col)
	var nm := FolkloreModels.display_name(str(t.get("type")))
	draw_string_outline(get_theme_default_font(), c + Vector2(-80, -r - 10), nm, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, 5, Ornate.INK)
	draw_string(get_theme_default_font(), c + Vector2(-80, -r - 10), nm, HORIZONTAL_ALIGNMENT_CENTER, 160, 15, CREAM)
	_lock_hint("LOCKED  %s   [Tab] next target" % ("[Ctrl] release" if bool(player.get("fps")) else "release [Right mouse] to stop"), col)


## Right-aligned just above the minimap (world.gd puts it 230 px square, 20 px in from the bottom-right corner;
## its N marker pokes about 15 px above that): along the bottom edge the longer third-person hint ran under it.
func _lock_hint(text: String, col: Color) -> void:
	if _touch_on():
		return   # a phone locks on by holding fire still (TouchHud): the keyboard hint means nothing there
	draw_string(get_theme_default_font(), Vector2(size.x - 620, size.y - 274), text, HORIZONTAL_ALIGNMENT_RIGHT, 600, 14, col)


func _key_badge(center_top: Vector2, key: String) -> void:
	var f := get_theme_default_font()
	var w := maxf(18.0, f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10)
	var r := Rect2(center_top - Vector2(w * 0.5, 0), Vector2(w, 16))
	_round_rect(r, GOLD, 4)
	draw_string(f, r.position + Vector2(0, 12), key, HORIZONTAL_ALIGNMENT_CENTER, w, 12, PLUM)


func _round_rect(r: Rect2, c: Color, radius: int) -> void:
	draw_style_box(_box(c, radius, true), r)


## A flat rounded style box, made once per (color, radius, antialiasing) and reused. Every caller passes a fixed
## color today; the cap is a safety net so an animated color (a fading alpha, a lerped bar) added later cannot
## grow this cache for the whole session: past 256 boxes it starts over.
func _box(c: Color, radius: int, aa: bool) -> StyleBoxFlat:
	if _boxes.size() > 256:
		_boxes.clear()
	var key := [c, radius, aa]
	var sb: StyleBoxFlat = _boxes.get(key)
	if sb == null:
		sb = StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(radius)
		sb.anti_aliasing = aa
		_boxes[key] = sb
	return sb


## The hotbar is drawn by the bar control (so it gets its own mouse input).
func _draw_bar() -> void:
	if not is_instance_valid(player):
		return
	var f := get_theme_default_font()
	var slots := _slots()
	Ornate.plate(_bar, Rect2(-14, -12, _bar.size.x + 28, SLOT + 24))
	for i in slots.size():
		var sl: Dictionary = slots[i]
		var r := Rect2(i * (SLOT + GAP), 0, SLOT, SLOT)
		if sl.get("empty", false):   # an empty slot: a dashed outline and a faint plus, nothing to read
			var dc := Color(CREAM, 0.22)
			var inner := r.grow(-3)
			for k in range(0, 4):
				var a: Vector2 = [inner.position, inner.position + Vector2(inner.size.x, 0), inner.end, inner.position + Vector2(0, inner.size.y)][k]
				var b: Vector2 = [inner.position + Vector2(inner.size.x, 0), inner.end, inner.position + Vector2(0, inner.size.y), inner.position][k]
				_bar.draw_dashed_line(a, b, dc, 1.5, 5.0)
			var c := r.get_center()
			_bar.draw_line(c - Vector2(8, 0), c + Vector2(8, 0), dc, 2.0)
			_bar.draw_line(c - Vector2(0, 8), c + Vector2(0, 8), dc, 2.0)
			continue
		var lift := 4.0 if sl.on else 0.0
		r.position.y -= lift
		Ornate.slot(_bar, r, sl.on, sl.ok)
		var ic := Color(CREAM if sl.ok else MUTED)
		Icons.draw(_bar, sl.icon, Rect2(r.position + Vector2(12, 8), Vector2(SLOT - 24, SLOT - 28)), ic)
		_bar.draw_string(f, r.position + Vector2(0, SLOT - 7), sl.label, HORIZONTAL_ALIGNMENT_CENTER, SLOT, 12 if sl.label.length() <= 8 else 10,   # "Needs Rifle" fits
			GOLD if sl.on else (CREAM if sl.ok else Color(RED_LIGHT, 0.9) if build else MUTED))
		var kb := Rect2(r.position + Vector2(-6, -6), Vector2(18, 18))
		_bar.draw_style_box(_box(GOLD if sl.on else CREAM, 9, false), kb)
		_bar.draw_string(f, kb.position + Vector2(0, 14), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 18, 12, PLUM)
	var title := "BUILD  click a glowing pad   1-5 other tower   right click: none" if build else ""
	if title != "":
		_bar.draw_string(f, Vector2(-120, -22), title, HORIZONTAL_ALIGNMENT_CENTER, _bar.size.x + 240, 15, CREAM)


## Forest top bar: FOREST emblem | compass to the HOME portal (arrow turns with your view, distance) |
## money; under the compass, chips for coins found, chests opened and creatures defeated; a pulsing
## AMBUSH warning while forest creatures are close.
func _draw_forest_top() -> void:
	var f := get_theme_default_font()
	var e: Dictionary = GameState.s.get("expedition", {})
	var rects := _top_rects()
	var er: Rect2 = rects.emblem
	Ornate.plate(self, er, false)
	var et := float(e.get("t", 0.0))
	var dusky := ExpeditionRules.dusk(et) > 0.0
	draw_string(f, er.position + Vector2(0, 24), "DUSK" if dusky else "FOREST", HORIZONTAL_ALIGNMENT_CENTER, er.size.x, 18, Color("ff9a5a") if dusky else Color("8fd3a0"))
	# Daylight left: sunset sends everyone home (red and pulsing in the last 10 s).
	var lf := int(ceil(ExpeditionRules.left(et)))
	draw_string(f, er.position + Vector2(6, 45), "SUNSET", HORIZONTAL_ALIGNMENT_CENTER, er.size.x * 0.55, 13, Color(CREAM, 0.75))
	_countdown(f, er.position + Vector2(er.size.x * 0.76, 40), "%d:%02d" % [lf / 60, lf % 60], 15, Color("ffd166") if dusky else CREAM, lf, "sunset")
	# Compass to HOME.
	var cr := Rect2((rects.store as Rect2).position - Vector2(0, 4), Vector2((rects.store as Rect2).size.x, 42))
	Ornate.plate(self, cr, false)
	var world := get_tree().current_scene
	var exp_world: Node = world.get("_exp") if world else null
	var dist := 0.0
	var ang := 0.0
	if exp_world and is_instance_valid(player) and exp_world.get("home_portal"):
		var to: Vector3 = exp_world.home_portal.global_position - player.global_position
		to.y = 0.0
		dist = to.length()
		var cam := get_viewport().get_camera_3d()
		if cam and dist > 0.1:
			var fwd := -cam.global_transform.basis.z
			ang = Vector2(fwd.x, fwd.z).angle_to(Vector2(to.x, to.z))
	var ac := cr.position + Vector2(40, 21)
	draw_circle(ac, 15.0, Color(Ornate.INK, 0.9))
	var d := Vector2(0, -1).rotated(ang)
	draw_colored_polygon(PackedVector2Array([ac + d * 12.0, ac + d.rotated(2.5) * 8.0, ac - d * 3.0, ac + d.rotated(-2.5) * 8.0]), Color("c37bff"))
	var home_text := "HOME PORTAL  %d m" % int(dist) if dist > 3.0 else ("HOME PORTAL  here: walk in to go home" if cr.size.x > 400.0 else "HOME: walk in")
	draw_string(f, cr.position + Vector2(66, 27), home_text, HORIZONTAL_ALIGNMENT_LEFT, cr.size.x - 80, 16, CREAM)
	# Finds.
	var chests := (e.get("opened", []) as Array).size()
	var chips := [["coin", "₱%d found" % int(e.get("coins", 0)), GOLD], ["lock", "%d chest%s" % [chests, "" if chests == 1 else "s"], CREAM],
		["walis", "%d defeated" % int(e.get("kills", 0)), CREAM]]
	# Each as wide as its words, the row centred under the compass.
	var widths := chips.map(func(ch: Array) -> float: return 30.0 + ceilf(f.get_string_size(ch[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x) + 18.0)
	var x: float = cr.get_center().x - (float(widths[0]) + float(widths[1]) + float(widths[2]) + 12.0) * 0.5
	for k in chips.size():
		var ch: Array = chips[k]
		var w: float = widths[k]
		var r := Rect2(x, cr.end.y + 6.0, w, 26)
		draw_colored_polygon(Ornate.hex(r), Color(Ornate.INK, 0.85))
		Icons.draw(self, ch[0], Rect2(r.position + Vector2(8, 4), Vector2(18, 18)), ch[2])
		draw_string(f, r.position + Vector2(30, 18), ch[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ch[2])
		x += w + 6.0
	# Money (same widget as at night).
	var mr: Rect2 = rects.money
	draw_colored_polygon(Ornate.hex(mr), Color(Ornate.INK, 0.9))
	Ornate.outline(self, Ornate.hex(mr), Ornate.LINE, 1.6)
	Icons.draw(self, "coin", Rect2(mr.position + Vector2(10, 4), Vector2(26, 26)), GOLD)
	draw_string(f, mr.position + Vector2(40, 23), "₱%d" % int(GameState.s.get("money", 0)), HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 46, 17, GOLD)
	# Ambush warning.
	var en := world.get_node_or_null("Enemies") if world else null
	var near := 0
	if en and is_instance_valid(player):
		for z in en.get_children():
			if z is Node3D and z.visible and z.global_position.distance_squared_to(player.global_position) < 484.0:
				near += 1
	if near > 0:
		var pulse := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.006))
		var wr := Rect2(cr.get_center().x - 110, AMBUSH_TOP, 220, AMBUSH_H)
		draw_colored_polygon(Ornate.hex(wr), Color(RED, 0.85 * pulse))
		draw_string(f, wr.position + Vector2(0, 24), "AMBUSH!  %d nearby" % near, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x, 17, CREAM)


## Top center: night emblem with wave pips | store health bar (shakes when hit) | money.
const WaveDirector := preload("res://scripts/wave_director.gd")   # no class_name
var _tick_val := {}   # countdown key -> last second shown
var _tick_at := {}    # countdown key -> when that second began (ms)


## A countdown number centered at `c`. In its last 10 seconds it turns red and zooms on every tick (a
## pop that settles), with a red glow behind it and a click each second from 5.
func _countdown(f: Font, c: Vector2, text: String, fsize: int, col: Color, secs: int, key: String) -> void:
	var now := Time.get_ticks_msec()
	if int(_tick_val.get(key, -99)) != secs:
		_tick_val[key] = secs
		_tick_at[key] = now
		if secs >= 0 and secs <= 5 and secs > 0:
			Sfx.play("click", null, -10.0 + (5 - secs) * 1.5)
	var hot := secs >= 0 and secs <= 10
	var pop := clampf(1.0 - float(now - int(_tick_at.get(key, 0))) / 450.0, 0.0, 1.0) if hot else 0.0
	var sc := (1.18 + 0.5 * pop * pop) if hot else 1.0
	var c2: Color = Color("ff3b3b").lerp(Color.WHITE, pop * 0.55) if hot else col
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	if hot:
		draw_circle(c, 13.0 * sc, Color(1.0, 0.15, 0.15, 0.18 + 0.3 * pop))
	draw_set_transform(c, 0.0, Vector2(sc, sc))
	draw_string(f, Vector2(-w * 0.5, fsize * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, c2)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_top() -> void:
	var f := get_theme_default_font()
	var n: Dictionary = GameState.s.get("night", {})
	var rects := _top_rects()
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 6.0 * (_shake / 0.35) if _shake > 0.0 else Vector2.ZERO
	# Night emblem
	var er: Rect2 = rects.emblem
	Ornate.plate(self, er, false)
	draw_string(f, er.position + Vector2(0, 24), "SIEGE" if SiegeRules.on(GameState.s) else "NIGHT %d" % int(GameState.s.get("day", 1)), HORIZONTAL_ALIGNMENT_CENTER, er.size.x, 18, GOLD)
	var waves := maxi(1, int(n.get("waves", 10)))
	var wave := int(n.get("wave", 0))
	var wtxt := ("WAVE %d/%d" % [wave, waves]) if wave > 0 else ("%d WAVES" % waves)
	if SiegeRules.on(GameState.s):
		wtxt = "WAVE %d" % maxi(1, wave)
	if int(n.get("speed", 1)) == 2 and int(n.get("prep", 0)) <= 0:
		wtxt += " ▶▶"
	if n.has("left") and int(n.get("prep", 0)) <= 0 and not SiegeRules.on(GameState.s):   # the whole night's countdown, beside the wave number
		draw_string(f, er.position + Vector2(6, 45), wtxt, HORIZONTAL_ALIGNMENT_CENTER, er.size.x * 0.6, 15, CREAM)
		var lf := int(n.left)
		_countdown(f, er.position + Vector2(er.size.x * 0.8, 40), "%d:%02d" % [lf / 60, lf % 60], 15, CREAM, lf, "night")
	else:
		draw_string(f, er.position + Vector2(0, 45), wtxt, HORIZONTAL_ALIGNMENT_CENTER, er.size.x, 15, CREAM)
	# Each wave's own timer: the countdown to the next wave, with a bar that fills as it comes.
	if wave > 0 and int(n.get("prep", 0)) <= 0 and n.has("next_in"):
		var tr: Rect2 = rects.timer
		Ornate.plate(self, tr, false)
		var nx := int(n.next_in)
		var label := "FINAL WAVE" if nx < 0 else ("NEXT WAVE  %d:%02d" % [nx / 60, nx % 60])
		var soon := nx >= 0 and nx <= 10
		if nx < 0:
			draw_string(f, tr.position + Vector2(0, 19), label, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 14, GOLD)
		else:
			var nfs := 14 if tr.size.x >= 160.0 else 12   # the phone's badge is narrower
			draw_string(f, tr.position + Vector2(10, 14.0 + nfs * 0.36), "NEXT WAVE", HORIZONTAL_ALIGNMENT_LEFT, -1, nfs, Color("ff6b6b") if soon else GOLD)
			_countdown(f, tr.position + Vector2(tr.size.x - 30.0, 14), "%d:%02d" % [nx / 60, nx % 60], 15, GOLD, nx, "wave")
		if nx >= 0:
			var gap := SiegeRules.gap(wave) if SiegeRules.on(GameState.s) else WaveDirector.wave_slot(waves)
			var k := clampf(1.0 - float(nx) / gap, 0.0, 1.0)
			draw_rect(Rect2(tr.position + Vector2(14, 24), Vector2(tr.size.x - 28, 3)), Color(0, 0, 0, 0.35))
			draw_rect(Rect2(tr.position + Vector2(14, 24), Vector2((tr.size.x - 28) * k, 3)), Color("ff6b6b") if soon else GOLD)
	# Store health
	var sr: Rect2 = rects.store
	var shp := int(GameState.s.get("store_hp", StoreRules.STORE_HP_MAX))
	var shp_max := StoreRules.store_hp_max(GameState.s)
	var frac := clampf(float(shp) / shp_max, 0.0, 1.0)
	var hit := _shake > 0.0
	var fill := Color("ffd166").lerp(Color("e8433d"), 1.0 - frac)
	if hit:
		fill = Color.WHITE.lerp(fill, 1.0 - _shake / 0.35)
	Ornate.bar(self, Rect2(sr.position + shake, sr.size), frac, fill, _store_trail)
	Icons.draw(self, "heart", Rect2(sr.position + shake + Vector2(-16, -6), Vector2(44, 44)), Color("ff5c7a"))
	draw_string(f, sr.position + shake + Vector2(0, 23), "%s   %d / %d" % [str(StoreTiers.tier(GameState.s).name).to_upper(), shp, shp_max], HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 15, Ornate.INK if frac > 0.5 else CREAM)
	Ornate.star(self, sr.position + Vector2(sr.size.x + 4, 2) + shake, 9.0, Ornate.LINE)
	# Money
	var mr: Rect2 = rects.money
	draw_colored_polygon(Ornate.hex(mr), Color(Ornate.INK, 0.9))
	Ornate.outline(self, Ornate.hex(mr), Ornate.LINE, 1.6)
	Icons.draw(self, "coin", Rect2(mr.position + Vector2(10, 4), Vector2(26, 26)), GOLD)
	draw_string(f, mr.position + Vector2(40, 23), "₱%d" % int(GameState.s.get("money", 0)), HORIZONTAL_ALIGNMENT_LEFT, mr.size.x - 46, 17, GOLD)


func _draw_floats() -> void:
	var f := get_theme_default_font()
	for fl in _floats:
		var a := clampf(float(fl.t) / 0.6, 0.0, 1.0)
		draw_string_outline(f, fl.pos, fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(Ornate.INK, a))
		draw_string(f, fl.pos, fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(fl.color, a))
