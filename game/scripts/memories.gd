extends Node
## Memory moments registry. Intended as the future `Memories` autoload.
## Data: res://data/memories.json. Voice and photo files are optional and
## resolved by file name, so the user can drop in recordings and photos
## without touching code.

signal memory_unlocked(id: String)

const DEFAULT_DATA := "res://data/memories.json"
const VOICE_BASE := "res://voice"
const PHOTO_BASE := "res://photos"
const PHOTO_EXTS := ["png", "jpg", "jpeg", "webp"]

var entries: Array[Dictionary] = []
var unlocked: Array[String] = []


## Loads entries from a JSON array file. Returns the number of entries loaded
## (0 on error).
func load_file(path := DEFAULT_DATA) -> int:
	entries.clear()
	if not FileAccess.file_exists(path):
		push_warning("Memories: file not found %s" % path)
		return 0
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Array:
		push_warning("Memories: expected a JSON array in %s" % path)
		return 0
	for item in data:
		if item is Dictionary and item.has("id"):
			entries.append(item)
	return entries.size()


func get_by_id(id: String) -> Dictionary:
	for e in entries:
		if e.get("id", "") == id:
			return e
	return {}


## First entry whose `trigger` matches, or {} if none.
func get_by_trigger(trigger: String) -> Dictionary:
	for e in entries:
		if e.get("trigger", "") == trigger:
			return e
	return {}


## Voice file for a memory. Order: <base>/<id>.ogg, <base>/<id>.wav,
## <base>/placeholder/<id>.wav. Returns "" if none exist.
func voice_path(id: String, base := VOICE_BASE) -> String:
	for p in [
		"%s/%s.ogg" % [base, id],
		"%s/%s.wav" % [base, id],
		"%s/placeholder/%s.wav" % [base, id],
	]:
		if _exists(p):
			return p
	return ""


## Photo for a memory entry. Uses the entry's `photo` field if set and present,
## otherwise <base>/<id>.png (or .jpg/.jpeg/.webp). Returns "" if none exist.
func photo_path(entry: Dictionary, base := PHOTO_BASE) -> String:
	var explicit: String = entry.get("photo", "")
	if explicit != "":
		var p := explicit if explicit.contains("://") else "%s/%s" % [base, explicit]
		if _exists(p):
			return p
	var id: String = entry.get("id", "")
	if id == "":
		return ""
	for ext in PHOTO_EXTS:
		var p := "%s/%s.%s" % [base, id, ext]
		if _exists(p):
			return p
	return ""


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


## Marks a memory as unlocked. True only the first time for a given id.
func unlock(id: String) -> bool:
	if id == "" or unlocked.has(id):
		return false
	unlocked.append(id)
	memory_unlocked.emit(id)
	return true


func _exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)
