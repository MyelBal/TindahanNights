class_name StoryScenes
extends RefCounted
## Every scene id -> its CutsceneSpec. An unknown id gives null (fail closed: nothing plays).

const MONTHSARY_PATH := "res://scripts/story/monthsary_scene.gd"


## The spec for scene `id` in the game state `s` (null for an unknown id).
static func spec(id: String, s: Dictionary) -> CutsceneSpec:
	if id == "monthsary":
		# Builder B's file: reached by path so this one compiles before it exists.
		if not ResourceLoader.exists(MONTHSARY_PATH):
			return null
		return (load(MONTHSARY_PATH) as GDScript).call("spec") as CutsceneSpec
	return null


## The name on a replay button; "" when the scene cannot be replayed.
static func display_name(id: String) -> String:
	match id:
		"monthsary":
			return "The ninth night"
	return ""
