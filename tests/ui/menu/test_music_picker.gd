extends GdUnitTestSuite
## The Battle music picker of plan row M4: the prefs round trip (Shuffle when nothing or junk is
## saved), the Settings entry only while an in-match track is in the build and reading the choice,
## the picker's rows (Shuffle first, one per track, exactly one ON, 48 dp), a tap that saves and
## reaches `MatchMusic`, the menu preview that hands back to the menu music, and the live change
## in a match. No orphan node and no running tween after a case. The six sizes are in
## test_menu_six_sizes.gd.

const Fixtures: GDScript = preload("res://tests/view/audio/support/music_fixtures.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const TOUCH_DP: float = 48.0

var _service: Node
var _music: MatchMusic
var _deck: MusicDeck
var _stack: MenuStack
var _match_running: bool = false
var _orphans_before: int = 0
var _tweens_before: int = 0


func before_test() -> void:
	PrefsRig.begin()
	_orphans_before = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_tweens_before = get_tree().get_processed_tweens().size()
	_match_running = false


func after_test() -> void:
	if is_instance_valid(_stack):
		_stack.free()
	if is_instance_valid(_service):
		_service.call(&"stop_music")  # Kills the crossfade tweens (IntroRig.teardown's rule).
		_service.free()
	await await_idle_frame()
	assert_int(get_tree().get_processed_tweens().size()).is_equal(_tweens_before)
	assert_int(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))).is_equal(
		_orphans_before
	)
	PrefsRig.end()


func _boot(count: int) -> void:
	_service = Fixtures.service(Fixtures.settings(Fixtures.catalog(count)))
	add_child(_service)
	_music = _service.get("match_music") as MatchMusic
	_deck = _service.call(&"get_music_for_tests") as MusicDeck
	_stack = MenuStack.new()
	_stack.slide_ms = 0
	add_child(_stack)
	_stack.push(MenuScreen.new())  # The root: Back pops the screens under test.


func _settings() -> SettingsScreen:
	var screen: SettingsScreen = SettingsScreen.new()
	screen.routes = MenuRoutes.new()
	screen.audio = _service
	screen.dev_enabled = func() -> bool: return false
	screen.in_match = func() -> bool: return _match_running
	screen.open_dev = func() -> void: pass
	_stack.push(screen)
	return screen


func _picker() -> MusicPickerScreen:
	var picker: MusicPickerScreen = MusicPickerScreen.new()
	picker.audio = _service
	picker.in_match = func() -> bool: return _match_running
	_stack.push(picker)
	return picker


func _on_count(picker: MusicPickerScreen) -> int:
	var on: int = 0
	for id: StringName in picker.options:
		on += 1 if picker.options[id].button_pressed else 0
	return on


func test_the_choice_round_trips_through_the_prefs() -> void:
	assert_str(String(MenuPrefs.match_music())).is_equal(String(MatchMusic.SHUFFLE))
	assert_int(MenuPrefs.set_match_music(&"t07")).is_equal(OK)
	assert_str(String(MenuPrefs.match_music())).is_equal("t07")
	SaveService.set_section(MenuPrefs.SECTION, {MenuPrefs.KEY_MATCH_MUSIC: 5})
	assert_str(String(MenuPrefs.match_music())).is_equal(String(MatchMusic.SHUFFLE))
	MenuPrefs.set_match_music(&"t02")
	_boot(3)
	MenuPrefs.apply_audio(_service)
	assert_str(String(_music.choice)).is_equal("t02")


func test_settings_shows_the_entry_with_the_choice_only_while_a_track_is_in_the_build() -> void:
	_boot(0)
	var bare: SettingsScreen = _settings()
	await await_idle_frame()
	assert_object(bare.match_music_button).is_null()
	_stack.free()
	_service.free()
	_boot(3)
	var screen: SettingsScreen = _settings()
	await await_idle_frame()
	assert_str(screen.match_music_button.text).is_equal("BATTLE MUSIC: SHUFFLE")
	screen.match_music_button.pressed.emit()
	await await_idle_frame()
	var picker: MusicPickerScreen = _stack.current() as MusicPickerScreen
	assert_object(picker).is_not_null()
	picker.options[&"t02"].pressed.emit()
	_stack.back()
	await await_idle_frame()
	assert_str(screen.match_music_button.text).is_equal("BATTLE MUSIC: FIXTURE TRACK 02")


func test_the_picker_lists_shuffle_and_every_track_with_one_on_at_48_dp() -> void:
	MenuPrefs.set_match_music(&"t03")
	_boot(12)
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	assert_array(picker.options.keys()).has_size(13)
	assert_str(String(picker.options.keys()[0])).is_equal(String(MatchMusic.SHUFFLE))
	assert_bool(picker.options[&"t03"].button_pressed).is_true()
	assert_int(_on_count(picker)).is_equal(1)
	var floor_px: float = UiScale.dp(TOUCH_DP) - 0.5
	for id: StringName in picker.options:
		var size: Vector2 = picker.options[id].size
		(
			assert_bool(size.x >= floor_px and size.y >= floor_px)
			. override_failure_message(str(id, size))
			. is_true()
		)
		var label: Label = (
			picker.options[id].get_parent().find_children("*", "Label", false, false)[0]
		)
		assert_str(label.text).is_equal(label.text.to_upper())


func test_a_tap_saves_reaches_the_music_and_previews_until_the_screen_closes() -> void:
	_boot(3)
	_service.call(&"play_music", &"menu")
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	picker.options[&"t02"].pressed.emit()
	assert_str(String(MenuPrefs.match_music())).is_equal("t02")
	assert_str(String(_music.choice)).is_equal("t02")
	assert_str(String(_deck.current())).is_equal("t02")
	assert_bool(_music.is_running()).is_false()
	assert_int(_on_count(picker)).is_equal(1)
	picker.options[MatchMusic.SHUFFLE].pressed.emit()
	assert_str(String(_deck.current())).is_equal("menu")
	picker.options[&"t01"].pressed.emit()
	_stack.back()
	await await_idle_frame()
	assert_str(String(_deck.current())).is_equal("menu")


func test_in_a_match_a_tap_changes_the_running_music_at_once() -> void:
	_boot(3)
	_match_running = true
	_music.start()
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	picker.options[&"t03"].pressed.emit()
	assert_str(String(_deck.current())).is_equal("t03")
	assert_bool(_music.is_running()).is_true()
	_stack.back()
	await await_idle_frame()
	assert_str(String(_deck.current())).is_equal("t03")
