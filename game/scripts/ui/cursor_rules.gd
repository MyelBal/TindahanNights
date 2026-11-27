class_name CursorRules
extends RefCounted
## The mouse and the third-person crosshair, decided in one place from what is on screen (World._refresh_cursor).
## Six places used to set them, and some asked "first person in the store" where they meant "any first
## person": B in the forest, closing the map or a wave starting freed the mouse in a first-person fight and
## showed the free third-person crosshair (user test 2026-11-27: "first person with a freely moving crosshair").

## What the cursor should be. `busy`: a panel, the pause menu, the tutorial or the full map is open.
## `first_person`: the store's first-person view or a first-person fight. Returns {mouse: Input.MouseMode,
## reticle: bool}.
static func decide(busy: bool, memory: bool, build: bool, first_person: bool) -> Dictionary:
	if busy or memory or build:
		return {"mouse": Input.MOUSE_MODE_VISIBLE, "reticle": false}   # something to click
	if first_person:
		return {"mouse": Input.MOUSE_MODE_CAPTURED, "reticle": false}   # the mouse turns the view; the HUD's centre dot aims
	return {"mouse": Input.MOUSE_MODE_HIDDEN, "reticle": true}   # third person: the crosshair follows the mouse
