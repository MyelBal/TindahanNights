class_name StoryScenes
extends RefCounted
## Every scene id -> its CutsceneSpec. An unknown id gives null (fail closed: nothing plays).

const MONTHSARY_PATH := "res://scripts/story/monthsary_scene.gd"
const NIGHTFALL_IDS := ["nightfall", "nightfall_harbor"]

## The six act bosses: [line (0.3 s, 2.4 s long), title, the line under it].
const BOSSES := {
	"boss_kapre": ["Tobacco smoke, and no one on the road.", "KAPRE LORD", "The giant in the tree"],
	"boss_aswang": ["Every dog in the barangay stops barking.", "ASWANG MATRIARCH", "Mother of the hungry"],
	"boss": ["Tonight every road leads back to him.", "TIKBALANG KING", "Lord of the lost road"],
	"boss_jiangshi": ["Something is hopping on the pier.", "JIANGSHI ELDER", "He counts your breaths"],
	"boss_penanggalan": ["A smell of vinegar on the sea wind.", "PENANGGALAN MOTHER", "She leaves her body at home"],
	"boss_pontianak": ["Sweet flowers, where none are growing.", "PONTIANAK QUEEN", "Do not answer the crying"],
}


## The spec for scene `id` in the game state `s` (null for an unknown id). `with_stage` false leaves the stage out:
## a headless test cannot build a 3D stage (the title's pets name the GameState autoload) and only reads the numbers.
## The stages are loaded by path for the same reason: this file then compiles in a test.
static func spec(id: String, s: Dictionary, with_stage := true) -> CutsceneSpec:
	if id == "monthsary":
		# Builder B's file: reached by path so this one compiles before it exists.
		if not ResourceLoader.exists(MONTHSARY_PATH):
			return null
		return (load(MONTHSARY_PATH) as GDScript).call("spec") as CutsceneSpec
	if id in NIGHTFALL_IDS:
		return _nightfall(id, with_stage)
	if id == "tier":
		return _tier(s, with_stage)
	if BOSSES.has(id):
		return _boss(id, with_stage)
	return null


## The name on a replay button; "" when the scene cannot be replayed.
static func display_name(id: String) -> String:
	if id == "monthsary":
		return "The ninth night"
	if id in NIGHTFALL_IDS:
		return "The first night"
	if BOSSES.has(id):
		return str(BOSSES[id][1]).capitalize()
	return ""


## Every id the table knows (the tests walk it).
static func all_ids() -> Array:
	var ids: Array = ["monthsary", "tier"]
	ids.append_array(NIGHTFALL_IDS)
	ids.append_array(BOSSES.keys())
	return ids


static func _nightfall(id: String, with_stage: bool) -> CutsceneSpec:
	var sp := CutsceneSpec.new()
	sp.id = id
	sp.length = 7.0
	if with_stage:
		sp.stage = (load("res://scripts/story/nightfall_stage.gd") as GDScript).new()
	sp.lines = [[0.3, 2.2, "The last customer goes home."], [2.8, 2.0, "The lights go out. Their eyes do not."]]
	sp.title_at = 5.0
	sp.title = "NIGHT ONE"
	sp.subtitle = "Hold the store. Together."
	sp.title_sec = 1.9
	sp.cues = [[0.2, "bell", 0.0, 0.0], [2.6, "clunk", -8.0, 0.0], [3.1, "clunk", -8.0, 0.0], [3.6, "clunk", -8.0, 0.0],
		[3.4, "rumble", 0.0, 0.0], [5.0, "wave", 0.0, 0.0]]
	return sp


static func _boss(id: String, with_stage: bool) -> CutsceneSpec:
	var words: Array = BOSSES[id]
	var sp := CutsceneSpec.new()
	sp.id = id
	sp.length = 6.5
	if with_stage:
		sp.stage = (load("res://scripts/story/boss_stage.gd") as GDScript).new(id)
	sp.lines = [[0.3, 2.4, str(words[0])]]
	sp.title_at = 4.3
	sp.title = str(words[1])
	sp.subtitle = str(words[2])
	sp.title_sec = 2.0
	sp.cues = [[0.4, "thud", -9.0, 0.0], [1.0, "thud", -5.0, 0.0], [1.6, "thud", 0.0, 0.0], [2.0, "rumble", 0.0, 0.0],
		[2.2, "boom", 0.0, 0.0], [4.2, "boss_sting", 0.0, 0.0]]
	return sp


## The new store: live, in the real world, framed from the footprint of the tier just bought.
static func _tier(s: Dictionary, with_stage: bool) -> CutsceneSpec:
	var rect := StoreLayout.footprint(int(s.get("store_tier", 1)))
	var sp := CutsceneSpec.new()
	sp.id = "tier"
	sp.length = 6.5
	sp.live = true
	if with_stage:
		sp.stage = (load("res://scripts/story/tier_stage.gd") as GDScript).new(rect.position.x + rect.size.x * 0.5, rect.size.x, rect.end.y)
	sp.title_at = 4.6
	sp.title = str(StoreTiers.tier(s).name).to_upper()
	sp.subtitle = "Look what the two of you built."
	sp.title_sec = 1.9
	sp.cues = [[0.1, "thud", 0.0, 0.0], [0.3, "build", 0.0, 0.0], [1.5, "evolve", 0.0, 0.0], [2.0, "firework", -8.0, 0.0],
		[2.4, "kaching", 0.0, 0.0], [2.8, "firework", -8.0, 0.0], [3.6, "firework", -8.0, 0.0], [4.6, "jingle", -4.0, 0.0]]
	return sp
