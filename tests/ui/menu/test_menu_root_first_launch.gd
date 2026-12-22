extends GdUnitTestSuite
## The first launch (Michael, 2026-12-22, row 275; ADR 0044 section 1): the scene the intro hands
## over to opens on the main menu and starts no lesson, whatever the save holds, and asks for
## consent once as every menu entry does.

const MAIN_MENU: String = "res://scenes/menu/main_menu.tscn"
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = false
var _menu: Control = null
var _consent_asks: int = 0
var _matches: int = 0


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()
	_consent_asks = 0
	_matches = 0
	_quit_on_go_back_before = get_tree().quit_on_go_back
	MenuFlow.match_loading.connect(_count_match)


func after_test() -> void:
	MenuFlow.match_loading.disconnect(_count_match)
	_close()
	MenuRoutes.shared.clear()  # The menu registered the app's routes in the shared table.
	get_tree().quit_on_go_back = _quit_on_go_back_before
	UiScale.clear_override()
	PrefsRig.end()


func test_a_new_installation_opens_the_main_menu_and_starts_no_lesson() -> void:
	await _check_opens_the_menu(UiProfiles.all()[&"desktop"], "landscape")


func test_a_new_installation_opens_the_main_menu_upright_too() -> void:
	await _check_opens_the_menu(UiProfiles.portrait()[&"desktop_portrait"], "portrait")


## A save written before row 275 may hold `offered`, with or without the lessons done beside it.
func test_an_old_save_with_the_offered_key_still_loads() -> void:
	for values: Dictionary in [
		{"offered": true}, {"offered": true, "done": PackedStringArray(["basics"])}
	]:
		SaveService.set_section(TutorialDirector.SECTION, values)
		assert_int(SaveService.flush()).is_equal(OK)
		PrefsRig.use(PrefsRig.path())  # Read back from the file, as the next launch does.
		var label: String = str(values)
		await _check_opens_the_menu(UiProfiles.all()[&"desktop"], label)
		assert_bool(TutorialDirector.is_done(&"basics")).override_failure_message(label).is_equal(
			values.has("done")
		)


func _check_opens_the_menu(profile: UiMetrics, label: String) -> void:
	_close()
	_consent_asks = 0
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MAIN_MENU) as PackedScene).instantiate()
	(_menu.get_node("MenuRoot") as MenuRoot).retry_consent = func() -> void: _consent_asks += 1
	var stack: MenuStack = _menu.get_node("MenuStack") as MenuStack
	stack.back_enabled = false  # The intro's doing, until its hand-over.
	add_child(_menu)
	await await_idle_frame()
	stack.back_enabled = true
	for _frame: int in 3:
		await await_idle_frame()
	assert_object(stack.current()).override_failure_message(label).is_instanceof(MainMenu)
	assert_int(stack.depth()).override_failure_message(label).is_equal(1)
	assert_int(_matches).override_failure_message(label).is_equal(0)
	assert_int(_consent_asks).override_failure_message(label).is_equal(1)


func _count_match(_setup: MatchSetup) -> void:
	_matches += 1


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
