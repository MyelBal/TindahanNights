class_name ChestReveal
extends Control
## What a chest gave, front and centre: the item's picture on a slowly turning burst of light in its rarity
## colour, the rarity, the name and what it unlocks (user: "when we open chest the picture and the text
## displays highlight it so i can see"). Pops in, stays HOLD_SEC, fades; a click closes it sooner.

const HOLD_SEC := 4.5

var item := ""
var _t := 0.0
var _rc := Color.WHITE
var _card: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # the game goes on behind it
	var info: Dictionary = LootRules.BLUEPRINTS.get(item, LootRules.MATERIALS.get(item, {}))
	var rar := str(info.get("rarity", "common"))
	_rc = LootRules.COLORS.get(rar, Color.WHITE)
	_card = VBoxContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_constant_override("separation", 6)
	_card.custom_minimum_size = Vector2(460, 0)
	add_child(_card)
	var icon := LootIcon.new()
	icon.id = item
	icon.custom_minimum_size = Vector2(0, 170)
	_card.add_child(icon)
	var tag := UiKit.label(rar.to_upper() + ("  BLUEPRINT" if LootRules.BLUEPRINTS.has(item) else "  MATERIAL"), 20, _rc)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(tag)
	var nm := UiKit.label(LootRules.item_name(item), 34, Color("fff4d6"))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(nm)
	var what := str(info.get("unlocks", LootRules.MATERIAL_USE))
	var wl := UiKit.label(what, 18, Color("ffe9b8"), true, true)
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(wl)
	var hint := UiKit.label("[I] Inventory", 15, Color("c9bfa8"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(hint)
	_card.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_t = maxf(_t, HOLD_SEC))
	resized.connect(_place)
	_place.call_deferred()
	_card.scale = Vector2.ONE * 0.6
	create_tween().tween_property(_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _place() -> void:
	_card.size = _card.get_combined_minimum_size()
	_card.position = (size - _card.size) * 0.5 - Vector2(0, 40)
	_card.pivot_offset = _card.size * 0.5


func _process(delta: float) -> void:
	_t += delta
	if _t > HOLD_SEC:
		modulate.a = 1.0 - (_t - HOLD_SEC) / 0.6
		if modulate.a <= 0.0:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if _card == null:
		return
	var c := _card.position + _card.size * 0.5
	var r := 320.0
	draw_circle(c, r * 0.9, Color(0.05, 0.03, 0.08, 0.9))   # darken behind so the text reads on any scene (0.72 let world labels show through)
	for k in 12:   # a burst of light rays, turning slowly
		var a := _t * 0.35 + TAU * k / 12.0
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c + d * 60.0, c + d * r + p * 46.0, c + d * r - p * 46.0]),
			Color(_rc, 0.10))
	for i in 5:
		draw_circle(c + Vector2(0, -70), 150.0 - i * 24.0, Color(_rc, 0.05 + i * 0.03))
	draw_arc(c, r * 0.9, 0, TAU, 64, Color(_rc, 0.85), 4.0)
