class_name MemPilot
extends RefCounted
## A phone plays its own part of a memory scene by itself (user 2026-12-04: "the phone should do its work
## automatically so phone player no need to interact in these memories just pc"). It presses what the gentle AI
## for an absent player presses (MemoryRules / ChapterRules.ai_inputs), from the scene as the phone shows it, and
## sends it as that player's keys, so the PC player still plays together with it. The `--mem-bot` test flag uses
## the same keys on a PC.

## The keys for `role` in the scene `m` ({w, a, d, f, q, e}). `data` is the chapter script (chapters 2 and up).
## `solo`: nobody else is playing. With a partner, the capsule is this player's to close (the Go on button:
## CapsuleView): the pilot never says "read" for them.
static func keys(role: String, m: Dictionary, data: Dictionary, solo: bool) -> Dictionary:
	if int(m.get("chapter", 1)) < 2:
		return MemoryRules.ai_inputs(role, m)
	var k := ChapterRules.ai_inputs(role, m, data)
	k.erase("ai")   # a real player holds this phone: the capsule waits for them
	var b := ChapterRules.beat(data, m)
	if str(b.get("kind", "")) == "capsule" and not solo:
		k.f = false
	return k
