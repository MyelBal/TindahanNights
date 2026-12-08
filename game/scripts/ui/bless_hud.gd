class_name BlessHud
extends CanvasLayer
## The night's charm cards: three buttons (mouse, finger or the keys 1-3) while a BlessRules offer is open for my seat,
## the charms I hold down the left edge, and the partner's picks and synergies as toasts and a banner. The fight
## never stops: nothing here pauses or grabs the pointer, and one request goes out per offer.

const CARD := Vector2(250, 132)
const GAP := 14.0
const TOP := 150.0
const BAR_H := 6.0
const KEY_HOLD_MSEC := 350   # the number key is still down just after a pick: the gun slots must not read it
const PENDING_MSEC := 2000
const ICON := 26.0
const RARITY_COLOR := {"common": Color("c9c1b6"), "rare": Color("6ab8ff"), "epic": Color("ffd166")}
const PLUM := Color(0.16, 0.09, 0.2, 0.92)
const GOLD := Color("ffd166")
const KEYS := [KEY_1, KEY_2, KEY_3]

var _world: Node
var _gs: Node
var _cards: Control          # holds the three buttons and the bar; hidden when no offer is open
var _buttons: Array[Button] = []
var _bar_back: ColorRect
var _bar: ColorRect
var _owned: Control
var _owned_sig := ""
var _banner: Label
var _n := -1                 # the open offer's number for my seat, -1 none
var _t0 := 0
var _sent_n := -1
var _sent_at := 0
var _keys_until := 0


func _ready() -> void:
	layer = 4
	name = "BlessHud"
	_world = get_parent()
	_gs = get_node("/root/GameState")
	_gs.event.connect(_on_event)
	_cards = Control.new()
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.visible = false
	add_child(_cards)
	_bar_back = ColorRect.new()
	_bar_back.color = Color(0, 0, 0, 0.45)
	_bar_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_child(_bar_back)
	_bar = ColorRect.new()
	_bar.color = GOLD
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_child(_bar)
	_owned = Control.new()
	_owned.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_owned)
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", GOLD)
	_banner.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.12))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	add_child(_banner)


func _exit_tree() -> void:
	BlessRules.keys_busy = false


## The night, no modal, no pause menu: the only time cards or charms may be on screen.
func _context_ok() -> bool:
	if str(_gs.s.get("phase", "")) != "night":
		return false
	var ui: Node = _world.get("_store_ui")
	if ui and ui.has_method("has_modal") and ui.has_modal():
		return false
	var pause: Node = _world.get("_pause")
	return not (pause and pause.has_method("is_open") and pause.is_open())


func _touch() -> Node:
	return get_node_or_null("/root/Touch")


func _on_phone() -> bool:
	var t := _touch()
	return t != null and bool(t.get("active"))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var ok := _context_ok()
	var o: Dictionary = BlessRules.offer(_gs.s, _gs.my_seat()) if ok else {}
	var n := int(o.get("n", -1)) if not o.is_empty() else -1
	if n != _n:
		_n = n
		_t0 = now
		_sent_n = -1
		_rebuild(o)
	_cards.visible = _n >= 0
	BlessRules.keys_busy = (_n >= 0 and not _on_phone()) or now < _keys_until
	if _sent_n >= 0 and now - _sent_at > PENDING_MSEC:   # no answer: let them tap again
		_sent_n = -1
		for b in _buttons:
			b.disabled = false
	if _n >= 0:
		_place_cards(now)
	_refresh_owned(ok and _n < 0)


func _place_cards(now: int) -> void:
	var safe := _safe()
	var w := CARD.x * 3.0 + GAP * 2.0
	var left := safe.get_center().x - w * 0.5
	var top := maxf(TOP, safe.position.y + 110.0)
	_cards.position = Vector2(left, top)
	_bar_back.position = Vector2(0, CARD.y + 10.0)
	_bar_back.size = Vector2(w, BAR_H)
	var frac := clampf(1.0 - float(now - _t0) / (BlessRules.PICK_SEC * 1000.0), 0.0, 1.0)
	_bar.position = _bar_back.position
	_bar.size = Vector2(w * frac, BAR_H)


func _safe() -> Rect2:
	var t := _touch()
	return t.safe_rect() if t else get_viewport().get_visible_rect()


func _rebuild(o: Dictionary) -> void:
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	if o.is_empty():
		return
	var ids: Array = o.ids
	for i in ids.size():
		var b := _card(str(ids[i]), i)
		b.position = Vector2((CARD.x + GAP) * i, -24.0)
		b.modulate.a = 0.0
		_cards.add_child(b)
		_buttons.append(b)
		var tw := b.create_tween().set_parallel(true)   # drops in, one after the other
		tw.tween_property(b, "position:y", 0.0, 0.18).set_delay(0.05 * i).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate:a", 1.0, 0.18).set_delay(0.05 * i)


func _card(id: String, index: int) -> Button:
	var def: Dictionary = BlessRules.CHARMS[id]
	var col: Color = RARITY_COLOR[def.rarity]
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.size = CARD
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	for st in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = PLUM.lightened(0.12) if st == "hover" else PLUM
		box.border_color = col if st != "disabled" else Color(col, 0.4)
		box.set_border_width_all(3)
		box.set_corner_radius_all(12)
		b.add_theme_stylebox_override(st, box)
	b.pressed.connect(_pick.bind(index))
	var ic := UiKit.IconRect.new()
	ic.kind = str(def.icon)
	ic.color = col
	ic.position = Vector2(12, 10)
	ic.size = Vector2(40, 40)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var title := _label(str(def.name), 18, col)
	title.position = Vector2(58, 12)
	title.size = Vector2(CARD.x - 64.0 - (22.0 if not _on_phone() else 0.0), 40)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.clip_text = true
	b.add_child(title)
	var text := body_label(str(def.text))
	text.position = Vector2(12, 58)
	b.add_child(text)
	var combo := BlessRules.completes(_gs.s, _gs.my_seat(), id)
	if combo != "":
		var gold := _label("COMBO: %s!" % BlessRules.SYNERGIES[combo].name, 15, GOLD)
		gold.position = Vector2(12, 106)
		gold.size = Vector2(CARD.x - 24.0, 22)
		gold.clip_text = true
		b.add_child(gold)
	if not _on_phone():
		var badge := _label(str(index + 1), 18, GOLD)
		badge.position = Vector2(CARD.x - 28.0, 8)
		b.add_child(badge)
	b.disabled = _sent_n >= 0
	return b


## The card's description, wrapped inside the card. Autowrap goes on before the size: an unwrapped label is as wide
## as its whole line, `size` cannot go below that, and turning autowrap on later does not shrink it back.
static func body_label(words: String) -> Label:
	var l := _label(words, 16, Color("f3ead9"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(CARD.x - 24.0, 46)
	return l


static func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## One request per offer: a second press (or the key after the tap) finds `_sent_n` set and does nothing.
func _pick(index: int) -> void:
	if _n < 0 or _sent_n == _n or index < 0 or index >= _buttons.size():
		return
	_sent_n = _n
	_sent_at = Time.get_ticks_msec()
	_keys_until = _sent_at + KEY_HOLD_MSEC
	for b in _buttons:
		b.disabled = true
	_gs.request("bless_pick", [_n, index])


## Keys 1-3 pick on a PC. Real keys only: the phone's gun wheel sends slot_N actions, which must keep switching guns.
func _input(event: InputEvent) -> void:
	if _n < 0 or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	var i := KEYS.find(k.physical_keycode)
	if i >= 0:
		get_viewport().set_input_as_handled()
		_pick(i)


# --- The charms I hold ------------------------------------------------------------------

func _refresh_owned(show: bool) -> void:
	_owned.visible = show
	if not show:
		return
	# Down the stick's side, above the thumb; every frame, so it changes sides with the setting at once.
	var safe := _safe()
	var column := Rect2(safe.position.x + 10.0, maxf(240.0, safe.position.y + 200.0), 22.0 + ICON, 0.0)
	var t := _touch()
	_owned.position = TouchRules.hand_rect(column, safe, t != null and bool(t.mirrored())).position
	var seat: String = _gs.my_seat()
	var sig := ""
	for id in BlessRules.ORDER:
		var k := BlessRules.stacks(_gs.s, seat, id)
		if k > 0:
			sig += "%s%d," % [id, k]
	if sig == _owned_sig:
		return
	_owned_sig = sig
	for c in _owned.get_children():
		c.queue_free()
	var y := 0.0
	for id in BlessRules.ORDER:
		var k := BlessRules.stacks(_gs.s, seat, id)
		if k <= 0:
			continue
		var def: Dictionary = BlessRules.CHARMS[id]
		var ic := UiKit.IconRect.new()
		ic.kind = str(def.icon)
		ic.color = RARITY_COLOR[def.rarity]
		ic.position = Vector2(22, y)
		ic.size = Vector2(ICON, ICON)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_owned.add_child(ic)
		var n := _label(str(k), 16, Color("f3ead9"))
		n.position = Vector2(0, y + 2)
		n.size = Vector2(20, ICON)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_owned.add_child(n)
		y += ICON + 4.0


func _owned_spot(id: String) -> Vector2:
	var row := 0
	for other in BlessRules.ORDER:
		if other == id:
			break
		if BlessRules.stacks(_gs.s, _gs.my_seat(), other) > 0:
			row += 1
	return _owned.position + Vector2(22.0, float(row) * (ICON + 4.0))


# --- Events -----------------------------------------------------------------------------

func _on_event(event_name: String, data: Dictionary) -> void:
	if event_name != "bless_got":
		return
	var id := str(data.get("id", ""))
	if not BlessRules.CHARMS.has(id):
		return
	var def: Dictionary = BlessRules.CHARMS[id]
	var mine := int(data.get("peer", 0)) == multiplayer.get_unique_id()
	if mine:
		Snd.play(self, {"common": "chime", "rare": "magic", "epic": "evolve"}[def.rarity], null, -4.0)
		_fly(str(def.name), RARITY_COLOR[def.rarity], id)
	else:
		var ui: Node = _world.get("_store_ui")
		if ui and ui.has_method("toast"):
			ui.toast("%s took %s" % [ui._player_name(int(data.get("peer", 0))), def.name], RARITY_COLOR[def.rarity])
	var made := str(data.get("synergy", ""))
	if BlessRules.SYNERGIES.has(made):
		_show_banner("%s!" % BlessRules.SYNERGIES[made].name)
		Snd.play(self, "evolve", null, -2.0)
		var t := _touch()
		if t:
			t.buzz(60)


## The card I took shrinks away toward my charm column.
func _fly(text: String, color: Color, id: String) -> void:
	var l := _label(text, 22, color)
	l.add_theme_stylebox_override("normal", _chip(color))
	var safe := _safe()
	l.position = Vector2(safe.get_center().x - 90.0, maxf(TOP, safe.position.y + 110.0) + 40.0)
	add_child(l)
	var to := _owned_spot(id)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position", to, 0.5).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.1)
	tw.chain().tween_callback(l.queue_free)


func _chip(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PLUM
	box.border_color = color
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(8)
	return box


func _show_banner(text: String) -> void:
	_banner.text = text
	var safe := _safe()
	_banner.position = Vector2(safe.position.x, maxf(100.0, safe.position.y + 70.0))
	_banner.size = Vector2(safe.size.x, 50)
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.scale = Vector2(0.7, 0.7)
	_banner.pivot_offset = _banner.size * 0.5
	var tw := _banner.create_tween()
	tw.tween_property(_banner, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.0)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: _banner.visible = false)
