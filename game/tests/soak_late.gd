extends LiveCase
## Nights must end by themselves (no forced sunrise): the game's tower bot and shooting bot play them at 8x, solo,
## with the pistol only. Run with: gd.sh tests GAME soak_late . The SOAK lines also give store HP left and downs.
## Tower money is what tests/sim_economy.gd's "average" couple has spent on defense by that night.

const BUDGET := [153, 615, 1342, 2383, 3682, 5485, 7326, 9448]


func _night(n: int) -> void:
	await open_night(n, BUDGET[n - 1])
	var how: String = await play_night("night %d" % n)
	assert_true(how != "STUCK", "night %d never ended" % n)
	await close_world()


func test_night_5() -> void:
	await _night(5)


func test_night_6() -> void:
	await _night(6)


func test_night_7() -> void:
	await _night(7)


func test_night_8() -> void:
	await _night(8)
