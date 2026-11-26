class_name DownLine
extends RefCounted
## The center line while you are down. Playing alone it said "Wait for your partner", and there is none:
## alone you get back up by yourself, so it counts that down instead.


## `solo_left`: seconds until you get up by yourself, or a negative number when a partner is in the game.
static func text(solo_left: float) -> String:
	if solo_left < 0.0:
		return "You're down! Wait for your partner (or a few seconds)..."
	return "You're down! Back on your feet in %d..." % maxi(1, int(ceil(solo_left)))
