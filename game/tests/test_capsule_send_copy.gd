extends TestCase
## CapsuleSendCopy (the small copy of the capsule sent to the partner) and the partner's resume from disk
## (round 6: the 35 MB capsule never finished over the relay).

const SRC := "user://test_send_src"


func _wipe(folder: String) -> void:
	var d := DirAccess.open(folder)
	if d:
		d.include_hidden = true   # .source, .partial
		for f in d.get_files():
			DirAccess.remove_absolute(folder + "/" + f)
		DirAccess.remove_absolute(folder)


func _capsule_with_a_big_photo() -> void:
	_wipe(SRC)
	_wipe(CapsuleSendCopy.folder_for(SRC))
	DirAccess.make_dir_recursive_absolute(SRC)
	var img := Image.create(2400, 1600, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.4, 0.5, 1.0))
	img.save_png(SRC + "/photo_001.png")
	var d := CapsuleRules.blank()
	d.photos = ["photo_001.png"]
	d.letter = "hi"
	CapsuleRules.save(d, SRC)


func _build() -> CapsuleSendCopy:
	var c := CapsuleSendCopy.new(SRC)
	c.start()
	var t := Time.get_ticks_msec()
	while not c.done() and Time.get_ticks_msec() - t < 10000:
		OS.delay_msec(10)
	return c


func test_names_and_bitrate() -> void:
	assert_eq(CapsuleSendCopy.photo_name("photo_001.png"), "photo_001_png.jpg")
	assert_eq(CapsuleSendCopy.photo_name("photo_001.JPG"), "photo_001_jpg.jpg", "photo_001.png and .jpg stay apart")
	# The user's capsule: 105 s of video in what is left of the budget after the photos. At 250 kbit/s (the old
	# 5 MB copy) the videos glitched on the partner's phone.
	var k := CapsuleSendCopy.video_kbit(CapsuleSendCopy.BUDGET - 2_500_000, 105.0)
	assert_true(k >= 1200 and k <= 2000, "%d kbit/s" % k)
	assert_eq(CapsuleSendCopy.video_kbit(100, 600.0), CapsuleSendCopy.VIDEO_KBIT_MIN, "never below watchable")
	assert_eq(CapsuleSendCopy.video_kbit(5_000_000, 0.0), CapsuleSendCopy.VIDEO_KBIT_MAX)


func test_the_copy_is_small_and_the_capsule_untouched() -> void:
	_capsule_with_a_big_photo()
	var before := FileAccess.get_file_as_bytes(SRC + "/photo_001.png")
	var c := _build()
	assert_true(bool(c.result.get("ok", false)), str(c.result))
	var dst := CapsuleSendCopy.folder_for(SRC)
	assert_eq(c.folder(), dst)
	var copy := CapsuleRules.load_data(dst)
	assert_eq(copy.photos, ["photo_001_png.jpg"])
	assert_eq(copy.letter, "hi")
	var img := Image.load_from_file(ProjectSettings.globalize_path(dst + "/photo_001_png.jpg"))
	assert_eq(maxi(img.get_width(), img.get_height()), CapsuleSendCopy.PHOTO_MAX_SIDE)
	assert_eq(FileAccess.get_file_as_bytes(SRC + "/photo_001.png"), before, "the host's own photo is not changed")
	assert_true(CapsuleSendCopy.is_current(SRC))
	_wipe(dst)
	_wipe(SRC)


func test_a_changed_capsule_is_built_again_and_an_unchanged_one_is_not() -> void:
	_capsule_with_a_big_photo()
	_build()
	var again := _build()
	assert_eq(again.result.get("note", ""), "current", "nothing changed: reused")
	var d := CapsuleRules.load_data(SRC)
	d.letter = "a new letter"
	CapsuleRules.save(d, SRC)
	assert_true(not CapsuleSendCopy.is_current(SRC), "the letter changed")
	_build()
	assert_eq(CapsuleRules.load_data(CapsuleSendCopy.folder_for(SRC)).letter, "a new letter")
	_wipe(CapsuleSendCopy.folder_for(SRC))
	_wipe(SRC)


func test_a_partner_resumes_from_the_pieces_on_disk() -> void:
	var dir := "user://test_partial"
	_wipe(dir)
	var piece := CapsuleStream.PIECE
	var r := CapsuleRules.resume_partial(dir, "abc:9000:3", 3, piece)
	assert_eq(r.parts, [], "nothing on disk yet")
	var full := PackedByteArray()
	full.resize(piece * 2 + 100)
	full.fill(7)
	(r.file as FileAccess).store_buffer(full)   # two whole pieces and part of the last, as a crash leaves it
	(r.file as FileAccess).close()
	r = CapsuleRules.resume_partial(dir, "abc:9000:3", 3, piece)
	assert_eq(r.parts.size(), 2, "the whole pieces come back; the cut one is asked again")
	(r.file as FileAccess).close()
	assert_eq(FileAccess.get_size(dir + CapsuleRules.PARTIAL), piece * 2, "the cut piece is trimmed off")
	r = CapsuleRules.resume_partial(dir, "other:9000:3", 3, piece)
	assert_eq(r.parts, [], "another capsule starts over")
	(r.file as FileAccess).close()
	_wipe(dir)


## A transparent PNG goes to the partner on white, never with the hidden colors of its transparent pixels.
func test_a_transparent_photo_goes_on_white() -> void:
	var img := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))   # what a transparent pixel often holds: black
	img.set_pixel(0, 0, Color(1, 0, 0, 1))
	var out := CapsuleSendCopy.on_white(img)
	assert_eq(out.get_format(), Image.FORMAT_RGB8)
	assert_true(out.get_pixel(3, 1).is_equal_approx(Color.WHITE), "transparent -> white, not black")
	assert_true(out.get_pixel(0, 0).is_equal_approx(Color(1, 0, 0)), "opaque kept")


## A copy built by the old rules (before COPY_VERSION: the 5 MB copy) is built again, not reused.
func test_a_copy_made_by_the_old_rules_is_built_again() -> void:
	_capsule_with_a_big_photo()
	_build()
	assert_true(CapsuleSendCopy.is_current(SRC))
	var p := SRC + "/photo_001.png"
	var old := "\n".join(PackedStringArray([FileAccess.get_file_as_string(SRC + "/capsule.json"),
		"photo_001.png:%d:%d" % [FileAccess.get_size(p), FileAccess.get_modified_time(p)]])).sha256_text()
	var f := FileAccess.open(CapsuleSendCopy.folder_for(SRC) + "/" + CapsuleSendCopy.STAMP, FileAccess.WRITE)
	f.store_string(old)   # the stamp the old rules wrote
	f.close()
	assert_true(not CapsuleSendCopy.is_current(SRC), "an old copy is not current")
	_wipe(CapsuleSendCopy.folder_for(SRC))
	_wipe(SRC)
