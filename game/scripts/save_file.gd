class_name SaveFile
extends RefCounted
## The save on disk. A crash or a power cut must never cost the couple their town:
## - written to PATH.tmp first, the last good save is kept as PATH.bak, then the new one takes its place;
## - read back with a check; a damaged save falls back to the .bak and is kept as PATH.broken, never overwritten;
## - a new game started over an existing one keeps the old town as PATH.old.

const VERSION := 1
## What every save must hold, with its type; a file without these is not a save.
const MUST := {"day": TYPE_INT, "phase": TYPE_STRING, "money": TYPE_INT, "shelf": TYPE_DICTIONARY, "bodega": TYPE_DICTIONARY,
	"log": TYPE_DICTIONARY}


## Write `s` safely. False (with the old save untouched) when the disk refuses.
static func write(path: String, s: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	s["save_v"] = VERSION
	var ok := f.store_var(s)
	f.close()
	if not ok or _parse(tmp).is_empty():   # read back: a full disk can leave a short file without an error
		return false
	if not _parse(path).is_empty():        # only a good save becomes the backup
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


## The save at `path`, else its backup, else {}. A file that cannot be read is set aside as .broken.
static func read(path: String) -> Dictionary:
	var s := _parse(path)
	if not s.is_empty():
		return s
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".broken")
		push_warning("SAVE %s could not be read: trying its backup" % path.get_file())
	return _parse(path + ".bak")


static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


## A new game is about to be written over this one: keep the old town, unless the one kept already got further
## (pressing New game twice must not replace a month with a first morning).
static func set_aside(path: String) -> void:
	var now := read(path)
	if int(now.get("day", 0)) >= maxi(2, int(_parse(path + ".old").get("day", 0))):
		var f := FileAccess.open(path + ".old", FileAccess.WRITE)
		if f:
			f.store_var(now)


static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 12:
		return {}
	var n := f.get_32()   # store_var's own length: a file cut short says more than it has
	if n > f.get_length() - 4:
		return {}
	f.seek(0)
	var v: Variant = f.get_var()   # plain data only: objects are refused by default
	if not v is Dictionary:
		return {}
	for k in MUST:
		if typeof((v as Dictionary).get(k)) != MUST[k]:
			return {}
	if int((v as Dictionary).get("save_v", 0)) > VERSION:
		return {}
	return v
