class_name Snd
extends RefCounted
## Test-safe access to the Sfx autoload (scripts used by headless tests must not name autoloads).


static func _sfx(from: Node) -> Node:
	if from == null or not from.is_inside_tree():
		return null
	return from.get_tree().root.get_node_or_null("Sfx")


static func play(from: Node, name: String, at: Variant = null, volume_db := 0.0) -> void:
	var sfx := _sfx(from)
	if sfx:
		sfx.play(name, at, volume_db)


## An exact pitch (clamped 0.25..4), for sounds that climb.
static func pitched(from: Node, name: String, pitch: float, volume_db := 0.0) -> void:
	var sfx := _sfx(from)
	if sfx:
		sfx.play_pitched(name, pitch, volume_db)


## A combo counter's blip: level 0..12 climbs a major pentatonic.
static func combo_up(from: Node, level: int) -> void:
	pitched(from, "combo_up", SoundBank.combo_pitch(level))


static func streak(from: Node, n: int) -> void:
	play(from, "streak_%d" % clampi(n, 1, 5))


## Lower the music for a moment (`db` below zero).
static func duck(from: Node, db: float, sec: float) -> void:
	var sfx := _sfx(from)
	if sfx:
		sfx.duck(db, sec)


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
	var sfx := _sfx(from)
	if sfx:
		sfx.music(name)
