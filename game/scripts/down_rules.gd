class_name DownRules
extends RefCounted
## When a downed player gets back up without a partner's revive.
## User test 2026-11-27 round 6: both players went down at night, a memory chapter followed, and back in the
## store each saw the other lying on the floor while both could walk. Only a partner's revive or the solo timer
## cleared `downed`, and nothing did when a night ended with the whole team down.

## Game events that start a safe stretch (the store, a story scene, the forest trip): everyone stands up whole.
const RESTORE_EVENTS := ["day_start", "memory_start", "memory_end", "expedition_start", "siege_start"]


## Whether a downed player gets up by themself after Player.SOLO_REVIVE_SEC: alone, or when every partner is
## down too (a team wipe at night: nobody is left to revive anyone, so the store takes hits meanwhile instead
## of the night locking up). `partners_downed`: one bool per other player.
static func can_get_up_alone(partners_downed: Array) -> bool:
	for d in partners_downed:
		if not bool(d):
			return false
	return true


static func restores_on(event: String) -> bool:
	return event in RESTORE_EVENTS
