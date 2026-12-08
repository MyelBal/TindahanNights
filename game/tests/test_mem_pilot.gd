extends TestCase
## MemPilot: a phone plays its part of every memory by itself, to the end, alone or with a PC partner.

const DT := 1.0 / 30.0
const LIMIT := 1800.0   # s: far more than the longest chapter


func _chapter1() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/memory_chapter1.json"))


## Plays a chapter with "her" on the pilot and "him" by `him` (a Callable(m) -> keys). Returns the seconds it took
## (LIMIT when it never ended).
func _play(chapter: int, data: Dictionary, solo: bool, him: Callable) -> float:
	var s := {"money": 0}
	if chapter == 1:
		MemoryRules.start(s)
	else:
		ChapterRules.start(s, chapter)
	var t := 0.0
	while t < LIMIT:
		var m: Dictionary = s.memory
		if str(m.get("step", "")) == "done":
			return t
		var inputs := {"her": MemPilot.keys("her", m, data, solo), "him": him.call(m)}
		if chapter == 1:
			MemoryRules.tick(s, DT, inputs, data)
		else:
			ChapterRules.tick(s, DT, inputs, data)
		t += DT
	return LIMIT


func test_a_phone_alone_plays_every_memory_to_its_end() -> void:
	var data := _chapter1()
	var t := _play(1, data, true, func(m: Dictionary) -> Dictionary: return MemPilot.keys("him", m, data, true))
	assert_true(t < LIMIT, "chapter 1 ends (%.0f s)" % t)
	var chapters := ChapterRules.load_all()
	assert_true(chapters.size() >= 5, "the chapter scripts load")
	for ch in chapters:
		var d: Dictionary = chapters[ch]
		var tc := _play(ch, d, true, func(m: Dictionary) -> Dictionary: return MemPilot.keys("him", m, d, true))
		assert_true(tc < LIMIT, "chapter %d ends (%.0f s)" % [ch, tc])


func test_a_phone_with_a_pc_partner_plays_its_part_and_the_pc_plays_the_other() -> void:
	var data := _chapter1()
	# The PC player here presses what the absent-player AI presses (and F on a capsule once it can close).
	var pc := func(m: Dictionary, d: Dictionary) -> Dictionary:
		if int(m.get("chapter", 1)) < 2:
			return MemoryRules.ai_inputs("him", m)
		var k := ChapterRules.ai_inputs("him", m, d)
		var b := ChapterRules.beat(d, m)
		if str(b.get("kind", "")) == "capsule":
			k.f = float(m.get("t", 0.0)) >= float(b.get("sec", 12.0))
		return k
	assert_true(_play(1, data, false, pc.bind(data)) < LIMIT, "chapter 1 ends")
	var chapters := ChapterRules.load_all()
	for ch in chapters:
		assert_true(_play(ch, chapters[ch], false, pc.bind(chapters[ch])) < LIMIT, "chapter %d ends" % ch)


func test_with_a_partner_the_phone_never_closes_the_capsule_for_them() -> void:
	var data := {"beats": [{"kind": "capsule", "sec": 12.0}]}
	var m := {"chapter": 5, "beat": 0, "t": 12.0 + ChapterRules.CAPSULE_IDLE + 1.0, "step": "beat"}
	assert_true(not bool(MemPilot.keys("her", m, data, false).f), "the Go on button is this player's own word")
	assert_true(bool(MemPilot.keys("her", m, data, true).f), "a phone put down goes on in the end")
	m.t = 12.0 + ChapterRules.CAPSULE_IDLE - 1.0
	assert_true(not bool(MemPilot.keys("her", m, data, true).f), "but never over a long letter")
