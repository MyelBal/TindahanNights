class_name MemoryRules
extends RefCounted
## Memory chapter 1 as a pure step machine over s.memory (host runs it; snapshots sync it).
## Steps: title -> classroom -> pen -> gaze -> approach -> talk -> montage -> bike_intro -> bike -> ending -> done.
## Inputs per role ("her", "him"): {w, a, d, f, q, e}. Missing roles are played by a gentle AI.

const STEPS := ["title", "classroom", "pen", "gaze", "approach", "talk", "montage", "bike_intro", "bike", "ending", "done"]
const PEN_HITS := 5
const BIKE_LENGTH := 22.0
## The furthest back (s) a press is judged (lag compensation, see press_time).
const MAX_REWIND := 0.4


static func start(s: Dictionary) -> void:
	s.phase = "memory"
	s.memory = {"chapter": 1, "step": "title", "t": 0.0, "line": 0, "pen": 0, "pen_ring": 0.0, "gaze": 0.0,
		"approach": 0.0, "bike": 0.0, "wobble": 0.0, "falls": 0, "steady": false}


static func _next(m: Dictionary) -> void:
	m.step = STEPS[mini(STEPS.find(m.step) + 1, STEPS.size() - 1)]
	m.t = 0.0
	m.line = 0


## Advance by dt. `inputs` = {"her": {...}, "him": {...}}; `data` = the chapter JSON.
static func tick(s: Dictionary, dt: float, inputs: Dictionary, data: Dictionary) -> String:
	var m: Dictionary = s.memory
	m.t += dt
	var her: Dictionary = inputs.get("her", {})
	var him: Dictionary = inputs.get("him", {})
	var ev := ""
	match m.step:
		"title":
			if m.t > 4.0:
				_next(m)
		"classroom":
			m.line = mini(int(m.t / 4.0), data.classroom.size())
			if m.t > 4.0 * data.classroom.size():
				_next(m)
		"pen":
			# A ring flashes every 1.1 s; pressing Q or E inside the window counts.
			m.pen_ring = fmod(m.t, 1.1)
			if her.get("q", false) or her.get("e", false):
				# Judged when she pressed, as she saw the ring (her press reaches the host a moment later).
				var at := press_time(her, float(m.t))
				var ring := fmod(at, 1.1)
				if ring > 0.75 and ring < 1.05 and float(m.get("pen_hit_at", -1.0)) < at - 0.4:
					m.pen += 1
					m.pen_hit_at = at
					ev = "pen_hit"
			if m.pen >= PEN_HITS:
				_next(m)
		"gaze":
			if him.get("f", false):
				m.gaze = minf(1.0, m.gaze + dt / 2.0)
			if m.gaze >= 1.0:
				_next(m)
		"approach":
			if him.get("w", false):
				m.approach = minf(1.0, m.approach + dt / 3.0)
			if m.approach >= 1.0:
				_next(m)
		"talk":
			if m.t > 3.6 or him.get("f", false) and m.t > 0.8 or her.get("f", false) and m.t > 0.8:
				m.line += 1
				m.t = 0.0
				if m.line >= data.talk.size():
					_next(m)
		"montage":
			m.line = mini(int(m.t / 4.0), data.montage.size())
			if m.t > 4.0 * data.montage.size():
				_next(m)
		"bike_intro":
			m.line = mini(int(m.t / 4.0), data.bike_intro.size())
			if m.t > 4.0 * data.bike_intro.size():
				_next(m)
		"bike":
			ev = _bike(m, dt, her, him)
		"ending":
			if m.t > 7.0:
				_next(m)
				s.money += int(data.get("reward_money", 0))
				ev = "done"
	return ev


## When a press in `inp` was made, in scene time: the earliest "<key>_at" of `keys` (MemInput taps carry the time
## the player saw), else `now`. Never later than `now`, never more than MAX_REWIND before it, never below 0
## (fail closed: an old or forged time cannot reach back further).
static func press_time(inp: Dictionary, now: float, keys := ["q", "e"]) -> float:
	var at := now
	for k in keys:
		if inp.has(k + "_at"):
			at = minf(at, float(inp[k + "_at"]))
	return clampf(at, maxf(0.0, now - MAX_REWIND), now)


## Bike: pedaling moves forward but adds wobble; leaning (A/D) against the wobble rights it;
## the helper holding F close by halves the wobble. Too much wobble = a fall (back a few meters).
static func _bike(m: Dictionary, dt: float, her: Dictionary, him: Dictionary) -> String:
	var pedal: bool = her.get("w", false)
	var lean := (1.0 if her.get("d", false) else 0.0) - (1.0 if her.get("a", false) else 0.0)
	m.steady = him.get("f", false)
	var drift := sin(m.t * 1.7) * 0.6 + sin(m.t * 3.1) * 0.4
	var gain := (0.9 if pedal else 0.3) * (0.45 if m.steady else 1.0)
	m.wobble = clampf(m.wobble + (drift * gain - lean * 1.4 * signf(m.wobble + 0.0001) * absf(m.wobble) * 1.8 - m.wobble * 0.6) * dt, -1.2, 1.2)
	if pedal:
		m.bike = minf(BIKE_LENGTH, m.bike + dt * 2.4)
	if absf(m.wobble) >= 1.0:
		m.falls += 1
		m.bike = maxf(0.0, m.bike - 4.0)
		m.wobble = 0.0
		return "fall"
	if m.bike >= BIKE_LENGTH:
		_next(m)
		return "bike_done"
	return ""


## Gentle AI for a missing role, so a solo player can play either part.
static func ai_inputs(role: String, m: Dictionary) -> Dictionary:
	var i := {"w": false, "a": false, "d": false, "f": false, "q": false, "e": false}
	match m.step:
		"pen":
			if role == "her" and m.pen_ring > 0.85 and m.pen_ring < 0.95:
				i.q = true
		"gaze":
			i.f = role == "him"
		"approach":
			i.w = role == "him"
		"bike":
			if role == "her":
				i.w = true
				i.a = m.wobble > 0.25
				i.d = m.wobble < -0.25
			else:
				i.f = true
	return i
