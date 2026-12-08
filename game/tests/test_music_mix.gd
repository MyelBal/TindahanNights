extends TestCase


func _mix(over: Dictionary) -> Dictionary:
	var ctx := {"phase": "night", "prep": 0, "near": 0, "bosses": 0, "finale": false, "hp": 1.0, "quiet": false}
	ctx.merge(over, true)
	return MusicMix.mix(ctx)


func test_the_layers_follow_the_night() -> void:
	var none := {"tension": 0.0, "drums": 0.0, "danger": 0.0}
	assert_eq(_mix({"phase": "day", "near": 9, "hp": 0.0}), none)
	assert_eq(_mix({"phase": "mystery", "near": 9}), none)
	assert_eq(_mix({"quiet": true, "near": 9}), none)
	assert_almost(_mix({"prep": 150}).tension, 0.25)
	assert_almost(_mix({"prep": 10}).tension, 1.0)
	assert_almost(_mix({"near": 6}).drums, 1.0)
	assert_almost(_mix({"near": 6, "bosses": 1}).drums, 0.35)
	assert_almost(_mix({"hp": 0.15}).danger, 1.0)
	assert_almost(_mix({"hp": 0.5}).danger, 0.0)
	assert_true(MusicMix.smooth(0.0, 1.0, 0.1) > 1.0 - MusicMix.smooth(1.0, 0.0, 0.1), "in faster than out")


func test_the_ground_under_my_feet() -> void:
	assert_eq(AudioDirector.surface(Vector3(0, 0, -8), "day"), "step_tile")
	assert_eq(AudioDirector.surface(Vector3(10, 0, TownBuilder.road_z(10.0)), "night"), "step_stone")
	assert_eq(AudioDirector.surface(Vector3(20, 0, -20), "day"), "step_grass")
