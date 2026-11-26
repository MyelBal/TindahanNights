extends TestCase
## DownLine: the "you're down" line never asks a solo player to wait for a partner.


func test_alone_it_counts_down_and_never_mentions_a_partner() -> void:
	assert_eq(DownLine.text(5.2), "You're down! Back on your feet in 6...")
	assert_eq(DownLine.text(0.0), "You're down! Back on your feet in 1...", "never 0 while still down")
	assert_true(not DownLine.text(3.0).contains("partner"))


func test_with_a_partner_it_says_to_wait_for_them() -> void:
	assert_true(DownLine.text(-1.0).contains("partner"))
