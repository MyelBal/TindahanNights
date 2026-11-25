class_name TactileBox
extends StyleBox
## A physical button board: a painted face on a dark lip, lit from above, standing on three shadows.
##  1. a wide, soft ambient shadow (the board floats a little over the panel),
##  2. a tighter key shadow right under it (the light comes from the top),
##  3. the hard lip, the board's own dark side.
## The face carries a top light: a gloss over its upper part and a bright hairline on its top edge, with a
## faint shade at the bottom. Sunk (pressed): the face drops down onto the lip, the shadows collapse to a
## contact shadow, the gloss dims and an inner shadow falls across the top edge. Raised (hover): the face
## lifts 1 px and the shadows open a little. Colors stay the brand's: the fill, the cream outline, the
## lip is the fill darkened.

enum { REST, RAISED, SUNK, FLAT }

const RADIUS := 7
const SUNK_LIP := 1   # the lip left showing under a pressed face

@export var face := Color.WHITE
@export var line := Color("f3e6c4")
@export var line_width := 2
@export var lip := 5
@export var state := REST


## How far the face moves down from rest in `st` (raised lifts it 1 px).
static func drop(st: int, lip_px: int) -> float:
	match st:
		SUNK:
			return float(lip_px - SUNK_LIP)
		RAISED:
			return -1.0
	return 0.0


## The face's rect for `st` inside the control's `rect`.
static func face_rect(rect: Rect2, st: int, lip_px: int) -> Rect2:
	return Rect2(rect.position + Vector2(0, drop(st, lip_px)), rect.size)


## The three shadows for `st`: [offset_y, spread, alpha] for ambient, key; the lip's visible height.
static func shadows(st: int, lip_px: int) -> Dictionary:
	match st:
		SUNK:
			return {"ambient": [lip_px, 2.0, 0.16], "key": [lip_px, 1.0, 0.3], "lip": float(SUNK_LIP)}
		RAISED:
			return {"ambient": [lip_px + 7, 14.0, 0.26], "key": [lip_px + 3, 5.0, 0.42], "lip": float(lip_px + 1)}
		FLAT:
			return {"ambient": [lip_px, 4.0, 0.1], "key": [2, 1.0, 0.15], "lip": 2.0}
	return {"ambient": [lip_px + 5, 11.0, 0.22], "key": [lip_px + 2, 4.0, 0.38], "lip": float(lip_px)}


var _parts := {}   # the inner StyleBoxFlats, built on the first draw (props are set before that)


## Forget the built parts after changing a property on an already drawn box.
func rebuild() -> void:
	_parts = {}
	emit_changed()


func _build() -> void:
	var sh := shadows(state, lip)
	for k in ["ambient", "key"]:
		var a: Array = sh[k]
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.set_corner_radius_all(RADIUS)
		# Soft, dark plum (never pure black) to keep the warm palette.
		s.shadow_color = Color(Color("12081a"), a[2])
		s.shadow_size = int(a[1])
		s.shadow_offset = Vector2(0, a[0])
		s.anti_aliasing = true
		_parts[k] = s
	var lp := StyleBoxFlat.new()
	lp.bg_color = face.darkened(0.55)
	lp.set_corner_radius_all(RADIUS)
	lp.anti_aliasing = true
	_parts.lip = lp
	var f := StyleBoxFlat.new()
	f.bg_color = face.darkened(0.06) if state == SUNK else face
	f.set_corner_radius_all(RADIUS)
	f.border_color = line
	f.set_border_width_all(line_width)
	f.anti_aliasing = true
	_parts.face = f
	var gloss := StyleBoxFlat.new()
	gloss.bg_color = Color(1, 1, 1, 0.07 if state == SUNK else (0.2 if state == RAISED else 0.15))
	gloss.set_corner_radius_all(RADIUS - 2)
	gloss.corner_radius_bottom_left = 2
	gloss.corner_radius_bottom_right = 2
	gloss.anti_aliasing = true
	_parts.gloss = gloss


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if _parts.is_empty():
		_build()
	var sh := shadows(state, lip)
	var fr := face_rect(rect, state, lip)
	# 1 + 2: ambient and key shadows; 3: the lip, the board's dark side under the face.
	var base := Rect2(rect.position + Vector2(0, maxf(0.0, drop(state, lip))), rect.size)
	(_parts.ambient as StyleBox).draw(to_canvas_item, base)
	(_parts.key as StyleBox).draw(to_canvas_item, base)
	(_parts.lip as StyleBox).draw(to_canvas_item, Rect2(fr.position + Vector2(0, float(sh.lip)), fr.size))
	# The face, framed in the cream line.
	(_parts.face as StyleBox).draw(to_canvas_item, fr)
	# Light from above: gloss on the upper part, a bright hairline on the top edge, a shade at the bottom.
	var inset := float(line_width) + 1.0
	var inner := fr.grow(-inset)
	if inner.size.x <= 4.0 or inner.size.y <= 4.0:
		return
	(_parts.gloss as StyleBox).draw(to_canvas_item, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.45)))

	if state == SUNK:
		# Pressed in: the top edge falls into shadow instead of catching the light.
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(inner.position + Vector2(3, 0), Vector2(inner.size.x - 6, 3)), Color(0, 0, 0, 0.2))
	else:
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(inner.position + Vector2(4, 0), Vector2(inner.size.x - 8, 1.5)), Color(1, 1, 1, 0.45 if state != FLAT else 0.2))
		RenderingServer.canvas_item_add_rect(to_canvas_item, Rect2(inner.position + Vector2(4, inner.size.y - 2), Vector2(inner.size.x - 8, 2)), Color(0, 0, 0, 0.1))
