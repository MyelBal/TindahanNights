class_name ChapterRules
extends RefCounted
## Data-driven memory chapters (2 and up): a chapter is a JSON list of beats; each beat names a set (the
## place), a kind (how it plays) and its lines, so the words can be rewritten without touching code.
## State lives in s.memory: {"chapter", "beat", "t", "line", "meter", "choice", "pressed"}. Pure: the host
## ticks it, snapshots sync it, MemoryStage/MemoryUI draw it.
##
## Beat kinds (fields in brackets are optional):
## - narrate:     lines (strings) shown one after another, [sec] per line (4).
## - dialogue:    lines {speaker, text}; advances every [sec] (3.6) or when either player presses F.
## - hold:        `role` holds F to fill a meter over [sec] (2); prompt.
## - walk_together: both hold W to walk (missing players are helped by AI); fills over [sec] (8); lines
##                are spoken along the way at even steps.
## - timed_press: `role` presses F while a window is open ([at] 2.5 s, [width] 1.2 s); a miss repeats.
## - choice:      `role` picks one of options [{label, lines}] with A/D, F to confirm; plays its lines.
## - together:    both players hold F at the same time for [sec] (1.5).
## - capsule:     the memory capsule opens (letter, photos, videos); after [sec] (12) each player's F says they have read it;
##                both, or CAPSULE_WAIT after the first, goes on.
## - tap:         both players tap F (each press counts, team total [taps] 30); lines along the way.
## - look:        `role` holds Q or E to turn and look ([sec] 1.5).
## - freeze:      no control for [sec] (3); lines narrate the moment.

## The Monthsary memory's id (it keeps the number 5 so old saves load). It is a date, not a numbered chapter:
## no night unlocks it, NeighbourWatch starts it on the game's December 9.
const MONTHSARY := 5
## s.memory[BACK] = "summary": this memory was opened over the closing screen and returns to it.
const BACK := "back"
const NARRATE_SEC := 4.0
const LINE_SEC := 3.6
## The capsule: one player has read it, the other has this long (s) before it goes on without them (never stuck).
const CAPSULE_WAIT := 180.0
## ...and a capsule nobody at all answers (a device that was put down) goes on after this much more than its [sec].
const CAPSULE_IDLE := 900.0


static func start(s: Dictionary, chapter: int) -> void:
	s.phase = "memory"
	s.memory = {"chapter": chapter, "beat": 0, "t": 0.0, "line": 0, "meter": 0.0, "choice": 0, "picked": -1,
		"step": "beat", "done": false}


static func beat(data: Dictionary, m: Dictionary) -> Dictionary:
	var beats: Array = data.get("beats", [])
	var i := int(m.get("beat", 0))
	return beats[i] if i >= 0 and i < beats.size() else {}


static func _next(m: Dictionary, data: Dictionary) -> String:
	m.beat = int(m.beat) + 1
	m.t = 0.0
	m.line = 0
	m.meter = 0.0
	m.choice = 0
	m.picked = -1
	for k in ["read_her", "read_him", "read_t"]:
		m.erase(k)
	if int(m.beat) >= (data.get("beats", []) as Array).size():
		m.done = true
		m.step = "done"
		return "done"
	return "beat"


static func _role(inputs: Dictionary, role: String) -> Dictionary:
	return inputs.get(role, {})


## Every real player in the scene has read the capsule (a part the AI plays keeps nobody waiting).
static func _all_read(m: Dictionary, inputs: Dictionary) -> bool:
	for r in inputs:
		if not inputs[r].get("ai", false) and not m.get("read_" + str(r), false):
			return false
	return true


## `role` has read the capsule and the other player has not yet.
static func waits_for_partner(m: Dictionary, role: String) -> bool:
	return bool(m.get("read_" + role, false))


## Advance by dt. inputs = {"her": {w,a,d,f,q,e}, "him": {...}} (missing roles: AI helps). Returns an event:
## "", "beat" (a new beat began), "line", "miss", "done".
static func tick(s: Dictionary, dt: float, inputs: Dictionary, data: Dictionary) -> String:
	var m: Dictionary = s.memory
	if m.get("done", false):
		return ""
	m.t = float(m.t) + dt
	var b := beat(data, m)
	if b.is_empty():
		return _next(m, data)
	var lines: Array = b.get("lines", [])
	var role: String = b.get("role", "him")
	var me := _role(inputs, role)
	match str(b.get("kind", "narrate")):
		"narrate":
			var sec := float(b.get("sec", NARRATE_SEC))
			m.line = mini(int(float(m.t) / sec), lines.size())
			if float(m.t) >= sec * maxi(1, lines.size()):
				return _next(m, data)
		"dialogue":
			var any_f: bool = bool(_role(inputs, "her").get("f", false)) or bool(_role(inputs, "him").get("f", false))
			if float(m.t) >= float(b.get("sec", LINE_SEC)) or (any_f and float(m.t) > 0.8):
				m.line = int(m.line) + 1
				m.t = 0.0
				if int(m.line) >= lines.size():
					return _next(m, data)
				return "line"
		"hold":
			if me.get("f", false):
				m.meter = minf(1.0, float(m.meter) + dt / float(b.get("sec", 2.0)))
			if float(m.meter) >= 1.0:
				return _next(m, data)
		"walk_together":
			var both := true
			for r in ["her", "him"]:
				var inp := _role(inputs, r)
				if not inp.is_empty() and not inp.get("w", false):
					both = false
			if both:
				m.meter = minf(1.0, float(m.meter) + dt / float(b.get("sec", 8.0)))
			var n := lines.size()
			if n > 0:
				var want := mini(int(float(m.meter) * n), n - 1)
				if want != int(m.line):
					m.line = want
					return "line"
			if float(m.meter) >= 1.0:
				return _next(m, data)
		"timed_press":
			var at := float(b.get("at", 2.5))
			var width := float(b.get("width", 1.2))
			var pressed := MemoryRules.press_time(me, float(m.t), ["f"])   # when she pressed, as she saw it
			var open: bool = pressed >= at and pressed <= at + width
			if me.get("f", false) and open:
				return _next(m, data)
			if float(m.t) > at + width:
				m.t = 0.0
				return "miss"
		"choice":
			var opts: Array = b.get("options", [])
			if int(m.picked) < 0:
				if me.get("a", false) and float(m.get("moved", -1.0)) < float(m.t) - 0.25:
					m.choice = posmod(int(m.choice) - 1, opts.size())
					m.moved = m.t
				elif me.get("d", false) and float(m.get("moved", -1.0)) < float(m.t) - 0.25:
					m.choice = posmod(int(m.choice) + 1, opts.size())
					m.moved = m.t
				elif me.get("f", false) and float(m.t) > 0.6:
					m.picked = m.choice
					m.t = 0.0
					m.line = 0
					return "line"
			else:
				var said: Array = opts[int(m.picked)].get("lines", [])
				if float(m.t) >= LINE_SEC:
					m.line = int(m.line) + 1
					m.t = 0.0
					if int(m.line) >= said.size():
						return _next(m, data)
					return "line"
		"capsule":
			# One player's F must not shut a long letter the other is still reading.
			if float(m.t) >= float(b.get("sec", 12.0)):
				for r in ["her", "him"]:
					if _role(inputs, r).get("f", false) and not m.get("read_" + r, false):
						m["read_" + r] = true
						m["read_t"] = float(m.get("read_t", m.t))
			if m.has("read_t") and (_all_read(m, inputs) or float(m.t) >= float(m.read_t) + CAPSULE_WAIT):
				return _next(m, data)
		"tap":
			var need := float(b.get("taps", 30))
			for r in ["her", "him"]:
				var inp := _role(inputs, r)
				var down: bool = inp.get("f", false)
				if down and not bool(m.get("tap_" + r, false)):
					m.meter = minf(1.0, float(m.meter) + 1.0 / need)
				m["tap_" + r] = down
			var tn := lines.size()
			if tn > 0:
				var tw := mini(int(float(m.meter) * tn), tn - 1)
				if tw != int(m.line):
					m.line = tw
					return "line"
			if float(m.meter) >= 1.0:
				return _next(m, data)
		"together":
			var her_f: bool = _role(inputs, "her").get("f", true)
			var him_f: bool = _role(inputs, "him").get("f", true)
			if her_f and him_f:
				m.meter = minf(1.0, float(m.meter) + dt / float(b.get("sec", 1.5)))
			else:
				m.meter = maxf(0.0, float(m.meter) - dt)
			if float(m.meter) >= 1.0:
				return _next(m, data)
		"look":
			if me.get("q", false) or me.get("e", false):
				m.meter = minf(1.0, float(m.meter) + dt / float(b.get("sec", 1.5)))
			if float(m.meter) >= 1.0:
				return _next(m, data)
		"freeze":
			var sec2 := float(b.get("sec", 3.0))
			m.line = mini(int(float(m.t) / maxf(0.1, sec2 / maxi(1, lines.size()))), lines.size())
			if float(m.t) >= sec2:
				return _next(m, data)
		_:
			return _next(m, data)
	return ""


## The text on screen for the current moment: {speaker, text} ("" speaker = narration), or {}.
static func current_line(data: Dictionary, m: Dictionary) -> Dictionary:
	var b := beat(data, m)
	if b.is_empty():
		return {}
	var lines: Array = b.get("lines", [])
	if str(b.get("kind", "")) == "choice" and int(m.get("picked", -1)) >= 0:
		lines = b.options[int(m.picked)].get("lines", [])
	var i := mini(int(m.get("line", 0)), lines.size() - 1)
	if i < 0:
		return {}
	var l = lines[i]
	return l if l is Dictionary else {"speaker": "", "text": str(l)}


## A memory opened over the closing screen gives it back (same day, the night still to come): true if it was one.
static func back_to_closing(s: Dictionary) -> bool:
	if str(s.get("memory", {}).get(BACK, "")) != "summary":
		return false
	s.phase = "summary"
	return true


## Which chapter (2+) should play at a dawn: the next one whose night has passed, if its data exists.
## Never the Monthsary: the chapter after it follows the one before it.
static func chapter_due(s: Dictionary, available: Array) -> int:
	var seen: Array = s.get("memories", [])
	for ch in available:
		var n := int(ch)
		var before := n - 2 if n - 1 == MONTHSARY else n - 1
		if n >= 2 and n != MONTHSARY and not seen.has(n) and int(s.get("day", 0)) >= n and seen.has(before):
			return n
	return 0


## A gentle partner for a role nobody is playing (solo, or the other player is away): walks, holds,
## waves on time and picks after a moment, but never skips dialogue.
static func ai_inputs(role: String, m: Dictionary, data: Dictionary) -> Dictionary:
	var i := {"w": false, "a": false, "d": false, "f": false, "q": false, "e": false, "ai": true}
	var b := beat(data, m)
	var mine: bool = str(b.get("role", "him")) == role
	var t := float(m.get("t", 0.0))
	match str(b.get("kind", "")):
		"walk_together", "together":
			i.w = true
			i.f = true
		"tap":
			i.f = fmod(t + (0.0 if role == "her" else 0.11), 0.32) < 0.16
		"capsule":
			i.f = t >= float(b.get("sec", 12.0)) + CAPSULE_IDLE   # an absent partner never rushes the reader
		"hold":
			i.f = mine
		"look":
			i.q = mine
		"timed_press":
			i.f = mine and t > float(b.get("at", 2.5)) + float(b.get("width", 1.2)) * 0.35
		"choice":
			i.f = mine and int(m.get("picked", -1)) < 0 and t > 2.5
	return i


## Every chapter script (2 and up) found in res://data, by number.
static func load_all() -> Dictionary:
	var out := {}
	for ch in range(2, 10):
		var p := "res://data/memory_chapter%d.json" % ch
		if FileAccess.file_exists(p):
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary:
				out[ch] = d
	return out
