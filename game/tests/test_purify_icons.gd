extends TestCase
## The purify and status icons are drawn in code: a disc with a rim, and a glyph only for the kinds known.


func test_each_icon_has_its_glyph_and_an_unknown_one_none() -> void:
	var c := PurifyIcons.SIZE / 2
	for k in ["star", "bell", "blight"]:
		var img := PurifyIcons.draw(k)
		assert_eq(img.get_pixel(c, c + 4), PurifyIcons.GLYPH[k], "%s glyph at the middle" % k)
		assert_eq(img.get_pixel(c, 2), PurifyIcons.RIM[k], "%s rim at the top" % k)
		assert_eq(img.get_pixel(0, 0).a, 0.0, "%s corner clear" % k)
	var stun := PurifyIcons.draw("stun")
	var glyph := 0
	for y in PurifyIcons.SIZE:
		for x in PurifyIcons.SIZE:
			if stun.get_pixel(x, y) == PurifyIcons.GLYPH.stun:
				glyph += 1
	assert_true(glyph > 60, "the chain links are drawn: %d px" % glyph)
	var bare := PurifyIcons.draw("nope")
	assert_true(bare.get_pixel(c, c).a > 0.5 and bare.get_pixel(c, c) != Color.WHITE, "unknown: the disc, no glyph")
