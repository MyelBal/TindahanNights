class_name OmenRules
extends RefCounted
## A voice from below: before the finale, the town's final boss speaks at a few dawns, unnamed, so his entrance
## on the last night pays off what the month set up ("that kept my children out of the dark", "Twenty-four
## nights... you lit your stars"). Before this he appeared out of nowhere on night 24. The pacing rule behind it:
## telegraph the climax and let each peak build on the last (gamedev-skills level-design, the tension curve).
##
## Host only, at a survived night's dawn (NightDirector._finish): at most one line, the first one not yet heard
## whose condition holds; it goes into s.night.omen so every peer's dawn screen shows the same words, and into
## the campaign's heard list so it is never said twice. Original words; "..." is a long pause in the voice.

## Per final boss (FinalBossRules.BOSS): `after` is the boss whose defeat brings the line ("" = the first night
## survived). In the calendar's order, so an old save that is past several bosses hears them one dawn at a time.
const OMENS := {"boss_sitan": [
	{"id": "first", "after": "", "text": "A little light... down here in my dark. How sweet."},
	{"id": "kapre", "after": "boss_kapre", "text": "My Kapre... sleeps. You will answer for every child."},
	{"id": "aswang", "after": "boss_aswang", "text": "Your light grows... I can see it from below."},
	{"id": "king", "after": "boss", "text": "Christmas Eve... I am coming up to meet you."},
]}
## Who the dawn screen says is speaking: he is named only when he climbs out on the finale.
const SPEAKER := "A voice from below"
## Seconds the voice takes over a line (Sfx.omen), and how long the dawn screen keeps it up.
const VOICE_SEC := 4.5
const SHOW_SEC := 7.0


## The omen this dawn brings, {} for none. Only before the finale, only after a night the store survived.
static func due(s: Dictionary, destroyed: bool) -> Dictionary:
	if destroyed or CampaignRules.act(s) >= CampaignRules.FINALE:
		return {}
	var heard: Array = CampaignRules.data(s).get("omens", [])
	for o in OMENS.get(FinalBossRules.boss_for(s), []):
		if heard.has(o.id):
			continue
		var after := str(o.after)
		if after == "" or CampaignRules.stat(s, "k_" + after) > 0:
			return o
		return {}   # in order: a later line waits for this one
	return {}


## Host, at dawn: put this dawn's line (if any) on the night for the dawn screen and mark it heard.
static func at_dawn(s: Dictionary) -> void:
	var night: Dictionary = s.get("night", {})
	night.erase("omen")
	var o := due(s, bool(night.get("destroyed", false)))
	if o.is_empty():
		return
	night["omen"] = str(o.text)
	var c := CampaignRules.data(s)
	if not c.has("omens"):
		c["omens"] = []
	(c.omens as Array).append(str(o.id))
