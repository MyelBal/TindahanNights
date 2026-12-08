extends TestCase
## The finale's one unbroken camera: from the shot that watched Sitan talk, out along the decay wave's front, down
## onto the player's own camera (BossCamPath.final_flight). Run for every lane and a few headings of the player's view.

const FPS := 60.0
const TOWN := Vector3(0, 0, -2)
const FRONT_FOV := 34.0
const LIVE_FOV := 32.0


## [origin, to_town, talk, live] for a lane and a heading of the player's camera (the rig: 56 degrees down, 23 m off).
func _scene(lane: String, yaw_deg: float) -> Array:
	var origin := FinalBossRules.pit_side(lane, FinalBossRules.REST_OUT)
	var to_town := Vector3(-origin.x, 0.0, -origin.z).normalized()
	var side := to_town.cross(Vector3.UP).normalized()
	# the finale's "bleed" shot
	var talk := Transform3D(Basis.IDENTITY, origin + to_town * 22.0 + Vector3(0, 12, 0) - side * 6.0).looking_at(origin + Vector3(0, 5, 0), Vector3.UP)
	var pitch := deg_to_rad(56.0)
	var yaw := deg_to_rad(yaw_deg)
	var basis := Basis.from_euler(Vector3(-pitch, yaw, 0.0))
	var live := Transform3D(basis, Vector3(0, 0, -12) + Basis.from_euler(Vector3(0, yaw, 0)) * Vector3(0, sin(pitch) * 23.0, cos(pitch) * 23.0))
	return [origin, to_town, talk, live]


func _each(check: Callable) -> void:
	for lane in LaneMap.ORDER:
		for yaw in [0.0, 70.0, 200.0]:
			check.call(lane, _scene(lane, yaw))


func _pose(s: Array, u: float) -> Transform3D:
	return BossCamPath.final_flight(u, s[2], s[0], s[1], s[3], TOWN)


func _turn_deg(a: Transform3D, b: Transform3D) -> float:
	return rad_to_deg(a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))


func test_the_first_frame_is_the_talk_camera() -> void:
	_each(func(lane: String, s: Array) -> void:
		var first := _pose(s, 0.0)
		assert_true(first.origin.distance_to((s[2] as Transform3D).origin) < 0.01, "%s: position" % lane)
		assert_true(_turn_deg(first, s[2]) < 0.5, "%s: heading %.2f deg" % [lane, _turn_deg(first, s[2])])
		assert_almost(BossCamPath.final_fov(0.0, FRONT_FOV, LIVE_FOV), FRONT_FOV, 0.001, "fov"))


func test_it_starts_from_rest() -> void:
	_each(func(lane: String, s: Array) -> void:
		var step := _pose(s, 1.0 / FPS).origin.distance_to(_pose(s, 0.0).origin)
		assert_true(step < 0.01, "%s: %.4f m in the first frame" % [lane, step])
		var turn := _turn_deg(_pose(s, 1.0 / FPS), _pose(s, 0.0))
		assert_true(turn < 0.05, "%s: %.4f deg" % [lane, turn])
		# and it picks up speed smoothly, never in a lurch
		var prev := 0.0
		for i in range(1, 40):
			var v := _pose(s, (i + 1) / FPS).origin.distance_to(_pose(s, i / FPS).origin) * FPS
			assert_true(v - prev < 2.0, "%s: speed jumps %.2f -> %.2f m/s at frame %d" % [lane, prev, v, i])
			prev = v)


func test_no_frame_jumps() -> void:
	_each(func(lane: String, s: Array) -> void:
		var last := _pose(s, 0.0)
		var frames := int(BossCamPath.WAVE * FPS)
		for i in range(1, frames + 1):
			var now := _pose(s, i / FPS)
			var step := now.origin.distance_to(last.origin)
			var turn := _turn_deg(now, last)
			assert_true(step <= 1.2, "%s: %.2f m at frame %d" % [lane, step, i])
			assert_true(turn <= 6.0, "%s: %.2f deg at frame %d" % [lane, turn, i])
			last = now)


func test_the_last_frame_is_the_players_camera() -> void:
	_each(func(lane: String, s: Array) -> void:
		var end := _pose(s, BossCamPath.WAVE)
		var live: Transform3D = s[3]
		assert_true(end.origin.distance_to(live.origin) < 0.01, "%s: %.3f m off" % [lane, end.origin.distance_to(live.origin)])
		assert_true(_turn_deg(end, live) < 0.5, "%s: %.2f deg off" % [lane, _turn_deg(end, live)])
		assert_almost(BossCamPath.final_fov(BossCamPath.WAVE, FRONT_FOV, LIVE_FOV), LIVE_FOV, 0.001)
		assert_eq(BossCamPath.final_land(BossCamPath.WAVE), 1.0))


func test_the_lens_stays_outside_the_ring_until_it_comes_down() -> void:
	_each(func(lane: String, s: Array) -> void:
		var origin: Vector3 = s[0]
		var u := 0.0
		while u < BossCamPath.FINAL_LAND:
			var eye := _pose(s, u).origin
			var d := Vector2(eye.x - origin.x, eye.z - origin.z).length()
			var live_d := Vector2((s[3] as Transform3D).origin.x - origin.x, (s[3] as Transform3D).origin.z - origin.z).length()
			# (it stops running ahead of the ring a little past the player's camera: the ring goes on without it)
			assert_true(d >= minf(DecayWave.radius(u) + 3.0, live_d + BossCamPath.FINAL_OVERSHOOT - 9.0), "%s: lens %.1f m out at %.2f s, ring at %.1f" % [lane, d, u, DecayWave.radius(u)])
			u += 0.05)


func test_the_front_stays_in_frame() -> void:
	var half := tan(deg_to_rad(BossCamPath.FINAL_PEAK_FOV * 0.5))
	_each(func(lane: String, s: Array) -> void:
		var origin: Vector3 = s[0]
		var to_town: Vector3 = s[1]
		var u := 1.0
		while u < BossCamPath.FINAL_LAND:
			var cam := _pose(s, u)
			var fov := BossCamPath.final_fov(u, FRONT_FOV, LIVE_FOV)
			var local := cam.affine_inverse() * (origin + to_town * DecayWave.radius(u))   # the front's leading point, on the ground
			var tan_half := tan(deg_to_rad(fov * 0.5))
			assert_true(local.z < 0.0 and absf(local.x / -local.z) < tan_half * 16.0 / 9.0 * 0.95 and absf(local.y / -local.z) < tan_half * 0.95,
					"%s: front off screen at %.2f s (%.2f, %.2f, %.2f)" % [lane, u, local.x, local.y, local.z])
			u += 0.1
		assert_true(half > 0.0))


func test_the_push_is_wide_in_the_middle_and_never_past_the_peak() -> void:
	var widest := 0.0
	var u := 0.0
	while u <= BossCamPath.WAVE:
		var f := BossCamPath.final_fov(u, FRONT_FOV, LIVE_FOV)
		widest = maxf(widest, f)
		assert_true(f <= BossCamPath.FINAL_PEAK_FOV + 0.001)
		u += 0.05
	assert_true(widest > 60.0, "%.1f" % widest)


func test_the_smoothed_front_never_lags_the_real_one() -> void:
	var u := 0.0
	while u < 8.0:
		assert_true(DecayWave.front(u) >= DecayWave.radius(u) - 0.0001, "%.2f" % u)
		assert_true(DecayWave.front(u) - DecayWave.radius(u) < 2.5, "%.2f" % u)
		u += 0.05
