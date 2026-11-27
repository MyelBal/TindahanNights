class_name Snd
extends RefCounted
## Test-safe access to the Sfx autoload (scripts used by headless tests must not name autoloads).


static func play(from: Node, name: String, at: Variant = null, volume_db := 0.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	var sfx := from.get_tree().root.get_node_or_null("Sfx")
	if sfx:
		sfx.play(name, at, volume_db)


## Which music fits: day music in the store, the serious night theme after dark, the boss theme while a
## boss is out (`bosses` alive), the marimba on an expedition, the music box at dawn.
## `night_kind` is CampaignRules.night_kind: the finale night plays its own track the whole night, bosses
## and all (user test 2026-11-27 round 6: "a final track for the finale night and the final boss").
static func track_for(phase: String, bosses := 0, night_kind := "normal") -> String:
	match phase:
		"day", "summary":
			return "day"
		"expedition":
			return "forest"
		"dawn":
			return "title"
	if night_kind == "finale":
		return "final"
	return "boss" if bosses > 0 else "night"


static func music(from: Node, name: String) -> void:
	if from == null or not from.is_inside_tree():
		return
	var sfx := from.get_tree().root.get_node_or_null("Sfx")
	if sfx:
		sfx.music(name)
