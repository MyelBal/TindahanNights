class_name HitPopup
extends RefCounted
## The floating damage number over a hit. Shared by a creature's own hit message (the host's shots, a selected
## tower) and the guest's hit confirmations from the host (World._hits), which name only where it landed.

static func show(parent: Node, text: String, at: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 44
	l.outline_size = 12
	l.pixel_size = 0.01
	l.modulate = Color("c8ff5a")
	parent.add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), 0.6, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.1, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(l.queue_free)
