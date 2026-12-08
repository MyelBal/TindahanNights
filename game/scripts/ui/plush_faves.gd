class_name PlushFaves
extends HBoxContainer
## The two players' favourite friends, sitting in a corner of a report card (dawn, closing time). It is a box in
## the card's header, so it never lies over text or buttons; with no favourite it takes no room at all.

const FIT := 0.84   # the toy fills the little picture, as on the book's stickers

var _px := 64.0
var _shown := []   # [id, golden] per favourite now on show


static func make(px: float) -> PlushFaves:
	var f := PlushFaves.new()
	f._px = px
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("separation", 0)
	return f


## A friend's picture; the sticker book and these corners share each render.
static func thumb(id: String, golden: bool) -> ModelThumb:
	return ModelThumb.new().setup("plush:%s%s" % [id, ":gold" if golden else ""],
		func() -> Node3D: return PlushToy.make(id, 1.0, false, golden), FIT)


## [id, golden] for each seat that carries a friend, host first.
static func wanted(s: Dictionary) -> Array:
	var out := []
	for seat: String in TowerRules.SEATS:
		var id := PlushRules.fav(s, seat)
		if id != "":
			out.append([id, PlushRules.golden_now(s, id)])
	return out


func _ready() -> void:
	var gs := get_node("/root/GameState")   # by path: headless tests load this script without the autoloads
	gs.changed.connect(_refresh)   # a favourite picked at the machine, opened from this very card
	_refresh()


func _refresh() -> void:
	var now := wanted(get_node("/root/GameState").s)
	visible = not now.is_empty()
	if now == _shown:
		return
	_shown = now
	for c in get_children():
		c.queue_free()
	for f: Array in now:
		var t := thumb(f[0], f[1])
		t.custom_minimum_size = Vector2(_px, _px)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
