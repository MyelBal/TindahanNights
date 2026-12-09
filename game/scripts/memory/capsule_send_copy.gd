class_name CapsuleSendCopy
extends RefCounted
## The copy of the memory capsule that goes to the partner: the same letter, photos and videos, made small
## enough for a relay. User test 2026-11-27 round 6: the 35 MB capsule (two phone videos at full quality) took
## the whole session over the Tailscale relay and never finished. The copy fits BUDGET (5 MB): photos become
## JPEGs at most PHOTO_MAX_SIDE px, videos Theora at most VIDEO_MAX_SIDE px at a bitrate that fits what is left.
## The host's own capsule is never touched; the copy lives next to it (`<folder>_send`) and is rebuilt only when
## the capsule changes (STAMP). Built in a worker thread: ffmpeg takes seconds per video, the game keeps running.
## Without ffmpeg the videos go as they are (bigger, slower, still correct).
## User test 2026-12-09 (the Monthsary on the partner's phone): at 5 MB the photos looked damaged and the videos
## glitched (Theora at 250 kbit/s smears every movement). The copy is now near the host's own quality: 24 MB,
## about 1.5 Mbit/s for the user's 105 s of video, which the stream (at most 256 KB/s) sends in under two
## minutes on one Wi-Fi and in about ten over a slow relay, long before the 9th.

const BUDGET := 24 * 1024 * 1024
const PHOTO_MAX_SIDE := 1920
const PHOTO_QUALITY := 0.92
const VIDEO_MAX_SIDE := 960   # the host's own videos are at most 960 wide (CapsuleEditor)
const VIDEO_FPS := 24
const AUDIO_KBIT := 48        # libvorbis, mono, -q:a 0: about this
const VIDEO_KBIT_MIN := 700   # below this Theora smears movement at this size: rather over the budget than glitching
const VIDEO_KBIT_MAX := 2500
const STAMP := ".source"
## Part of the stamp: a copy made by an older version of these rules is built again (a 5 MB copy is not reused).
const COPY_VERSION := 2

var _src := ""
var _dst := ""
var _task := -1
## After the build: {"ok": bool, "bytes": int (the copy's media), "note": String}.
var result := {}


static func folder_for(src: String) -> String:
	return src + "_send"


## The copy's name for a source photo: a JPEG, keeping the source's extension in the name so photo_001.png and
## photo_001.jpg stay two files ("photo_001.png" -> "photo_001_png.jpg").
static func photo_name(name: String) -> String:
	return "%s_%s.jpg" % [name.get_basename(), name.get_extension().to_lower()]


## Video kbit/s so `seconds` of video, with its audio, fit `bytes` (10% kept for the container and the encoder
## overshooting), between VIDEO_KBIT_MIN and VIDEO_KBIT_MAX.
static func video_kbit(bytes: int, seconds: float) -> int:
	if seconds <= 0.0:
		return VIDEO_KBIT_MAX
	var k := int(bytes * 8.0 * 0.9 / seconds / 1000.0) - AUDIO_KBIT
	return clampi(k, VIDEO_KBIT_MIN, VIDEO_KBIT_MAX)


## The capsule's fingerprint: capsule.json's text and each media file's size and modified time. The copy is
## rebuilt when it changes.
static func source_stamp(src: String) -> String:
	var json := FileAccess.get_file_as_string(src + "/capsule.json")
	var data := CapsuleRules.load_data(src)
	var parts: PackedStringArray = ["copy %d" % COPY_VERSION, json]
	for name in data.photos + data.videos:
		var p := src + "/" + str(name)
		parts.append("%s:%d:%d" % [name, FileAccess.get_size(p) if FileAccess.file_exists(p) else -1,
			FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else -1])
	return "\n".join(parts).sha256_text()


## ffmpeg's path: on PATH, or where winget installs it (Gyan.FFmpeg); "" when it is not installed.
static func ffmpeg() -> String:
	var out := []
	if OS.execute("where", ["ffmpeg"], out) == 0 and out.size() > 0:
		return str(out[0]).split("\n")[0].strip_edges()
	var winget := OS.get_environment("LOCALAPPDATA") + "/Microsoft/WinGet/Packages"
	var d := DirAccess.open(winget)
	if d:
		for sub in d.get_directories():
			if sub.begins_with("Gyan.FFmpeg"):
				var inner := DirAccess.open(winget + "/" + sub)
				for build in inner.get_directories():
					var exe := "%s/%s/%s/bin/ffmpeg.exe" % [winget, sub, build]
					if FileAccess.file_exists(exe):
						return exe
	return ""


## `img` flattened onto white, as RGB8. Dropping the alpha alone shows whatever color the transparent pixels hold
## (often black or noise): a damaged-looking photo.
static func on_white(img: Image) -> Image:
	var src := img.duplicate() as Image
	src.convert(Image.FORMAT_RGBA8)
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color.WHITE)
	out.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	out.convert(Image.FORMAT_RGB8)
	return out


## Whether `src`'s copy is built and up to date.
static func is_current(src: String) -> bool:
	var stamp := folder_for(src) + "/" + STAMP
	return FileAccess.file_exists(stamp) and FileAccess.get_file_as_string(stamp) == source_stamp(src)


func _init(src: String) -> void:
	_src = src
	_dst = folder_for(src)


## Start building (nothing to do when the copy is current). Poll done().
func start() -> void:
	if _task >= 0:
		return
	if is_current(_src):
		result = {"ok": true, "bytes": -1, "note": "current"}
		return
	_task = WorkerThreadPool.add_task(_build, false, "capsule send copy")


func done() -> bool:
	if _task < 0:
		return not result.is_empty()
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	return true


## The folder to pack and send: the copy when it was built, else the capsule itself.
func folder() -> String:
	return _dst if bool(result.get("ok", false)) else _src


# Runs in a worker thread: only files and processes, no scene tree.
func _build() -> void:
	DirAccess.make_dir_recursive_absolute(_dst)
	DirAccess.remove_absolute(_dst + "/" + STAMP)   # a half-built copy is never "current"
	var stamp := source_stamp(_src)
	var data := CapsuleRules.load_data(_src)
	var out := data.duplicate(true)
	var bytes := 0
	out.photos = []
	for name in data.photos:
		var img := Image.load_from_file(ProjectSettings.globalize_path(_src + "/" + str(name)))
		if img == null or img.is_empty():
			continue
		var side := maxi(img.get_width(), img.get_height())
		if side > PHOTO_MAX_SIDE:
			var k := float(PHOTO_MAX_SIDE) / side
			img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_LANCZOS)
		if img.detect_alpha() != Image.ALPHA_NONE:
			img = on_white(img)   # JPEG has no transparency
		var jpg := img.save_jpg_to_buffer(PHOTO_QUALITY)
		var to := photo_name(str(name))
		var f := FileAccess.open(_dst + "/" + to, FileAccess.WRITE)
		if f:
			f.store_buffer(jpg)
			f.close()
			out.photos.append(to)
			bytes += jpg.size()
	for v in data.videos:   # the posters are small already (480 px): copied as they are
		var poster := CapsuleRules.poster(str(v))
		if FileAccess.file_exists(_src + "/" + poster):
			var pb := FileAccess.get_file_as_bytes(_src + "/" + poster)
			var pf := FileAccess.open(_dst + "/" + poster, FileAccess.WRITE)
			if pf:
				pf.store_buffer(pb)
				bytes += pb.size()
	var note := _videos(data.videos, BUDGET - bytes)
	for v in data.videos:
		bytes += FileAccess.get_size(_dst + "/" + str(v)) if FileAccess.file_exists(_dst + "/" + str(v)) else 0
	var jf := FileAccess.open(_dst + "/capsule.json", FileAccess.WRITE)
	if jf == null:
		result = {"ok": false, "bytes": 0, "note": "cannot write %s" % _dst}
		return
	jf.store_string(JSON.stringify(out, "  "))
	jf.close()
	var sf := FileAccess.open(_dst + "/" + STAMP, FileAccess.WRITE)
	sf.store_string(stamp)
	sf.close()
	result = {"ok": true, "bytes": bytes, "note": note}


## Re-encode the videos into the copy to fit `budget` bytes together; without ffmpeg, copy them as they are.
func _videos(videos: Array, budget: int) -> String:
	if videos.is_empty():
		return "no videos"
	var ff := ffmpeg()
	var probe := ff.get_base_dir().path_join("ffprobe.exe") if ff.get_base_dir() != "" else "ffprobe"
	var seconds := 0.0
	var lengths := {}
	if ff != "":
		for v in videos:
			var o := []
			OS.execute(probe, ["-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0",
				ProjectSettings.globalize_path(_src + "/" + str(v))], o)
			lengths[v] = maxf(0.0, float(str(o[0]).strip_edges())) if o.size() > 0 else 0.0
			seconds += lengths[v]
	if ff == "" or seconds <= 0.0:
		for v in videos:
			var b := FileAccess.get_file_as_bytes(_src + "/" + str(v))
			var f := FileAccess.open(_dst + "/" + str(v), FileAccess.WRITE)
			if f:
				f.store_buffer(b)
		return "no ffmpeg: videos as they are"
	var kbit := video_kbit(budget, seconds)
	var side := VIDEO_MAX_SIDE
	var scale := "scale='if(gt(iw,ih),min(%d,iw),-2)':'if(gt(iw,ih),-2,min(%d,ih))'" % [side, side]
	for v in videos:
		OS.execute(ff, ["-v", "error", "-y", "-i", ProjectSettings.globalize_path(_src + "/" + str(v)), "-vf", scale,
			"-r", str(VIDEO_FPS), "-c:v", "libtheora", "-b:v", "%dk" % kbit, "-c:a", "libvorbis", "-ac", "1", "-q:a", "0",
			"-fflags", "+bitexact", ProjectSettings.globalize_path(_dst + "/" + str(v))])
	return "%.0f s of video at %d kbit/s" % [seconds, kbit]
