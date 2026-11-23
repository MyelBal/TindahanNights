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
