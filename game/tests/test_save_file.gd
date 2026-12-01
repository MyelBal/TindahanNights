extends TestCase
## SaveFile: written whole or not at all, the last good one kept, damage never overwritten.

const P := "user://test_save_file.dat"


func _clean() -> void:
	for e in ["", ".tmp", ".bak", ".broken", ".old"]:
		if FileAccess.file_exists(P + e):
			DirAccess.remove_absolute(P + e)


func _game(day: int) -> Dictionary:
	var s := StoreRules.new_game()
	s.day = day
	return s


func _bytes(b: PackedByteArray) -> void:
	var f := FileAccess.open(P, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func test_round_trip_keeps_types_and_the_last_save() -> void:
	_clean()
	assert_true(SaveFile.write(P, _game(3)))
	assert_true(SaveFile.write(P, _game(4)))
	var s := SaveFile.read(P)
	assert_eq(s.day, 4)
	assert_true(s.money is int and s.clock is float)
	assert_eq(SaveFile._parse(P + ".bak").day, 3)
	assert_true(not FileAccess.file_exists(P + ".tmp"))
	_clean()


func test_damage_falls_back_to_the_backup_and_is_kept() -> void:
	_clean()
	SaveFile.write(P, _game(6))
	SaveFile.write(P, _game(7))
	var good := FileAccess.get_file_as_bytes(P)
	for cut in [0, 1, 4, 11, 40, good.size() / 2, good.size() - 1]:
		_bytes(good.slice(0, cut))
		assert_eq(SaveFile.read(P).get("day", 0), 6, "cut at %d of %d" % [cut, good.size()])
	var junk := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 3000:
		junk.append(rng.randi() % 256)
	_bytes(junk)
	assert_eq(SaveFile.read(P).get("day", 0), 6, "garbage")
	assert_eq(FileAccess.get_file_as_bytes(P + ".broken"), junk, "what was there is kept")
	assert_true(SaveFile.write(P, _game(8)))
	assert_eq(SaveFile._parse(P + ".bak").day, 6, "a damaged save never becomes the backup")
	assert_eq(SaveFile.read(P).day, 8)
	_clean()


func test_crash_between_the_two_renames() -> void:
	_clean()
	SaveFile.write(P, _game(2))
	DirAccess.rename_absolute(P, P + ".bak")   # and then the power went out
	assert_true(SaveFile.exists(P))
	assert_eq(SaveFile.read(P).day, 2)
	_clean()


func test_not_a_save() -> void:
	_clean()
	for v in [5, "hello", [], {}, {"day": "3"}, {"day": 3, "phase": "day", "money": 1.5}]:
		var f := FileAccess.open(P, FileAccess.WRITE)
		f.store_var(v)
		f.close()
		assert_eq(SaveFile.read(P), {}, str(v))
	var later := _game(1)
	SaveFile.write(P, later)
	var f := FileAccess.open(P, FileAccess.WRITE)
	later["save_v"] = SaveFile.VERSION + 1
	f.store_var(later)
	f.close()
	assert_eq(SaveFile._parse(P), {}, "from a newer game")
	_clean()


func test_a_new_game_keeps_the_old_town() -> void:
	_clean()
	SaveFile.write(P, _game(21))
	SaveFile.set_aside(P)
	SaveFile.write(P, _game(1))
	SaveFile.write(P, _game(2))
	assert_eq(SaveFile._parse(P + ".old").day, 21)
	SaveFile.set_aside(P)
	assert_eq(SaveFile._parse(P + ".old").day, 21, "a second New game keeps the further town")
	_clean()
