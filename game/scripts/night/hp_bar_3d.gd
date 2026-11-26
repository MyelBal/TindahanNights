class_name HpBar3D
extends Node3D
## A health bar that floats over something in the world, with what is left in numbers ("75/100") and an
## optional name over it (user: "HP bar of the neighbor houses ... the vehicles ... the tanods ... with label
## how much is left like 100/100"). Always faces the camera and draws over walls, like the creatures' bars.

## Its own render layer: a cutscene camera (FinalScene) leaves it out, so no "150/150" floats over the shot.
const LAYER := 1 << 19

var _w := 1.0
var _fg: MeshInstance3D
var _label: Label3D
var _title := ""
var _shown := Vector2i(-1, -1)   # the hp and max it shows now: set_hp only redraws on a change


## A bar `width` metres wide; `title` (a house's name) goes over the numbers. `px` sizes the text.
func setup(width: float, title := "", px := 0.006) -> HpBar3D:
	_w = width
	_title = title
	var h := clampf(width * 0.12, 0.08, 0.2)
	add_child(_quad(Vector2(width + 0.06, h + 0.06), Color(0.08, 0.05, 0.08, 0.85), 0))
	_fg = _quad(Vector2(width, h), Color("7ee081"), 1)
	add_child(_fg)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.fixed_size = false
	_label.pixel_size = px
	_label.font_size = 40
	_label.outline_size = 10
	_label.render_priority = 2
	_label.outline_render_priority = 1
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.position = Vector3(0, h * 0.5 + 0.05, 0)
	_label.layers = LAYER
	add_child(_label)
	return self


## "75/100", or "WRECKED" once it is gone.
static func text(hp: int, max_hp: int) -> String:
	return "WRECKED" if hp <= 0 else "%d/%d" % [mini(hp, max_hp), max_hp]


## Green when whole, through amber, to red when nearly gone.
static func color_for(share: float) -> Color:
	var f := clampf(share, 0.0, 1.0)
	return Color("ff5a4d").lerp(Color("ffb36b"), clampf(f * 2.0, 0.0, 1.0)) if f < 0.5 \
		else Color("ffb36b").lerp(Color("7ee081"), (f - 0.5) * 2.0)


func set_hp(hp: int, max_hp: int) -> void:
	var key := Vector2i(hp, max_hp)
	if key == _shown or _fg == null:
		return
	_shown = key
	var f := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var q := _fg.mesh as QuadMesh
	q.size.x = maxf(0.001, _w * f)
	q.center_offset.x = -_w * (1.0 - f) * 0.5
	var c := color_for(f)
	(q.material as StandardMaterial3D).albedo_color = c
	_label.text = (_title + "\n" if _title != "" else "") + text(hp, max_hp)
	_label.modulate = Color("fff4d6") if hp > 0 else Color("ff5a4d")


func _quad(size: Vector2, c: Color, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.layers = LAYER
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.render_priority = priority
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
