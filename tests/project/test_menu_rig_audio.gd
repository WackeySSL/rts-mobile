extends GdUnitTestSuite
## `MenuRig.end()` leaves no music tween running: the battle loop's crossfade (started by the main
## scene) is a real-time tween on the AudioService autoload, and freeing it some seconds into the
## next suite moved that suite's engine-wide object count (test_life_budget.gd).

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")


func after_test() -> void:
	AudioService.stop_music()


func test_end_stops_the_music_crossfade_and_nothing_is_left_processing() -> void:
	MenuRig.begin()
	assert_bool(AudioService.play_music(&"battle")).is_true()
	assert_int(get_tree().get_processed_tweens().size()).is_greater(0)  # The crossfade runs.
	MenuRig.end()
	await await_idle_frame()
	assert_int(get_tree().get_processed_tweens().size()).is_equal(0)
	assert_str(String(AudioService.get_music_for_tests().current())).is_equal("")
