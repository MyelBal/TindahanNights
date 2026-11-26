extends TestCase
## The third-person view sits higher while locked on (CameraRig.view_pitch), so the towers do not block it.


func test_locked_on_the_camera_rises_to_the_lock_pitch() -> void:
	assert_almost(CameraRig.view_pitch(50.0, 0.0), 50.0)
	assert_almost(CameraRig.view_pitch(50.0, 1.0), CameraRig.LOCK_PITCH)
	assert_true(CameraRig.view_pitch(50.0, 0.5) > 50.0 and CameraRig.view_pitch(50.0, 0.5) < CameraRig.LOCK_PITCH)


func test_a_steeper_chosen_pitch_is_kept() -> void:
	assert_almost(CameraRig.view_pitch(72.0, 1.0), 72.0)
	assert_almost(CameraRig.view_pitch(50.0, 3.0), CameraRig.LOCK_PITCH)
