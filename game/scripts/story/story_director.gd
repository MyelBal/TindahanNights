class_name StoryDirector
extends Node
## Decides when a story scene plays and sends it to every screen. The HOST decides a scene is due, marks it seen in
## _gs.s.story_seen and fires the co-op event "story_scene"; every peer (the host too) plays its own copy
## and may skip it without anyone waiting. Tier scenes need no deciding: each peer plays its own on the
## "result tier_up ok" event. Unknown scene ids play nothing.

const TIER_DELAY := 0.35   # on the host the event comes before the building is rebuilt
const TIER_PHASES := ["summary", "day"]
## The first-night scene (the two of them in front of the store) is the same in every town: once on this device,
## kept in the settings file, not the save. A retried night rolls the save back, a new game starts one, and the
## harbor's first night is another night one (user 2026-12-08: "not every single night").
const PROFILE_SECTION := "story_seen"
const PROFILE_NIGHTFALL := "nightfall"

var world: Node3D
var _gs: Node   # the GameState autoload, by path so a headless test can compile this file


## The scene the night that just began is owed: "nightfall" | "nightfall_harbor" | "boss_<type>" (the type itself) | "".
## Pure (tested). The finale is never one of ours.
static func nightfall_id(s: Dictionary) -> String:
	if s.is_empty():
		return ""
	match CampaignRules.night_kind(s):
		"finale":
			return ""
		"boss", "advent":
			var bosses: Array = CampaignRules.night_bosses(s)
			var type := str(bosses[0]) if not bosses.is_empty() else ""
			return type if StoryScenes.BOSSES.has(type) else ""
	if TownRules.night(s) == 1:
		return "nightfall" if TownRules.id(s) == "barangay" else "nightfall_harbor"
	return ""


## The scene owed tonight once this device's own record is counted: a nightfall already seen here is not owed.
static func owed(id: String, nightfall_seen_here: bool) -> String:
	return "" if id in StoryScenes.NIGHTFALL_IDS and nightfall_seen_here else id


## Add `id` to s.story_seen; false when it was there already (an old save has no key).
static func mark(s: Dictionary, id: String) -> bool:
	var seen: Array = s.get("story_seen", [])
	if id == "" or seen.has(id):
		return false
	seen.append(id)
	s["story_seen"] = seen
	return true


## Host: does this boss get its entrance? Once per type per save (s.boss_intro_seen). A boss that arrives while a
## cutscene holds the screen is not marked, so it gets its entrance next time. `force`: the --boss-intro test flag.
static func claim_intro(s: Dictionary, type: String, busy: bool, force := false) -> bool:
	if busy or not BossCamPath.CARDS.has(type):
		return false
	var seen: Array = s.get("boss_intro_seen", [])
	if seen.has(type):
		return force
	seen.append(type)
	s["boss_intro_seen"] = seen
	return true


func _ready() -> void:
	_gs = get_node("/root/GameState")
	_gs.event.connect(_on_event)
	var args: Dictionary = world.get("_args") if world != null else {}
	if world != null and not args.has("scene"):   # a scene asked for by flag has the screen to itself
		var inside := TierInsideWatch.new()
		inside.world = world
		add_child(inside)
	if args.has("scene"):   # test flag: --scene=ID --scene-at=S (default 4 s)
		get_tree().create_timer(float(args.get("scene-at", 4.0))).timeout.connect(func() -> void:
			play(str(args.scene))
			if args.has("scene-shots") and args.has("shot"):
				for c in world.get_children():
					if c is Cutscene:
						var shots := SceneShots.new()
						shots.scene = c
						shots.path = str(args.shot)
						shots.times = Array(str(args["scene-shots"]).split(","))
						add_child(shots)
			if args.has("scene-skip"):   # --scene-skip=S: skip it S seconds in (to see the world given back)
				get_tree().create_timer(float(args["scene-skip"])).timeout.connect(func() -> void:
					for c in world.get_children():
						if c is Cutscene:
							c.skip()))


## Host: a scene is due. Everyone, the host included, plays it when the event arrives.
func start(id: String) -> void:
	_gs.host_event("story_scene", {"id": id})


## This peer only (also what a replay button calls).
func play(id: String) -> void:
	var sp := StoryScenes.spec(id, _gs.s)
	if sp == null or world == null:
		return
	var cs := Cutscene.play(world, sp)
	if cs != null and id in StoryScenes.NIGHTFALL_IDS:
		cs.finished.connect(_after_nightfall, CONNECT_ONE_SHOT)


## The first night's "the path rises" show happened behind the scene: show it now.
func _after_nightfall(_id: String, _skipped: bool) -> void:
	var paths = world.get("_lane_paths") if is_instance_valid(world) else null
	if is_instance_valid(paths) and str(_gs.s.get("phase", "")) == "night":
		paths.replay_rise()


func _on_event(name: String, data: Dictionary) -> void:
	match name:
		"night_start":
			if _gs.is_host():
				var id := owed(nightfall_id(_gs.s), _nightfall_seen_here())
				if id != "" and mark(_gs.s, id):
					if id in StoryScenes.NIGHTFALL_IDS:
						_game().call("_save", PROFILE_SECTION, PROFILE_NIGHTFALL, true)
					start(id)
		"story_scene":
			play(str(data.get("id", "")))
		"result":
			if str(data.get("action", "")) == "tier_up" and str(data.get("result", "")) == "ok" \
					and str(_gs.s.get("phase", "")) in TIER_PHASES:
				get_tree().create_timer(TIER_DELAY).timeout.connect(_play_tier)
		"boss_arrive":
			BossEntranceCam.arrive(world, str(data.get("type", "")), bool(data.get("intro", false)))


func _game() -> Node:
	return get_node("/root/Game")


func _nightfall_seen_here() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(str(_game().call("_path"))) == OK and bool(cfg.get_value(PROFILE_SECTION, PROFILE_NIGHTFALL, false))


func _play_tier() -> void:
	if str(_gs.s.get("phase", "")) in TIER_PHASES:
		play("tier")
