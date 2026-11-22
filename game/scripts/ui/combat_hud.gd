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
const GAP := 10.0

var player: Node
var build := false
var selected_tower := ""
var _trail := 100.0
var _bar: Control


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
	if is_instance_valid(player):
		_trail = move_toward(_trail, float(player.hp), maxf(10.0, (_trail - float(player.hp)) * 2.5) * delta) if _trail > float(player.hp) else float(player.hp)
	var w := SLOT * 4 + GAP * 3
	_bar.position = Vector2((size.x - w) * 0.5, size.y - SLOT - 22)
	_bar.size = Vector2(w, SLOT)
	queue_redraw()
	_bar.queue_redraw()


## True when the screen point is on the hotbar (world clicks there are ignored).
func hotbar_has_point(p: Vector2) -> bool:
	return visible and Rect2(_bar.global_position, _bar.size).has_point(p)


func _slots() -> Array:
	var out := []
	if build:
		for t in TowerRules.ORDER:
			var cost := TowerRules.build_cost(t)
			out.append({"icon": t, "label": "₱%d" % cost, "on": t == selected_tower, "ok": int(GameState.s.money) >= cost})
	else:
		for g in GunRules.ORDER:
			var owned: bool = GameState.s.get("guns", {}).has(g)
			out.append({"icon": g if owned else "lock", "label": GunRules.GUNS[g].name if owned else "Locked",
				"on": is_instance_valid(player) and player.gun == g, "ok": owned})
	return out


func _bar_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := int(e.position.x / (SLOT + GAP))
		if i >= 0 and i < 4 and e.position.x - i * (SLOT + GAP) <= SLOT:
			slot_pressed.emit(i)
			_bar.accept_event()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var f := get_theme_default_font()
	var x := 24.0
	var y := size.y - 168.0
	# --- vitals panel
	draw_style_box(UiKit.panel_style(RED, Color(PLUM, 0.82), 0), Rect2(x - 12, y - 14, 330, 156))
	# Health
	Icons.draw(self, "heart", Rect2(x, y, 28, 28), RED)
	var bx := x + 38
	var bw := 236.0
	var hp := clampf(float(player.hp) / 100.0, 0.0, 1.0)
	_round_rect(Rect2(bx, y + 4, bw, 20), Color("1a111c"), 6)
	_round_rect(Rect2(bx, y + 4, bw * clampf(_trail / 100.0, 0.0, 1.0), 20), Color(RED_LIGHT, 0.55), 6)
	if hp > 0.0:
		_round_rect(Rect2(bx, y + 4, maxf(12.0, bw * hp), 20), RED if hp > 0.3 else Color("ff2d2d").lerp(RED, absf(sin(Time.get_ticks_msec() * 0.008))), 6)
		_round_rect(Rect2(bx + 3, y + 6, maxf(6.0, bw * hp - 6), 6), Color(1, 1, 1, 0.22), 3)
	for i in range(1, 10):
		draw_line(Vector2(bx + bw * i / 10.0, y + 6), Vector2(bx + bw * i / 10.0, y + 22), Color(PLUM, 0.5), 1.0)
	draw_string(f, Vector2(bx + bw - 34, y + 20), str(int(player.hp)), HORIZONTAL_ALIGNMENT_RIGHT, 30, 16, CREAM)
	# Gun and ammo
	var gy := y + 40
	var st: Dictionary = player._gun_stats()
	Icons.draw(self, player.gun, Rect2(x - 2, gy - 2, 34, 30), CREAM)
	draw_string(f, Vector2(bx, gy + 12), GunRules.GUNS[player.gun].name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD)
	if player.reload_t > 0.0:
		var prog: float = 1.0 - float(player.reload_t) / float(st.reload)
		_round_rect(Rect2(bx, gy + 18, bw, 8), Color("1a111c"), 4)
		_round_rect(Rect2(bx, gy + 18, bw * prog, 8), GOLD, 4)
		Icons.draw(self, "reload", Rect2(bx + bw - 20, gy - 4, 18, 18), GOLD)
	else:
		var mag := int(st.mag)
		var ammo := maxi(int(player.ammo), 0)
		var pw := minf(9.0, (bw - 4) / mag - 2.0)
		for i in mag:
			var c := CREAM if i < ammo else Color(CREAM, 0.18)
			_round_rect(Rect2(bx + i * (pw + 2), gy + 17, pw, 11), c, 2)
		draw_string(f, Vector2(bx + bw - 60, gy + 12), "%d/%d" % [ammo, mag], HORIZONTAL_ALIGNMENT_RIGHT, 60, 15, CREAM if ammo > mag / 4 else RED_LIGHT)
	# Skills
	var sy := gy + 42
	var skills := [["walis", "V", player.melee_cd, GunRules.MELEE_COOLDOWN], ["dash", "Shift", player.dash_cd, GunRules.DASH_COOLDOWN],
		["heal", "H", player.heal_cd, GunRules.HEAL_COOLDOWN], ["reload", "R", player.reload_t, float(st.reload)]]
	for i in skills.size():
		var sk: Array = skills[i]
		var r := Rect2(x + i * 54, sy, 46, 46)
		var ready: bool = float(sk[2]) <= 0.0
		_round_rect(r, Color("3a2a3d") if ready else Color("21161f"), 8)
		draw_rect(r.grow(-1), GOLD if ready else Color(MUTED, 0.6), false, 2.0)
		Icons.draw(self, sk[0], r.grow(-9), CREAM if ready else Color(CREAM, 0.35))
		if not ready:
			var frac := clampf(float(sk[2]) / float(sk[3]), 0.0, 1.0)
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * frac)), Color(0, 0, 0, 0.45))
			draw_string(f, r.position + Vector2(0, 30), "%.0f" % ceilf(float(sk[2])), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, CREAM)
		_key_badge(Vector2(r.position.x + r.size.x * 0.5, r.end.y + 2), sk[1])


func _key_badge(center_top: Vector2, key: String) -> void:
	var f := get_theme_default_font()
	var w := maxf(18.0, f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10)
	var r := Rect2(center_top - Vector2(w * 0.5, 0), Vector2(w, 16))
	_round_rect(r, GOLD, 4)
	draw_string(f, r.position + Vector2(0, 12), key, HORIZONTAL_ALIGNMENT_CENTER, w, 12, PLUM)


func _round_rect(r: Rect2, c: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## The hotbar is drawn by the bar control (so it gets its own mouse input).
func _draw_bar() -> void:
	if not is_instance_valid(player):
		return
	var f := get_theme_default_font()
	var slots := _slots()
	for i in slots.size():
		var sl: Dictionary = slots[i]
		var r := Rect2(i * (SLOT + GAP), 0, SLOT, SLOT)
		var lift := 6.0 if sl.on else 0.0
		r.position.y -= lift
		var sb := UiKit.panel_style(GOLD if sl.on else Color(MUTED, 0.8), Color(PLUM, 0.9), 0)
		sb.border_width_top = 0
		sb.set_border_width_all(3 if sl.on else 2)
		sb.set_corner_radius_all(10)
		_bar.draw_style_box(sb, r)
		var ic := Color(CREAM if sl.ok else MUTED)
		Icons.draw(_bar, sl.icon, Rect2(r.position + Vector2(12, 8), Vector2(SLOT - 24, SLOT - 28)), ic)
		_bar.draw_string(f, r.position + Vector2(0, SLOT - 7), sl.label, HORIZONTAL_ALIGNMENT_CENTER, SLOT, 12,
			GOLD if sl.on else (CREAM if sl.ok else Color(RED_LIGHT, 0.9) if build else MUTED))
		var kb := Rect2(r.position + Vector2(-6, -6), Vector2(18, 18))
		var ksb := StyleBoxFlat.new()
		ksb.bg_color = GOLD if sl.on else CREAM
		ksb.set_corner_radius_all(9)
		_bar.draw_style_box(ksb, kb)
		_bar.draw_string(f, kb.position + Vector2(0, 14), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 18, 12, PLUM)
	var title := "BUILD  pick a tower, then click a glowing pad" if build else ""
	if title != "":
		_bar.draw_string(f, Vector2(-120, -18), title, HORIZONTAL_ALIGNMENT_CENTER, _bar.size.x + 240, 15, CREAM)
