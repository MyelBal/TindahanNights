class_name ChestReveal
extends Control
## What a chest gave: its picture and name pop up small over the hotbar, then the picture flies into the bag the way
## coins fly to the money (the user, 2026-12-09: the old card in the middle blocked the view and the clicks). It
## never takes input.

const POP_SEC := 0.25
const HOLD_SEC := 1.2
const FLY_SEC := 0.6
const CATCH_SEC := 0.6     # the bag's bump, after the picture lands in it
const ICON := 84.0
const SHOW_Y := 0.66       # of the screen's height: under the crosshair, over the hotbar
const BAG_AT := Vector2(-130, 224)   # from the top right corner: where the Inventory button sits when it shows
const BAG_R := 30.0

var item := ""
## The Inventory button: the find flies to it while it shows.
var button: Control
var _t := 0.0
var _fly_t := -1.0         # seconds into the flight (-1: still showing)
var _rc := Color.WHITE
var _icon: LootIcon
var _name: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info: Dictionary = LootRules.BLUEPRINTS.get(item, LootRules.MATERIALS.get(item, {}))
	_rc = LootRules.COLORS.get(str(info.get("rarity", "common")), Color.WHITE)
	_icon = LootIcon.new()
	_icon.id = item
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size = Vector2(ICON, ICON)
	_icon.pivot_offset = _icon.size * 0.5
	add_child(_icon)
	_name = UiKit.label(LootRules.item_name(item), 22, _rc.lightened(0.35))
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_place()


## Into the bag now (another find wants its place).
func leave() -> void:
	if _fly_t < 0.0:
		_fly_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	if _fly_t >= 0.0:
		var before := _fly_t
		_fly_t += delta
		if before < FLY_SEC and _fly_t >= FLY_SEC:
			Snd.play(self, "coin", null, -8.0)
		if _fly_t >= FLY_SEC + CATCH_SEC:
			queue_free()
			return
	elif _t >= POP_SEC + HOLD_SEC:
		leave()
	_place()
	queue_redraw()


func _place() -> void:
	var from := Vector2(size.x * 0.5, size.y * SHOW_Y)
	var u := ease(clampf(_fly_t / FLY_SEC, 0.0, 1.0), 1.6)
	var via := from.lerp(_bag(), 0.4) - Vector2(0, 140)
	var at := from.lerp(via, u).lerp(via.lerp(_bag(), u), u)
	var pop := clampf(_t / POP_SEC, 0.0, 1.0)
	_icon.scale = Vector2.ONE * lerpf(lerpf(0.4, 1.0, ease(pop, 0.3)), 0.4, u)
	_icon.position = at - _icon.size * 0.5
	_icon.visible = _fly_t < FLY_SEC
	_name.size = Vector2.ZERO
	_name.position = from + Vector2(-_name.get_combined_minimum_size().x * 0.5, ICON * 0.5)
	_name.modulate.a = pop * (1.0 - clampf(_fly_t / 0.2, 0.0, 1.0))


## Where it goes: the phone's bag button, the Inventory button, or a bag this draws in its place.
func _bag() -> Vector2:
	var at := Touch.hud.bag_at() if _on_phone() else Vector2.INF
	if at != Vector2.INF:
		return at
	return button.get_global_rect().get_center() if _has_button() else Vector2(size.x, 0.0) + BAG_AT


func _has_button() -> bool:
	return is_instance_valid(button) and button.is_visible_in_tree()


func _on_phone() -> bool:
	return Touch.active and Touch.hud != null


func _draw() -> void:
	if _fly_t < 0.0:
		return
	var at := _bag()
	var caught := clampf((_fly_t - FLY_SEC) / CATCH_SEC, 0.0, 1.0)
	if not _on_phone() and not _has_button():
		_draw_bag(at, clampf(_fly_t / 0.2, 0.0, 1.0) * (1.0 - smoothstep(0.6, 1.0, caught)), 1.0 + 0.25 * sin(caught * PI))
	if caught > 0.0:
		draw_arc(at, BAG_R + 26.0 * caught, 0.0, TAU, 40, Color(_rc, 1.0 - caught), 4.0, true)


func _draw_bag(at: Vector2, a: float, k: float) -> void:
	var r := BAG_R * k
	draw_circle(at, r, Color(Ornate.INK, 0.82 * a), true, -1.0, true)
	draw_arc(at, r, 0.0, TAU, 40, Color(UiKit.GOLD, a), 2.0, true)
	draw_arc(at - Vector2(0, r * 0.2), r * 0.28, PI, TAU, 16, Color(UiKit.CREAM, a), 3.0, true)
	draw_rect(Rect2(at - Vector2(r * 0.45, r * 0.2), Vector2(r * 0.9, r * 0.7)), Color(UiKit.CREAM, a))
	var f := get_theme_default_font()
	draw_string(f, at + Vector2(-r, r + 20.0), "I", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 18, Color(UiKit.CREAM, a))
