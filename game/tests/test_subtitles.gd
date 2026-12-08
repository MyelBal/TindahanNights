extends TestCase
## Customer subtitles only while the store is open (they covered the night's build banner).

const SubtitlesScript := preload("res://scripts/ui/subtitles.gd")


func test_a_customer_is_heard_by_the_store_not_across_town() -> void:
	var store := Rect2(-5, -12, 10, 8)   # x, z
	assert_true(SubtitlesScript.heard_at(Vector3(0, 0, -8), store), "inside")
	assert_true(SubtitlesScript.heard_at(Vector3(0, 3, 4), store), "8 m in front")
	assert_true(not SubtitlesScript.heard_at(Vector3(0, 0, 6), store), "10 m in front")
	assert_true(not SubtitlesScript.heard_at(Vector3(30, 0, -8), store), "across town")


func test_customers_talk_only_while_the_store_is_open() -> void:
	assert_true(SubtitlesScript.shown_in("day"))
	assert_true(SubtitlesScript.shown_in("summary"))
	for ph in ["night", "dawn", "expedition", "memory", ""]:
		assert_true(not SubtitlesScript.shown_in(ph), ph)
