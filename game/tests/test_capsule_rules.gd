extends TestCase


func test_templates_fill_names_and_months() -> void:
	var d := CapsuleRules.blank()
	d.to = "Mahal"
	d.from = "Bau"
	d.months = 7
	var t := CapsuleRules.fill(CapsuleRules.TEMPLATES["Monthsarry"], d)
	assert_true(t.contains("Dear Mahal") and t.contains("7th monthsarry") and t.contains("Bau"))
	assert_true(CapsuleRules.fill("{to}/{from}", CapsuleRules.blank()) == "my love/me", "blank names have soft defaults")


func test_media_sorting_limits_and_names() -> void:
	var d := CapsuleRules.blank()
	assert_eq(CapsuleRules.add_media(d, "photo_001.jpg"), "ok")
	assert_eq(CapsuleRules.add_media(d, "photo_001.jpg"), "dupe")
	assert_eq(CapsuleRules.add_media(d, "video_001.ogv"), "ok")
	assert_eq(CapsuleRules.add_media(d, "notes.txt"), "type")
	assert_eq(d.photos.size(), 1)
	assert_eq(d.videos.size(), 1)
	assert_eq(CapsuleRules.next_name(d, "C:/x/IMG_1.JPG"), "photo_002.jpg")
	assert_eq(CapsuleRules.next_name(d, "C:/x/clip.mp4", "ogv"), "video_002.ogv")
	assert_true(CapsuleRules.needs_convert("clip.mp4") and not CapsuleRules.needs_convert("clip.ogv"))
	for i in CapsuleRules.MAX_PHOTOS:
		CapsuleRules.add_media(d, "p%d.png" % i)
	assert_eq(CapsuleRules.add_media(d, "one_more.png"), "full")
	CapsuleRules.remove_media(d, "photo_001.jpg")
	assert_true(not d.photos.has("photo_001.jpg"))


func test_save_and_load_round_trip() -> void:
	var dir := "user://test_capsule_tmp"
	var d := CapsuleRules.blank()
	d.letter = "Hello\nsecond line"
	d.months = 12
	CapsuleRules.add_media(d, "photo_001.png")
	assert_true(CapsuleRules.save(d, dir))
	var back := CapsuleRules.load_data(dir)
	assert_eq(back.letter, "Hello\nsecond line")
	assert_eq(int(back.months), 12)
	assert_eq(back.photos, ["photo_001.png"])
	DirAccess.remove_absolute(dir + "/capsule.json")
	DirAccess.remove_absolute(dir)


func test_pixelate_keeps_aspect() -> void:
	var img := Image.create(400, 300, false, Image.FORMAT_RGB8)
	var px := CapsuleRules.pixelate(img, 80)
	assert_eq(px.get_width(), 80)
	assert_eq(px.get_height(), 60)


func test_opens_once_from_day_five() -> void:
	assert_true(not CapsuleRules.should_open({"day": 4}))
	assert_true(CapsuleRules.should_open({"day": 5}))
	assert_true(not CapsuleRules.should_open({"day": 9, "capsule_opened": true}))


func test_pack_chunk_unpack_round_trip() -> void:
	var src := "user://test_capsule_src"
	var dst := "user://test_capsule_dst"
	var d := CapsuleRules.blank()
	d.letter = "Para sa'yo"
	var img := Image.create(32, 24, false, Image.FORMAT_RGB8)
	img.fill(Color("ff7aa8"))
	DirAccess.make_dir_recursive_absolute(src)
	img.save_png(src + "/photo_001.png")
	CapsuleRules.add_media(d, "photo_001.png")
	CapsuleRules.save(d, src)
	var p := CapsuleRules.pack(src)
	var parts := CapsuleRules.chunks(p.blob, 100)
	var joined := PackedByteArray()
	for c in parts:
		joined.append_array(c)
	assert_eq(joined, p.blob, "chunks join back")
	assert_true(CapsuleRules.unpack(joined, int(p.raw), dst))
	var back := CapsuleRules.load_data(dst)
	assert_eq(back.letter, "Para sa'yo")
	assert_true(FileAccess.file_exists(dst + "/photo_001.png"), "photo arrived")
	assert_true(not CapsuleRules.unpack(PackedByteArray([1, 2, 3]), 50, dst), "damaged blob refused")
	for f in [src + "/photo_001.png", src + "/capsule.json", dst + "/photo_001.png", dst + "/capsule.json"]:
		DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(src)
	DirAccess.remove_absolute(dst)


func test_a_picked_photo_is_known_by_its_first_bytes() -> void:
	assert_eq(CapsuleRules.image_ext_from_bytes(PackedByteArray([0xFF, 0xD8, 0xFF, 0xE0, 0, 0])), "jpg")
	assert_eq(CapsuleRules.image_ext_from_bytes(PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0])), "png")
	var webp := "RIFF".to_ascii_buffer() + PackedByteArray([1, 2, 3, 4]) + "WEBP".to_ascii_buffer()
	assert_eq(CapsuleRules.image_ext_from_bytes(webp), "webp")
	assert_eq(CapsuleRules.image_ext_from_bytes("hello world!".to_ascii_buffer()), "", "not a photo")
	assert_eq(CapsuleRules.image_ext_from_bytes(PackedByteArray()), "", "an empty read (a file that could not open)")
