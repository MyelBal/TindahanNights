class_name HitPopup
extends RefCounted
## The floating damage number over a hit. Shared by a creature's own hit message (the host's shots, a selected
## tower) and the guest's hit confirmations from the host (World._hits), which name only where it landed.
## A head (or eye) hit is big gold and pops; the rest is small cream. The labels are pooled: a rifle on a
## crowd used to make and free dozens a second.

const POOL := 24
const BODY := Color("fff4d6")
const HEAD := Color("ffd166")
const PIXEL := 0.01
const LIFE := 0.6

static var _pool: Array = []
static var _next := 0


static func show(parent: Node, text: String, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := _take(parent)
	var head := text.begins_with("HEAD") or text.begins_with("EYE")
	l.text = text
	l.font_size = 60 if head else 40
	l.modulate = HEAD if head else BODY
	l.outline_modulate = Color.BLACK
	l.pixel_size = PIXEL * (1.5 if head else 1.0)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.6, 0)
	l.show()
	var tw := l.create_tween()
	l.set_meta(&"tween", tw)
	tw.set_parallel(true)
	if head:   # (a billboard label ignores its node's scale, so the pop is its pixel size)
		tw.tween_property(l, "pixel_size", PIXEL, 0.12)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.1, LIFE)
	tw.tween_property(l, "modulate:a", 0.0, LIFE)
	tw.tween_property(l, "outline_modulate:a", 0.0, LIFE)
	tw.chain().tween_callback(l.hide)


## The next label in the ring, under `parent`: the oldest one is taken over when all are showing.
static func _take(parent: Node) -> Label3D:
	if _pool.size() < POOL:
		_pool.resize(POOL)
	var i := _next
	_next = (_next + 1) % POOL
	if not is_instance_valid(_pool[i]):   # never made, or freed with its world
		var made := Label3D.new()
		made.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		made.outline_size = 12
		parent.add_child(made)
		_pool[i] = made
		return made
	var l: Label3D = _pool[i]
	var old: Tween = l.get_meta(&"tween", null)
	if old != null:
		old.kill()
	if l.get_parent() != parent:
		l.reparent(parent, false)
	return l
