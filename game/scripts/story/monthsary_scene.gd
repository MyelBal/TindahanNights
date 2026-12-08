class_name MonthsaryScene
extends RefCounted
## The Monthsary scene as data for Cutscene: 31 seconds on the hill, the words, the sounds. The picture is
## MonthsaryStage. Our lines are short and generic on purpose: the couple's own words come from them, not us.

const LENGTH := MonthsaryStage.LENGTH
## The rising chimes, one per heart lantern: semitones above the bell's own pitch.
const CHIME_NOTES := [0, 2, 4, 5, 7, 9, 11, 12, 16]


static func spec() -> CutsceneSpec:
	var sp := CutsceneSpec.new()
	sp.id = "monthsary"
	sp.length = LENGTH
	sp.stage = MonthsaryStage.new()
	sp.music = "memory"
	sp.tap_hearts = true
	sp.lines = [
		[0.8, 3.4, "The store is closed. The hill is quiet."],
		[5.2, 3.8, "Nothing comes up the hill tonight. Only the two of you."],
		[10.4, 3.6, "Nine hearts..."],
		[14.6, 3.4, "...on the ninth."],
		[MonthsaryStage.FACES_FROM + 0.4, 3.0, "Keep one lit. For the next ninth."],
	]
	var cues: Array = [[0.5, "bell", -10.0, 0.0], [7.6, "bark", -14.0, 0.0], [MonthsaryStage.DRAW_FROM, "magic", -6.0, 0.0],
		[MonthsaryStage.CLOSED_AT, "dawn", -6.0, 0.0], [30.2, "magic", -8.0, 0.0]]
	for i in CHIME_NOTES.size():
		cues.append([MonthsaryStage.release_time(i), "chime", -3.0, float(CHIME_NOTES[i])])
	var k := 0
	while MonthsaryStage.FW_FROM + MonthsaryStage.FW_GAP * float(k) <= MonthsaryStage.FW_TO + 0.01:
		cues.append([MonthsaryStage.FW_FROM + MonthsaryStage.FW_GAP * float(k), "firework", -10.0, 0.0])
		k += 1
	sp.cues = cues
	return sp
