extends TestCase


func test_credits_carry_every_license() -> void:
	var t := Credits.text()
	assert_true(t.contains("Godot Engine"), "engine credit")
	assert_true(t.contains("Permission is hereby granted"), "the engine's MIT text itself")
	for name in ["Fredoka", "Nunito"]:
		assert_true(t.contains(name), name + " credited")
	assert_true(t.contains("SIL OPEN FONT LICENSE"), "the font license text itself")
	assert_true(t.contains("by him for her"))
	for name in ["Gökay Aydoğan", "David Hoskins"]:
		assert_true(t.contains(name), name + " credited (MIT shader code)")
	for m in Credits.MUSIC:
		assert_true(t.contains(str(m[1])) and t.contains(str(m[2])), "music credited: " + str(m[1]))
