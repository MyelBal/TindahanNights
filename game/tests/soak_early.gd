extends LiveCase
## Nights must end by themselves (no forced sunrise): the game's tower bot and shooting bot play them at 8x, solo,
## with the pistol only. Run with: gd.sh tests GAME soak_early . The SOAK lines also give store HP left and downs.
## Tower money is what tests/sim_economy.gd's "average" couple has spent on defense by that night.

const BUDGET := [153, 615, 1342, 2383, 3682, 5485, 7326, 9448]


func _night(n: int) -> void:
	await open_night(n, BUDGET[n - 1])
	var how: String = await play_night("night %d" % n)
	assert_true(how != "STUCK", "night %d never ended" % n)
	await close_world()


func test_night_1() -> void:
	await _night(1)


func test_night_2() -> void:
	await _night(2)


func test_night_3() -> void:
	await _night(3)


func test_night_4() -> void:
	await _night(4)
