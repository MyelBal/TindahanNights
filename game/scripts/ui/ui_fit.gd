class_name UiFit
extends RefCounted
## A full-screen panel whose content needs more room than the screen has is drawn proportionally smaller until
## it fits, instead of running off an edge (user 2026-12-03: "the more little the screen the more little the
## elements"). Touch runs it on a phone every frame for each panel on a CanvasLayer; a PC canvas is never
## smaller than the 1600x900 design, so nothing there needs it.
##
## Only a Container anchored to fill its parent is fitted: its minimum size is what its content needs. A list
## that scrolls (ScrollContainer) needs little, so it keeps scrolling instead of shrinking.

const MIN_SCALE := 0.6   # below this the text is too small to read: the panel's own scrolling has to do the rest
const META := &"ui_fit_offsets"


## The scale that makes `need` fit in `avail` (1.0 when it already fits).
static func scale_for(need: Vector2, avail: Vector2) -> float:
	if need.x <= 0.0 or need.y <= 0.0 or avail.x <= 0.0 or avail.y <= 0.0:
		return 1.0
	return clampf(minf(avail.x / need.x, avail.y / need.y), MIN_SCALE, 1.0)


## Fit `c` (a Container filling its parent) into `avail`: scaled down from its top-left corner with its size
## grown by the same factor, so it lays out as on a bigger screen and is then drawn smaller. Put back as it was
## (anchors and offsets) once it fits again. `need` is what its content needs (its minimum size, which a
## Control only knows inside the tree; a test passes it in).
static func fit(c: Control, avail: Vector2, need := Vector2(-1, -1)) -> void:
	var fitted := c.has_meta(META)
	if not fitted and not (c is Container and _fills_parent(c)):
		return
	# Its offsets are an inset from the parent's edges (kept as they were, in the parent's pixels).
	var o: Array = c.get_meta(META) if fitted else [c.offset_left, c.offset_top, c.offset_right, c.offset_bottom]
	var inner := avail - Vector2(float(o[0]) - float(o[2]), float(o[1]) - float(o[3]))
	var k := scale_for(c.get_combined_minimum_size() if need.x < 0.0 else need, inner)
	if k >= 0.999:
		if fitted:
			c.remove_meta(META)
			c.scale = Vector2.ONE
			c.set_anchors_preset(Control.PRESET_FULL_RECT)
			c.offset_left = o[0]
			c.offset_top = o[1]
			c.offset_right = o[2]
			c.offset_bottom = o[3]
		return
	if not fitted:
		c.set_meta(META, o)
		c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var want_scale := Vector2(k, k)
	if c.scale != want_scale:
		c.scale = want_scale
	var pos := Vector2(float(o[0]), float(o[1]))
	if c.position != pos:
		c.position = pos
	if c.size != inner / k:
		c.size = inner / k


static func _fills_parent(c: Control) -> bool:
	return is_equal_approx(c.anchor_left, 0.0) and is_equal_approx(c.anchor_top, 0.0) \
		and is_equal_approx(c.anchor_right, 1.0) and is_equal_approx(c.anchor_bottom, 1.0)
