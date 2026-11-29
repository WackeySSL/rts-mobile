extends RefCounted
## The scene suites' shared set-up for the collapsible build menu (ADR 0024 sections 7 and 8, plan
## P85f). Not a test suite. A suite that builds the main scene (so a `BuildSidebar`) calls `begin()`
## in `before_test` and `end()` in `after_test`:
## - the slide is 0 ms for the test, so a collapse or an opening shows its target layout at once and
##   the layouts the suites measure never catch the menu half way. The override is static state on
##   `BuildSidebar`; the loaded `data/input_settings.tres`, which every scene shares through the
##   resource cache, is never written (`tests/ui/test_build_menu_slide.gd` is the one suite that
##   sets another duration, through the same override).
## - `HudPrefs` and `SaveService` read and write a save file of the suite's own, in a folder of its
##   own under `user://` (ADR 0024 section 7, ADR 0042), so no suite touches the machine's
##   `user://save.cfg` or `settings.cfg` and a Vibration switch left off by one suite never
##   silences another's haptic.
## - the music the main scene starts (`main_view.gd` asks AudioService for the battle loop) is
##   stopped by `end()`: its crossfade is a real-time tween on the AudioService autoload, which
##   outlives the suite and frees its tween objects some real seconds later, in whatever suite runs
##   then. That moved the engine-wide object count in `test_life_budget.gd`'s flat-count window.
## `tests/project/test_menu_rig_scan.gd` fails on a suite that loads the main scene without calling
## it.

const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")

## The pause menu and the menu stack switch `SceneTree.quit_on_go_back` off for the app; the suites
## that build the main scene get the engine default back (test_touch_probe asserts it is true).
static var _quit_on_go_back_before: bool = true


## Before each test of a suite that builds the main scene.
static func begin() -> void:
	_quit_on_go_back_before = (Engine.get_main_loop() as SceneTree).quit_on_go_back
	BuildSidebar.set_slide_ms_override(0)
	PrefsRig.begin()


## After each test of the same suite: no state is left for the next one.
static func end() -> void:
	(Engine.get_main_loop() as SceneTree).quit_on_go_back = _quit_on_go_back_before
	BuildSidebar.clear_slide_ms_override()
	PrefsRig.end()
	AudioService.stop_music()  # Kills the crossfade and duck tweens; the next frame frees them.
