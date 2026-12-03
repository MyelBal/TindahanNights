class_name MemPilot
extends RefCounted
## A phone plays its own part of a memory scene by itself (user 2026-12-04: "the phone should do its work
## automatically so phone player no need to interact in these memories just pc"). It presses what the gentle AI
## for an absent player presses (MemoryRules / ChapterRules.ai_inputs), from the scene as the phone shows it, and
## sends it as that player's keys, so the PC player still plays together with it. The `--mem-bot` test flag uses
## the same keys on a PC.

## Seconds a capsule stays open past its shortest time before a phone playing alone moves on.
const CAPSULE_READ := 4.0


## The keys for `role` in the scene `m` ({w, a, d, f, q, e}). `data` is the chapter script (chapters 2 and up).
## `solo`: nobody else is playing. With a partner, the capsule waits for them: any F moves it on for both, and the
## PC player may still be reading (the phone has its own Go on button: CapsuleView).
static func keys(role: String, m: Dictionary, data: Dictionary, solo: bool) -> Dictionary:
	if int(m.get("chapter", 1)) < 2:
		return MemoryRules.ai_inputs(role, m)
	var k := ChapterRules.ai_inputs(role, m, data)
	var b := ChapterRules.beat(data, m)
	if str(b.get("kind", "")) == "capsule":
		k.f = solo and float(m.get("t", 0.0)) >= float(b.get("sec", 12.0)) + CAPSULE_READ
	return k
