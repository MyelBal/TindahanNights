extends TestCase
## The scene table: every scene's lines, cues and title fit its length, every sound exists, the host's choice is pure.


func _s(night: int, town := "barangay", act := 0) -> Dictionary:
	var s := {"day": night, "town_day0": 1, "town": town, "phase": "night", "store_tier": 2}
	if act != 0:
		s["campaign"] = {"done": 0, "act": act, "stats": {}}
	return s


func _sfx_names() -> String:
	return FileAccess.get_file_as_string("res://autoload/sfx.gd")


## Sfx builds its menu six into `_streams` and the rest into the worker's `out`; SoundBank holds the newer ones.
func _sound_exists(text: String, name: String) -> bool:
	return text.contains("_streams.%s =" % name) or text.contains("out.%s =" % name) or SoundBank.SECONDS.has(name)


func test_every_scene_fits_inside_its_length() -> void:
	var text := _sfx_names()
	for id in StoryScenes.all_ids():
		if id == "monthsary":
			continue   # Builder B's own tests cover it
		var sp := StoryScenes.spec(id, _s(1), false)
		assert_true(sp != null, "spec for %s" % id)
		if sp == null:
			continue
		assert_eq(sp.id, id)
		for l in sp.lines:
			assert_true(float(l[0]) >= 0.0 and float(l[0]) + float(l[1]) <= sp.length, "%s line %s" % [id, str(l[2])])
		for c in sp.cues:
			assert_true(float(c[0]) >= 0.0 and float(c[0]) < sp.length, "%s cue %s" % [id, str(c[1])])
			assert_true(_sound_exists(text, str(c[1])), "%s: sound %s exists" % [id, str(c[1])])
		if id in ["tier", "tier_in"]:
			continue   # their words are on their own card and tags (test_tier_reveal.gd)
		assert_true(sp.title_at >= 0.0 and sp.title_at + sp.title_sec <= sp.length, "%s title" % id)
		assert_true(sp.title != "" and sp.subtitle != "")


func test_unknown_ids_give_nothing() -> void:
	assert_true(StoryScenes.spec("", {}) == null)
	assert_true(StoryScenes.spec("nope", {}) == null)
	assert_true(StoryScenes.spec("boss_sitan", {}) == null, "the finale's boss is not ours")
	assert_eq(StoryScenes.display_name("nope"), "")


func test_the_tier_scenes_are_live_and_need_a_grown_store() -> void:
	assert_true(StoryScenes.spec("tier", _s(3), false).live)
	assert_true(StoryScenes.spec("tier_in", _s(3), false).live)
	assert_true(StoryScenes.spec("tier", {"store_tier": 1}, false) == null, "the sari-sari store is not new")
	assert_true(StoryScenes.spec("tier_in", {}, false) == null)


func test_nightfall_id() -> void:
	assert_eq(StoryDirector.nightfall_id(_s(1)), "nightfall")
	assert_eq(StoryDirector.nightfall_id(_s(2)), "")
	assert_eq(StoryDirector.nightfall_id(_s(6)), "boss_kapre")
	assert_eq(StoryDirector.nightfall_id(_s(8)), "boss_kapre", "an advent night keeps its act's boss")
	assert_eq(StoryDirector.nightfall_id(_s(24, "barangay", 3)), "", "the finale is never ours")
	assert_eq(StoryDirector.nightfall_id(_s(1, "harbor")), "nightfall_harbor")
	assert_eq(StoryDirector.nightfall_id({}), "")


func test_nightfall_plays_once_per_device() -> void:
	assert_eq(StoryDirector.owed("nightfall", false), "nightfall")
	assert_eq(StoryDirector.owed("nightfall", true), "", "a retried first night or a new game: not again")
	assert_eq(StoryDirector.owed("nightfall_harbor", true), "", "the harbor's night one is the same store front")
	assert_eq(StoryDirector.owed("boss_kapre", true), "boss_kapre", "boss scenes keep their own rule")
	assert_eq(StoryDirector.owed("", false), "")


func test_mark_is_true_once() -> void:
	var s := {}
	assert_true(StoryDirector.mark(s, "nightfall"))
	assert_true(not StoryDirector.mark(s, "nightfall"))
	assert_eq(s.story_seen, ["nightfall"])
	assert_true(not StoryDirector.mark(s, ""), "an empty id is never marked")
