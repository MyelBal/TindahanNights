class_name MonthsaryScene
extends RefCounted
## The Monthsary scene as data for Cutscene: 29 seconds on the hill, the words, the sounds. The picture is
## MonthsaryStage. Our lines are short and generic on purpose: the couple's own words come from them, not us.

const LENGTH := 29.0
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
		[25.4, 3.0, "Keep one lit. For the next ninth."],
	]
	sp.title_at = 20.5
	sp.title = "HAPPY MONTHSARY"
	sp.subtitle = "Here's to the two of you."
	sp.title_sec = 4.0
	var cues: Array = [[0.5, "bell", -10.0, 0.0], [7.6, "bark", -14.0, 0.0], [20.5, "dawn", -6.0, 0.0], [28.2, "magic", -8.0, 0.0]]
	for i in CHIME_NOTES.size():
		cues.append([MonthsaryStage.FIRST_RELEASE + MonthsaryStage.RELEASE_GAP * float(i), "chime", -3.0, float(CHIME_NOTES[i])])
	var k := 0
	while MonthsaryStage.FW_FROM + MonthsaryStage.FW_GAP * float(k) <= MonthsaryStage.FW_TO + 0.01:
		cues.append([MonthsaryStage.FW_FROM + MonthsaryStage.FW_GAP * float(k), "firework", -10.0, 0.0])
		k += 1
	sp.cues = cues
	return sp
