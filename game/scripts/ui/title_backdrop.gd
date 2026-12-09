class_name TitleBackdrop
extends Control
## The start screen: its own 3D diorama (TitleScene) rendered in a separate world through a SubViewport,
## only while the title is visible, so the game world can finish building behind it. Over it: a soft
## vignette and, while the world loads, a loading bar where a little dog trots along with the fill, the
## status line and a rotating hint.

const WARM := Color("ffd166")
const ROSE := Color("ff7aa8")
const CREAM := Color("fff4d6")
const INK := Color("1a1428")
const HINTS := [
	"Tip: count the change right and customers come back as suki.",
	"Tip: at night, salt and garlic slow the aswang down.",
	"Tip: pets help in the fight once they trust you.",
	"Tip: two can carry the store. Invite your partner.",
	"Tip: the memories open as the nights go by.",
]

var progress := 1.0   # 0..1 while loading; 1 hides the bar
var covered := false  # under the loading screen: drawing this too made a phone draw two 3D scenes at once
var _drawn := false   # the view has drawn at least one frame
var status := ""
const MENU_RIGHT := 650.0   # the title menu's right edge plus a gap (HUD menu panel)
var scene: TitleScene
var _view: SubViewport
var _overlay: Control
var _t := 0.0
var _shown := 0.0     # the bar's fill, easing toward `progress`


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	GraphicsQuality.apply_viewport(_view, GraphicsQuality.current())   # render scale and AA follow the graphics level
	_view.audio_listener_enable_3d = false
	box.add_child(_view)
	scene = TitleScene.new()
	_view.add_child(scene)
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func intro() -> void:
	if scene:
		scene.intro()


func _process(delta: float) -> void:
	_t += delta
	# Covered, it rests, but only once it has drawn a frame: an image never drawn is garbage on a phone, and it shows
	# through the loading screen as that fades (user 2026-12-09: glitches quitting to the title).
	var on := is_visible_in_tree() and (not covered or not _drawn)
	# The diorama renders only while the title is up (no cost during play).
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	scene.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_shown = lerpf(_shown, progress, 1.0 - exp(-6.0 * delta))
	if on:
		_drawn = true
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	var w := size.x
	var h := size.y
	# Vignette: darker corners and a soft dark band at the bottom for the bar and text.
	for i in 12:
		var k := float(i) / 12.0
		_overlay.draw_rect(Rect2(0, h * (0.82 + k * 0.18), w, h * 0.016), Color(INK, 0.04 + k * 0.05))
	for i in 10:
		var k2 := float(i) / 10.0
		_overlay.draw_rect(Rect2(0, 0, w * 0.035 * (1.0 - k2), h), Color(0, 0, 0, 0.035))
		_overlay.draw_rect(Rect2(w - w * 0.035 * (1.0 - k2), 0, w * 0.035 * (1.0 - k2), h), Color(0, 0, 0, 0.035))
	if progress >= 1.0 and _shown > 0.995:
		return
	# The loading bar: a rounded track, a warm fill, a dog trotting at its head.
	var bw := minf(560.0, w * 0.42)
	var bh := 14.0
	# Right of the title menu (about 615 px wide at the left): on a phone's 1280-wide canvas the centred bar ran
	# under it.
	var x := maxf(w * 0.5 - bw * 0.5 + w * 0.12, MENU_RIGHT)
	bw = minf(bw, w - x - 40.0)
	var r := Rect2(Vector2(x, h - 92.0), Vector2(bw, bh))
	_round(r.grow(3.0), Color(INK, 0.75))
	_round(r, Color("3a2f52"))
	var fill := clampf(_shown, 0.0, 1.0)
	if fill > 0.01:
		_round(Rect2(r.position, Vector2(maxf(bh, bw * fill), bh)), WARM)
		_round(Rect2(r.position + Vector2(0, 2), Vector2(maxf(bh, bw * fill) - 4.0, 4.0)), Color(1, 1, 1, 0.35))
	_dog(Vector2(r.position.x + bw * fill, r.position.y - 4.0))
	var font := get_theme_default_font()
	_overlay.draw_string_outline(font, Vector2(r.position.x, r.position.y - 26.0), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, INK)
	_overlay.draw_string(font, Vector2(r.position.x, r.position.y - 26.0), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CREAM)
	var hint: String = HINTS[int(_t / 5.0) % HINTS.size()]
	_overlay.draw_string(font, Vector2(r.position.x, r.position.y + bh + 28.0), hint, HORIZONTAL_ALIGNMENT_LEFT, bw, 16, Color(CREAM, 0.75))


func _round(r: Rect2, c: Color) -> void:
	var rad := minf(r.size.y * 0.5, r.size.x * 0.5)
	_overlay.draw_rect(Rect2(r.position + Vector2(rad, 0), Vector2(r.size.x - rad * 2.0, r.size.y)), c)
	_overlay.draw_circle(r.position + Vector2(rad, rad), rad, c)
	_overlay.draw_circle(r.position + Vector2(r.size.x - rad, rad), rad, c)


## A little pixel shih tzu trotting (feet at `at`, facing right).
func _dog(at: Vector2) -> void:
	var s := 3.0
	var bob := absf(sin(_t * 12.0)) * 2.0
	var coat := Color("d9a35b")
	var o := at + Vector2(-8 * s, -7 * s - bob)
	_overlay.draw_rect(Rect2(o + Vector2(0, 2 * s), Vector2(7 * s, 3 * s)), coat)          # body
	_overlay.draw_rect(Rect2(o + Vector2(6 * s, 0), Vector2(4 * s, 4 * s)), coat)          # head
	_overlay.draw_rect(Rect2(o + Vector2(9 * s, 2 * s), Vector2(1.5 * s, 1.2 * s)), Color("6b4a2f"))  # muzzle
	_overlay.draw_rect(Rect2(o + Vector2(8 * s, 1 * s), Vector2(1 * s, 1 * s)), INK)       # eye
	_overlay.draw_rect(Rect2(o + Vector2(6 * s, -0.6 * s), Vector2(2 * s, 1 * s)), ROSE)   # headband bow
	_overlay.draw_rect(Rect2(o + Vector2(-1.5 * s, 1 * s + sin(_t * 14.0) * s), Vector2(2 * s, 1 * s)), coat)  # tail
	var step := sin(_t * 12.0) * s
	for lx in [1.0, 5.0]:
		_overlay.draw_rect(Rect2(o + Vector2(lx * s + step * 0.5, 5 * s), Vector2(1.2 * s, 2 * s + bob)), coat.darkened(0.2))
