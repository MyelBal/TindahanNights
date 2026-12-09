class_name DevMode
extends RefCounted
## Developer mode on this device: five taps on the title logo turn it on or off. It shows the command
## center (DevPanel) on the title and in a game; it is kept in its own file, never in the save.
## Debug builds only (the editor, the tests): a released game never shows it, whatever dev.cfg says. The user,
## before the Monthsary release: "remove the dev mode".

const CFG := "user://dev.cfg"
## Taps on the logo, and the time they must fall in (s).
const TAPS := 5
const TAP_WINDOW := 3.0

static var _loaded := false
static var _on := false


## False in a release build: the logo taps do nothing and the command center never opens.
static func available() -> bool:
	return OS.is_debug_build()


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
