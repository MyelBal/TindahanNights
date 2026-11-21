class_name Snd
extends RefCounted
## Test-safe access to the Sfx autoload (scripts used by headless tests must not name autoloads).


static func play(from: Node, name: String, at: Variant = null, volume_db := 0.0) -> void:
	if from == null or not from.is_inside_tree():
		return
	var sfx := from.get_tree().root.get_node_or_null("Sfx")
	if sfx:
		sfx.play(name, at, volume_db)


static func music(from: Node, name: String) -> void:
	if from == null or not from.is_inside_tree():
		return
	var sfx := from.get_tree().root.get_node_or_null("Sfx")
	if sfx:
		sfx.music(name)
