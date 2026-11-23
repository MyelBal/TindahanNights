class_name Babble
extends RefCounted
## Customer "voices": a blubbering babble of short syllables instead of real speech, timed to the text so
## the sound and the subtitle typing end together. Every customer has their own pitch (from their seed);
## a disguised aswang speaks low, slow and raspy.

## Seconds of babble per visible character (speech plus a typewriter that keeps pace).
const PER_CHAR := 0.045
const MIN_SEC := 0.5
const MAX_SEC := 3.6


## How long the babble (and the subtitle typing) lasts for `text`.
static func duration(text: String, aswang := false) -> float:
	var n := text.strip_edges().length()
	var d := clampf(n * PER_CHAR, MIN_SEC, MAX_SEC)
	return d * (1.35 if aswang else 1.0)


## The syllable plan for `text`: [{"t": start sec, "len": sec, "pitch": mult}] filling duration(text).
## Words give syllables (about one per 2.6 letters); spaces and punctuation give short pauses.
static func plan(text: String, seed_value: int, aswang := false) -> Array:
	var total := duration(text, aswang)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(text) ^ seed_value
	var units := []  # 1.0 = syllable, 0.0 = pause weight
	for w in text.strip_edges().split(" ", false):
		var letters := 0
		for ch in w:
			if ch.to_lower() != ch.to_upper() or ch.is_valid_int():
				letters += 1
		for i in maxi(1, int(ceil(letters / 2.6))):
			units.append(1.0)
		units.append(0.0)
		if w.ends_with(".") or w.ends_with("!") or w.ends_with("?") or w.ends_with(",") or w.ends_with("..."):
			units.append(0.0)
	var weight := 0.0
	for u in units:
		weight += 1.0 if u > 0.0 else 0.45
	var unit_sec := total / maxf(weight, 1.0)
	var out := []
	var t := 0.0
	for u in units:
		if u > 0.0:
			out.append({"t": t, "len": unit_sec * rng.randf_range(0.7, 0.95), "pitch": rng.randf_range(0.85, 1.2)})
			t += unit_sec
		else:
			t += unit_sec * 0.45
	return out


## Base pitch (Hz) of a customer's voice; `voice` (CustomerTalk.voice_of) keeps girls girls, boys boys,
## elders elders and kids kids, with a per-person variation from the seed.
const VOICES := {"kid": [300.0, 70], "f_young": [230.0, 50], "f_adult": [205.0, 45], "f_elder": [185.0, 30],
	"m_young": [145.0, 35], "m_adult": [120.0, 30], "m_elder": [100.0, 20]}


static func base_hz(seed_value: int, aswang := false, voice := "") -> float:
	if aswang:
		return 78.0 + float(absi(seed_value) % 14)
	if VOICES.has(voice):
		return float(VOICES[voice][0]) + float(absi(seed_value) % int(VOICES[voice][1]))
	return 170.0 + float(absi(seed_value) % 130)
