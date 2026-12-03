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


## A photo's type from its first bytes ("jpg", "png", "webp", or "" when it is none of them). An Android
## photo picker hands over a content:// address with no file name, so the name cannot say.
static func image_ext_from_bytes(head: PackedByteArray) -> String:
	if head.size() >= 3 and head[0] == 0xFF and head[1] == 0xD8 and head[2] == 0xFF:
		return "jpg"
	if head.size() >= 8 and head.slice(0, 8) == PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]):
		return "png"
	if head.size() >= 12 and head.slice(0, 4).get_string_from_ascii() == "RIFF" and head.slice(8, 12).get_string_from_ascii() == "WEBP":
		return "webp"
	return ""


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


# ------------------------------------------------------------------ opening and sharing

## The capsule opens by itself at dawn from this day on (once), or when the host opens it from the editor.
const UNLOCK_DAY := 5
const CHUNK := 60000
const REMOTE_DIR := "user://capsule_remote"


## True once the host has put something in the capsule (a letter or a photo).
static func has_content(data: Dictionary) -> bool:
	return str(data.get("letter", "")).strip_edges() != "" or not (data.get("photos", []) as Array).is_empty()


static func should_open(s: Dictionary) -> bool:
	return int(s.get("day", 0)) >= UNLOCK_DAY and not bool(s.get("capsule_opened", false))


## Everything in a capsule folder (capsule.json and its media) as one compressed blob, for sending to the
## partner's machine. Returns {"blob": PackedByteArray, "raw": int}.
static func pack(folder := "") -> Dictionary:
	var f := folder if folder != "" else dir
	var data := load_data(f)
	var files := {}
	var names: Array = data.photos + data.videos
	for v in data.videos:   # and each video's poster frame
		names.append(poster(str(v)))
	for name in names:
		var path := f + "/" + str(name)
		if FileAccess.file_exists(path):
			files[str(name)] = FileAccess.get_file_as_bytes(path)
	var raw := var_to_bytes({"json": JSON.stringify(data), "files": files})
	return {"blob": raw.compress(FileAccess.COMPRESSION_ZSTD), "raw": raw.size()}


## Write a packed capsule into `folder` (the partner's copy). Returns false if the blob is damaged.
static func unpack(blob: PackedByteArray, raw_size: int, folder: String) -> bool:
	var raw := blob.decompress(raw_size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != raw_size:
		return false
	var v = bytes_to_var(raw)
	if not (v is Dictionary) or not v.has("json"):
		return false
	DirAccess.make_dir_recursive_absolute(folder)
	var jf := FileAccess.open(folder + "/capsule.json", FileAccess.WRITE)
	if jf == null:
		return false
	jf.store_string(str(v.json))
	jf.close()
	for name in v.files:
		var ff := FileAccess.open(folder + "/" + str(name).get_file(), FileAccess.WRITE)
		if ff:
			ff.store_buffer(v.files[name])
	return true


## A packed capsule's fingerprint: the partner keeps the one it last unpacked, so a capsule it already has is
## not sent again (35 MB per join over a slow link).
static func blob_hash(blob: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(blob)
	return h.finish().hex_encode()


const COPY_MARK := ".capsule_hash"


## True when `folder` holds a complete unpacked copy of the capsule with this hash.
static func has_copy(folder: String, hash: String) -> bool:
	if hash == "" or not FileAccess.file_exists(folder + "/capsule.json"):
		return false
	return FileAccess.get_file_as_string(folder + "/" + COPY_MARK).strip_edges() == hash


## Record that `folder` holds the capsule with this hash (after a successful unpack).
static func mark_copy(folder: String, hash: String) -> void:
	var f := FileAccess.open(folder + "/" + COPY_MARK, FileAccess.WRITE)
	if f:
		f.store_string(hash)


const PARTIAL := "/.partial"        # a capsule coming in: the pieces so far, back to back
const PARTIAL_OF := "/.partial_of"  # which capsule they belong to ("hash:raw:count")


## The partner's capsule pieces already on disk from an earlier try (round 6: a rejoin, even after a restart,
## resumes instead of starting over): {"parts": the whole pieces, "file": PARTIAL open to append the rest}.
## Pieces of another capsule (`of` differs) are dropped and the file starts over. A last piece cut short by a
## crash is trimmed off, and the final piece is always asked again (it is shorter than `piece`).
static func resume_partial(folder: String, of: String, count: int, piece: int) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(folder)
	var parts := []
	var file: FileAccess = null
	if FileAccess.file_exists(folder + PARTIAL) and FileAccess.get_file_as_string(folder + PARTIAL_OF) == of:
		var bytes := FileAccess.get_file_as_bytes(folder + PARTIAL)
		var whole := mini(bytes.size() / piece, maxi(count - 1, 0))
		parts = chunks(bytes.slice(0, whole * piece), piece)
		file = FileAccess.open(folder + PARTIAL, FileAccess.READ_WRITE)
		if file:
			file.resize(whole * piece)
			file.seek_end()
	if file == null:
		parts = []
		var mark := FileAccess.open(folder + PARTIAL_OF, FileAccess.WRITE)
		if mark:
			mark.store_string(of)
			mark.close()
		file = FileAccess.open(folder + PARTIAL, FileAccess.WRITE)
	return {"parts": parts, "file": file}


## Split a blob into network-sized pieces.
static func chunks(blob: PackedByteArray, size := CHUNK) -> Array:
	var out := []
	var i := 0
	while i < blob.size():
		out.append(blob.slice(i, mini(i + size, blob.size())))
		i += size
	return out


# ------------------------------------------------------------------ the opening and the memory wall

## The opening scene (CapsuleScene), beat by beat: [name, seconds]. He walks up to the bench where she sits,
## sees something glint under it, kneels and pulls out a ribboned tin, sits beside her, unties the ribbon,
## lifts the lid (light pours out, the chapters flash by), and the camera falls into the light.
const OPENING := [["wide", 1.8], ["kneel", 1.7], ["rise", 1.5], ["ribbon", 1.4], ["lid", 1.6], ["push", 1.3]]
## How long the white-gold flash takes to clear once the memory wall shows.
const FLASH_OUT := 0.9


static func opening_length() -> float:
	var t := 0.0
	for b in OPENING:
		t += float(b[1])
	return t


## The beat at `t` seconds into the opening: [name, 0..1 through it]. Past the end: ["done", 1].
static func beat_at(t: float) -> Array:
	var at := 0.0
	for b in OPENING:
		if t < at + float(b[1]):
			return [str(b[0]), clampf((t - at) / float(b[1]), 0.0, 1.0)]
		at += float(b[1])
	return ["done", 1.0]


## When a beat starts (seconds into the opening).
static func beat_start(name: String) -> float:
	var at := 0.0
	for b in OPENING:
		if str(b[0]) == name:
			return at
		at += float(b[1])
	return at


## The stretch of the opening where blurred scenes from the chapters flash by (from the lid to the end).
static func flash_window() -> Vector2:
	return Vector2(beat_start("lid") + 0.3, opening_length() - 0.25)


## Where the memory wall hangs `n` cards (videos first, then photos): alternating left and right of the
## letter, two columns a side, rows from the top. Each slot is Vector3(x, y, scale) in the wall's space
## (the letter covers |x| < 1.8). More rows shrink the cards so everything fits.
static func wall_slots(n: int) -> Array:
	var out: Array = []
	var per_side := int(ceil(n / 2.0))
	var rows := maxi(1, int(ceil(per_side / 2.0)))
	var top := 3.7
	var bottom := 0.55
	var step := minf(1.25, (top - bottom) / maxf(1.0, float(rows - 1))) if rows > 1 else 0.0
	var s := clampf(step / 1.15, 0.42, 1.0) if rows > 1 else 1.0
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		var k := i / 2
		var row := k / 2
		var col := k % 2
		var x := side * (2.45 + col * 1.3 * maxf(s, 0.75))
		var y := top - row * step if rows > 1 else 2.4
		out.append(Vector3(x, y, s))
	return out


## The cards in wall order: every video, then every photo, as [kind, file].
static func wall_items(data: Dictionary) -> Array:
	var out: Array = []
	for v in data.get("videos", []):
		out.append(["video", str(v)])
	for p in data.get("photos", []):
		out.append(["photo", str(p)])
	return out


## A video's poster frame (written next to it when it is converted): video_001.ogv -> video_001.ogv.jpg.
static func poster(video: String) -> String:
	return video + ".jpg"


## Seconds as m:ss.
static func time_text(sec: float) -> String:
	var s := maxi(0, int(sec))
	return "%d:%02d" % [s / 60, s % 60]


## Step through a list of `n` with wrap-around (the viewer's previous / next).
static func step(i: int, d: int, n: int) -> int:
	return 0 if n <= 0 else posmod(i + d, n)
