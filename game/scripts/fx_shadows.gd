class_name FxShadows
extends RefCounted
## On the Smooth graphics level, creatures, bullets and tower effects cast no sun shadow: their shadows are
## small and short-lived, but each one costs a draw in the shadow pass, which is what integrated graphics
## cannot afford. Medium and up are untouched. The level is read at most once a second (GraphicsQuality.current
## walks the scene tree to the Game node), so spawning many bullets in one frame costs one lookup.

const REFRESH_MSEC := 1000
static var _level := GraphicsQuality.HIGH
static var _stamp := -REFRESH_MSEC


## True when the current graphics level is Smooth (cached for REFRESH_MSEC).
static func smooth() -> bool:
	var now := Time.get_ticks_msec()
	if now - _stamp >= REFRESH_MSEC:
		_stamp = now
		_level = GraphicsQuality.current()
	return _level == GraphicsQuality.SMOOTH


## Call right after building a creature, bullet or effect: on Smooth, every mesh under `root` stops casting shadows.
static func trim(root: Node) -> void:
	apply(root, smooth())


## The pure part: `off` true turns shadow casting off for every GeometryInstance3D under (and including) `root`.
static func apply(root: Node, off: bool) -> void:
	if not off or root == null:
		return
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in root.get_children():
		apply(c, true)
