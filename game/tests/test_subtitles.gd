extends TestCase
## Customer subtitles only while the store is open (they covered the night's build banner).

const SubtitlesScript := preload("res://scripts/ui/subtitles.gd")


func test_customers_talk_only_while_the_store_is_open() -> void:
	assert_true(SubtitlesScript.shown_in("day"))
	assert_true(SubtitlesScript.shown_in("summary"))
	for ph in ["night", "dawn", "expedition", "memory", ""]:
		assert_true(not SubtitlesScript.shown_in(ph), ph)
