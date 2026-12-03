class_name CursorRules
extends RefCounted
## The mouse and the crosshair, decided in one place from what is on screen (World._refresh_cursor).
## Six places used to set them, and some asked "first person in the store" where they meant "any first
## person": B in the forest, closing the map or a wave starting freed the mouse in a first-person fight and
## showed the free third-person crosshair (user test 2026-11-27: "first person with a freely moving crosshair").

## What the cursor should be. `busy`: a panel, the pause menu, the tutorial or the full map is open.
## `store_fp`: the store's first-person view. `fight_fp`: a first-person fight (night, forest or dawn).
## `store_click`: the store by point and click (Game.store_click): the mouse stays free there.
## Returns {mouse: Input.MouseMode, reticle: bool}.
static func decide(busy: bool, memory: bool, build: bool, store_fp: bool, fight_fp: bool, store_click := false) -> Dictionary:
	if busy or memory or build:
		return {"mouse": Input.MOUSE_MODE_VISIBLE, "reticle": false}   # something to click
	if fight_fp:
		# User test 2026-11-27 round 6: "no crosshair in first person at night". The store's centre dot only
		# shows by day, so a fight in first person draws the gun crosshair, fixed at the centre of the view
		# (Reticle centres itself while the mouse is captured) and blooming with the spread.
		return {"mouse": Input.MOUSE_MODE_CAPTURED, "reticle": true}
	if store_fp:
		if store_click:
			return {"mouse": Input.MOUSE_MODE_VISIBLE, "reticle": false}   # the mouse points at what to use
		return {"mouse": Input.MOUSE_MODE_CAPTURED, "reticle": false}   # the store's centre dot aims
	return {"mouse": Input.MOUSE_MODE_HIDDEN, "reticle": true}   # third person: the crosshair follows the mouse
