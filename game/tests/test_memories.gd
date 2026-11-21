extends TestCase

const MemoriesScript := preload("res://scripts/memories.gd")
const DialogScript := preload("res://scripts/memory_dialog.gd")
const TMP := "user://test_memories_voice"


func _make() -> Node:
	var m: Node = MemoriesScript.new()
	m.load_file()
	return m


func _touch(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("x")
	f.close()


func _clean() -> void:
	for p in [TMP + "/m.ogg", TMP + "/m.wav", TMP + "/placeholder/m.wav"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(TMP + "/placeholder")
	DirAccess.remove_absolute(TMP)


func test_load_count() -> void:
	var m := _make()
	assert_eq(m.entries.size(), 8)
	assert_eq(m.load_file(), 8)
	m.free()


func test_lookup_by_trigger() -> void:
	var m := _make()
	var e: Dictionary = m.get_by_trigger("finale")
	assert_eq(e.get("id"), "memory_08")
	assert_eq(e.get("speaker"), "Him")
	assert_true(String(e.get("text", "")).split(" ").size() < 25, "text under 25 words")
	assert_eq(m.get_by_trigger("store_counter").get("id"), "memory_01")
	m.free()


func test_missing_trigger_empty() -> void:
	var m := _make()
	assert_eq(m.get_by_trigger("nope"), {})
	m.free()


func test_all_triggers_present() -> void:
	var m := _make()
	for t in ["store_counter", "tree_hill", "night1_end", "night2_end",
			"forest_shrine", "arena_first_win", "boss_defeated", "finale"]:
		assert_true(not m.get_by_trigger(t).is_empty(), t)
	m.free()


func test_unlock_idempotent() -> void:
	var m := _make()
	var got: Array[String] = []
	m.memory_unlocked.connect(func(id: String) -> void: got.append(id))
	assert_eq(m.unlock("memory_01"), true)
	assert_eq(m.unlock("memory_01"), false)
	assert_eq(m.unlocked.size(), 1)
	assert_eq(got.size(), 1)
	m.free()


func test_voice_fallback_order() -> void:
	var m := _make()
	_clean()
	DirAccess.make_dir_recursive_absolute(TMP + "/placeholder")
	assert_eq(m.voice_path("m", TMP), "")
	_touch(TMP + "/placeholder/m.wav")
	assert_eq(m.voice_path("m", TMP), TMP + "/placeholder/m.wav")
	_touch(TMP + "/m.wav")
	assert_eq(m.voice_path("m", TMP), TMP + "/m.wav")
	_touch(TMP + "/m.ogg")
	assert_eq(m.voice_path("m", TMP), TMP + "/m.ogg")
	_clean()
	m.free()


func test_placeholder_voice_exists() -> void:
	var m := _make()
	assert_eq(m.voice_path("memory_01"), "res://voice/placeholder/memory_01.wav")
	m.free()


func test_photo_missing_empty() -> void:
	var m := _make()
	assert_eq(m.photo_path(m.get_by_trigger("finale"), TMP), "")
	m.free()


func test_dialog_loads_placeholder_wav() -> void:
	var Dialog := DialogScript
	var s: AudioStream = Dialog.load_audio("res://voice/placeholder/memory_01.wav")
	assert_true(s != null, "wav loaded")
	assert_true(s != null and s.get_length() > 0.5, "wav has audio")
	assert_eq(Dialog.load_audio(""), null)


func test_dialog_show_and_close() -> void:
	var d: CanvasLayer = DialogScript.new()
	var m := _make()
	var e: Dictionary = m.get_by_trigger("finale")
	var closed := [false]
	d.closed.connect(func() -> void: closed[0] = true)
	d.show_memory(e, "", "")
	assert_true(d.visible)
	assert_true(not d.is_text_done(), "typewriter starts hidden")
	d._process(10.0)
	assert_true(d.is_text_done(), "typewriter finishes")
	d.close()
	assert_true(closed[0], "closed emitted")
	assert_true(not d.visible)
	d.free()
	m.free()
