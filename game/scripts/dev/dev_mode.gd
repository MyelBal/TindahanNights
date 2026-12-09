class_name DevMode
extends RefCounted
## Developer mode on this device: five taps on the title logo turn it on or off. It shows the command
## center (DevPanel) on the title and in a game; it is kept in its own file, never in the save.
## The editor and the tests only: a released game never shows it, whatever dev.cfg says. The user,
## before the Monthsary release: "remove the dev mode".

const CFG := "user://dev.cfg"
## Taps on the logo, and the time they must fall in (s).
const TAPS := 5
const TAP_WINDOW := 3.0

static var _loaded := false
static var _on := false


## False in an exported game: the logo taps do nothing and the command center never opens. Both export presets
## bake the "shipped" feature into the game pack. is_debug_build() alone is not enough: the Windows release is
## the signed Godot editor program next to the pack (release.yml), a debug build.
static func available() -> bool:
	return OS.is_debug_build() and not OS.has_feature("shipped")


static func on() -> bool:
	if not available():
		return false
	if not _loaded:
		_loaded = true
		var c := ConfigFile.new()
		_on = c.load(CFG) == OK and bool(c.get_value("dev", "on", false))
	return _on


static func set_on(v: bool) -> void:
	_loaded = true
	_on = v
	var c := ConfigFile.new()
	c.set_value("dev", "on", v)
	c.save(CFG)


## Logo taps at these times (s, oldest first): true when the last TAPS fall inside TAP_WINDOW.
static func unlocks(taps: Array) -> bool:
	if taps.size() < TAPS:
		return false
	return float(taps[-1]) - float(taps[-TAPS]) <= TAP_WINDOW
