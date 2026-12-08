class_name TierInsideStage
extends Node3D
## The first step into a new store (2.5 s, in the live world), two shots: a walk down the aisle with the new goods
## (under the hanging signs), then a cut to one of the new serving windows, each thing with a "NEW" tag.
## It adds a camera and the tags, and hides the local player and the "your window" marker while it looks.

const LENGTH := 2.5
const MAX_GOODS_TAGS := 4
const EYE := 2.15          # under the aisle signs, over the heads
const CUT_AT := 1.45       # goods first, then the windows

var cam: Camera3D
var _tier := 2
var _tags: Array[Label3D] = []
var _store: Node
var _hidden: Array[Node3D] = []
var _goods := Vector3.ZERO     # where the first new goods are
var _aisle_x := 0.0
var _window_x := 0.0


func _init(tier := 2) -> void:
	_tier = clampi(tier, 2, 5)


## Where the "NEW" tags go: over the shelf segments of the new goods, then over the windows this tier added.
static func tag_spots(tier: int, slots: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for pid in Catalog.new_at(tier):
		if out.size() >= MAX_GOODS_TAGS:
			break
		if slots.has(pid):
			var p: Vector3 = (slots[pid] as Dictionary).target_center
			out.append(Vector3(p.x, 1.75, p.z))
	var layout := StoreLayout.build(tier)
	var windows: Array = layout.get("windows", [])
	for k in range(StoreLayout.windows(tier - 1), windows.size()):
		out.append(Vector3(float(windows[k]), 2.0, float(layout.counter_back) + 0.45))
	return out


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 66.0
	cam.near = 0.1
	cam.far = 300.0
	add_child(cam)
	_store = get_parent().get("_store") if get_parent() != null else null
	var slots: Dictionary = _store.get("_slots") if _store != null else {}
	var layout := StoreLayout.build(_tier)
	_aisle_x = (layout.rect as Rect2).get_center().x
	_goods = Vector3(_aisle_x, 1.2, float(layout.partition_z) + 2.0)
	var names: Array[String] = []
	var shown: Array[String] = []
	for pid in Catalog.new_at(_tier):
		if slots.has(pid) and shown.size() < MAX_GOODS_TAGS:
			shown.append(pid)
			names.append("★ NEW
" + str(Catalog.info(pid).name))
	if not shown.is_empty():
		var first: Dictionary = slots[shown[0]]
		_aisle_x = _nearest(layout.aisles_x, (first.stand as Vector3).x)
		# the middle of the new goods on that same shelf face
		var sum := Vector3.ZERO
		var n := 0
		for pid in shown:
			var c: Vector3 = (slots[pid] as Dictionary).target_center
			if absf(c.x - (first.target_center as Vector3).x) < 0.1:
				sum += c
				n += 1
		_goods = sum / float(n)
	var spots := tag_spots(_tier, slots)
	if spots.size() > shown.size():
		_window_x = spots[shown.size()].x
	for i in spots.size():
		var goods := i < shown.size()
		var at := spots[i]
		if goods:
			at.y = 1.55 + 0.42 * float(i)   # neighbours on a shelf must not cover each other's names
		_tags.append(_tag(names[i] if goods else "★ NEW WINDOW", at))
	scene_time(0.0, 0.0)


func scene_time(t: float, _delta: float) -> void:
	if cam == null:
		return
	_hide_clutter()
	var layout := StoreLayout.build(_tier)
	var from: Vector3
	var look: Vector3
	if t < CUT_AT or _window_x == 0.0:
		var side := signf(_aisle_x - _goods.x)   # stand on the far side of the aisle from the goods
		var k := smoothstep(0.0, CUT_AT, t)
		from = Vector3(_aisle_x + side * 0.55, EYE, _goods.z + lerpf(2.7, 1.8, k))
		look = Vector3(_goods.x, 1.35, _goods.z - 0.2)
	else:
		var side := -signf(_window_x - (layout.rect as Rect2).get_center().x)   # from the middle of the store
		var k := smoothstep(CUT_AT, LENGTH, t)
		var counter: float = layout.counter_back
		from = Vector3(_window_x + side * lerpf(2.4, 1.6, k), EYE, counter - StoreLayout.FRONT_AISLE + 0.15)
		look = Vector3(_window_x, 1.55, StoreLayout.FRONT_Z)
	cam.transform = Transform3D(Basis.looking_at(look - from, Vector3.UP), from)
	for i in _tags.size():
		var pop := clampf((t - 0.25 - i * 0.1) / 0.25, 0.0, 1.0)
		_tags[i].visible = pop > 0.0
		_tags[i].scale = Vector3.ONE * maxf(0.01, TierMakeover.back_out(pop))


func _tag(text: String, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.outline_size = 18
	l.pixel_size = 0.0036
	l.modulate = Color("ffe34d")
	l.outline_modulate = Color("b3125f")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 4
	l.outline_render_priority = 3
	l.position = at
	add_child(l)
	return l


func _exit_tree() -> void:
	for n in _hidden:
		if is_instance_valid(n):
			n.visible = true
	_hidden.clear()


## Your own body would stand in the shot, and the window marker floats in front of it. Every frame: the store
## shows its markers again.
func _hide_clutter() -> void:
	var out: Array = []
	var me = get_parent().get("_me") if get_parent() != null else null
	if me is Node3D and is_instance_valid(me):
		out.append(me)
	if is_instance_valid(_store) and _store.get("_win_marks") is Dictionary:
		out.append_array((_store.get("_win_marks") as Dictionary).values())
	for n in out:
		if n is Node3D and is_instance_valid(n) and (n as Node3D).visible:
			(n as Node3D).visible = false
			if not _hidden.has(n):
				_hidden.append(n)


static func _nearest(xs: Array, x: float) -> float:
	var best := x
	var far := INF
	for v in xs:
		if absf(float(v) - x) < far:
			far = absf(float(v) - x)
			best = float(v)
	return best
