class_name CapsuleRules
extends RefCounted
## The memory capsule for chapter 5 ("Happy Monthsarry"): a letter plus the couple's own photos and
## videos, set up by the host before playing (secret key, CapsuleEditor). Stored in user://capsule:
## capsule.json and the copied media files. Pure helpers here (tested); file IO takes a folder so tests
## can use a temporary one.

const DIR := "user://capsule"
## The folder in use (tests and --capsule-sample point it elsewhere so the real capsule is never touched).
static var dir := DIR
const MAX_PHOTOS := 48
const MAX_VIDEOS := 8
const IMAGE_EXT := ["png", "jpg", "jpeg", "webp"]
const VIDEO_EXT := ["ogv", "mp4", "mov", "webm", "mkv", "avi"]

## Letter starters the host can pick and then rewrite in their own words. {to}, {from}, {months} fill in.
const TEMPLATES := {
	"Monthsarry": "Dear {to},\n\nHappy {months}th monthsarry! I built this little world for us, and this is my favorite part of it.\n\n\n\nLove,\n{from}",
	"Thank you": "To {to},\n\nThank you for every ordinary day you made special. Thank you for staying, for laughing at my jokes, for choosing us.\n\n\n\nYours,\n{from}",
	"Remember when": "{to},\n\nRemember when...\n\n\n\nI still smile every time I think about it.\n\n{from}",
	"A promise": "My {to},\n\nI promise to keep showing up: on good days, on hard days, on every night in between.\n\n\n\nAlways,\n{from}",
	"Short and sweet": "{to}, you are my favorite person. Happy monthsarry!\n\n{from}",
}


static func blank() -> Dictionary:
	return {"title": "Happy Monthsarry!", "to": "", "from": "", "months": 1, "letter": "", "photos": [], "videos": [],
		"date": "2026-12-09"}


static func ext(path: String) -> String:
	return path.get_extension().to_lower()


static func is_image(path: String) -> bool:
	return ext(path) in IMAGE_EXT


static func is_video(path: String) -> bool:
	return ext(path) in VIDEO_EXT


## Godot plays Ogg Theora (.ogv) videos; anything else must be converted first.
static func needs_convert(path: String) -> bool:
	return is_video(path) and ext(path) != "ogv"


## A template with the capsule's names and month count filled in.
static func fill(template: String, data: Dictionary) -> String:
	return template.replace("{to}", str(data.get("to", "")) if str(data.get("to", "")) != "" else "my love") \
		.replace("{from}", str(data.get("from", "")) if str(data.get("from", "")) != "" else "me") \
		.replace("{months}", str(int(data.get("months", 1))))


## Add a media file (already copied into the capsule folder) by its file name. Returns "ok", "full",
## "dupe" or "type".
static func add_media(data: Dictionary, file_name: String) -> String:
	var key := "photos" if is_image(file_name) else ("videos" if is_video(file_name) else "")
	if key == "":
		return "type"
	var list: Array = data[key]
	if list.has(file_name):
		return "dupe"
	if list.size() >= (MAX_PHOTOS if key == "photos" else MAX_VIDEOS):
		return "full"
	list.append(file_name)
	return "ok"


static func remove_media(data: Dictionary, file_name: String) -> void:
	data.photos.erase(file_name)
	data.videos.erase(file_name)


## A free file name in the capsule for a source file: photo_007.jpg, video_002.ogv ...
static func next_name(data: Dictionary, src: String, as_ext := "") -> String:
	var e := as_ext if as_ext != "" else ext(src)
	var kind := "photo" if is_image(src) else "video"
	var used: Array = data.photos + data.videos
	var n := 1
	while used.has("%s_%03d.%s" % [kind, n, e]):
		n += 1
	return "%s_%03d.%s" % [kind, n, e]


static func save(data: Dictionary, folder := "") -> bool:
	var d := folder if folder != "" else dir
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open(d + "/capsule.json", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	return true


static func load_data(folder := "") -> Dictionary:
	var f := folder if folder != "" else dir
	var d := blank()
	if not FileAccess.file_exists(f + "/capsule.json"):
		return d
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(f + "/capsule.json"))
	if parsed is Dictionary:
		for k in parsed:
			d[k] = parsed[k]
	return d


## A small pixel-art version of a photo: scaled down to `width` px wide (nearest), for the capsule look.
static func pixelate(img: Image, width := 96) -> Image:
	var out := img.duplicate() as Image
	var h := maxi(1, int(round(float(img.get_height()) * width / maxf(1.0, img.get_width()))))
	out.resize(width, h, Image.INTERPOLATE_BILINEAR)
	return out
