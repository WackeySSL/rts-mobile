extends GdUnitTestSuite
## The Battle music playlist of plan row M4: the prefs round trip of the OFF list (all ON when
## nothing or junk is saved), the Settings entry only while an in-match track is in the build and
## reading "n OF m ON", the rows (one per track, PLAY and ON/OFF, 48 dp), multi-select that saves
## and reaches `MatchMusic`, the last-ON guard and its note, PLAY/STOP/switch in the menu (the menu
## music returns on STOP and on close) and in a match. No orphan node and no running tween after
## a case. The six sizes are in test_menu_six_sizes.gd.

const Fixtures: GDScript = preload("res://tests/view/audio/support/music_fixtures.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const TOUCH_DP: float = 48.0

var _service: Node
var _music: MatchMusic
var _deck: MusicDeck
var _stack: MenuStack
var _match_running: bool = false
var _orphans_before: int = 0
## The tweens already running before a case (another suite's may still be fading out): a case may
## start none that outlives it, whether or not those earlier ones finish during it.
var _tweens_before: Array[Tween] = []


func before_test() -> void:
	PrefsRig.begin()
	_orphans_before = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_tweens_before = get_tree().get_processed_tweens()
	_match_running = false


func after_test() -> void:
	if is_instance_valid(_stack):
		_stack.free()
	if is_instance_valid(_service):
		_service.call(&"stop_music")  # Kills the crossfade tweens (IntroRig.teardown's rule).
		_service.free()
	await await_idle_frame()
	var started: int = 0
	for tween: Tween in get_tree().get_processed_tweens():
		if not _tweens_before.has(tween):
			started += 1
	assert_int(started).override_failure_message("a tween outlives the case").is_equal(0)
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


func _toggle(picker: MusicPickerScreen, id: StringName) -> void:
	var button: Button = picker.toggles[id]
	button.button_pressed = not button.button_pressed  # Emits `toggled`, as a tap does.


func _plays_text(picker: MusicPickerScreen) -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in picker.plays:
		out[id] = picker.plays[id].text
	return out


func test_the_off_list_round_trips_through_the_prefs() -> void:
	assert_array(MenuPrefs.match_music_off()).is_empty()
	assert_int(MenuPrefs.set_match_music_off([&"t02", &"t05"])).is_equal(OK)
	assert_array(MenuPrefs.match_music_off()).contains_exactly([&"t02", &"t05"])
	SaveService.set_section(MenuPrefs.SECTION, {MenuPrefs.KEY_MUSIC_OFF: 5})
	assert_array(MenuPrefs.match_music_off()).is_empty()
	SaveService.set_section(MenuPrefs.SECTION, {MenuPrefs.KEY_MUSIC_OFF: ["t01", 3, "t01"]})
	assert_array(MenuPrefs.match_music_off()).contains_exactly([&"t01"])
	MenuPrefs.set_match_music_off([&"t02"])
	_boot(3)
	MenuPrefs.apply_audio(_service)
	assert_bool(_music.is_on(&"t02")).is_false()
	assert_bool(_music.is_on(&"t01")).is_true()


func test_settings_shows_the_entry_only_while_a_track_is_in_the_build() -> void:
	_boot(0)
	var bare: SettingsScreen = _settings()
	await await_idle_frame()
	assert_object(bare.match_music_button).is_null()
	_stack.free()
	_service.free()
	MenuPrefs.set_match_music_off([&"t99"])  # Unknown: ignored in the count.
	_boot(3)
	var screen: SettingsScreen = _settings()
	await await_idle_frame()
	assert_str(screen.match_music_button.text).is_equal("BATTLE MUSIC: 3 OF 3 ON")
	screen.match_music_button.pressed.emit()
	await await_idle_frame()
	var picker: MusicPickerScreen = _stack.current() as MusicPickerScreen
	assert_object(picker).is_not_null()
	_toggle(picker, &"t02")
	_stack.back()
	await await_idle_frame()
	assert_str(screen.match_music_button.text).is_equal("BATTLE MUSIC: 2 OF 3 ON")


func test_the_rows_show_play_and_on_off_at_48_dp_with_all_on_by_default() -> void:
	_boot(12)
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	assert_int(picker.toggles.size()).is_equal(12)
	assert_int(picker.plays.size()).is_equal(12)
	var floor_px: float = UiScale.dp(TOUCH_DP) - 0.5
	for id: StringName in picker.toggles:
		assert_bool(picker.toggles[id].button_pressed).is_true()
		assert_str(picker.toggles[id].text).is_equal("ON")
		assert_str(picker.plays[id].text).is_equal(MusicPickerScreen.PLAY)
		for button: Button in [picker.toggles[id], picker.plays[id]]:
			var size: Vector2 = button.size
			(
				assert_bool(size.x >= floor_px and size.y >= floor_px)
				. override_failure_message(str(id, size))
				. is_true()
			)
	assert_bool(picker.note.visible).is_false()


func test_multi_select_saves_reaches_the_music_and_keeps_one_track_on() -> void:
	_boot(3)
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	_toggle(picker, &"t01")
	_toggle(picker, &"t03")
	assert_array(MenuPrefs.match_music_off()).contains_exactly_in_any_order([&"t01", &"t03"])
	assert_bool(_music.is_on(&"t01")).is_false()
	assert_bool(_music.is_on(&"t02")).is_true()
	assert_str(picker.toggles[&"t01"].text).is_equal("OFF")
	_toggle(picker, &"t02")  # The last ON one: refused, with the note.
	assert_bool(picker.toggles[&"t02"].button_pressed).is_true()
	assert_str(picker.toggles[&"t02"].text).is_equal("ON")
	assert_bool(picker.note.visible).is_true()
	assert_bool(_music.is_on(&"t02")).is_true()
	assert_array(MenuPrefs.match_music_off()).contains_exactly_in_any_order([&"t01", &"t03"])
	_toggle(picker, &"t01")  # Back ON: the note goes.
	assert_bool(picker.note.visible).is_false()
	assert_array(MenuPrefs.match_music_off()).contains_exactly([&"t03"])


func test_play_previews_stop_and_switch_in_the_menu_and_close_hands_back() -> void:
	_boot(3)
	_service.call(&"play_music", &"menu")
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	picker.plays[&"t02"].pressed.emit()
	assert_str(String(_deck.current())).is_equal("t02")
	assert_bool(_music.is_running()).is_false()
	assert_str(picker.plays[&"t02"].text).is_equal(MusicPickerScreen.STOP)
	assert_str(picker.plays[&"t01"].text).is_equal(MusicPickerScreen.PLAY)
	picker.plays[&"t03"].pressed.emit()  # Switch.
	assert_str(String(_deck.current())).is_equal("t03")
	assert_str(picker.plays[&"t02"].text).is_equal(MusicPickerScreen.PLAY)
	assert_str(picker.plays[&"t03"].text).is_equal(MusicPickerScreen.STOP)
	picker.plays[&"t03"].pressed.emit()  # Stop.
	assert_str(String(_deck.current())).is_equal("menu")
	assert_str(picker.plays[&"t03"].text).is_equal(MusicPickerScreen.PLAY)
	picker.plays[&"t01"].pressed.emit()
	_stack.back()
	await await_idle_frame()
	assert_str(String(_deck.current())).is_equal("menu")


func test_in_a_match_play_plays_now_and_stop_moves_on() -> void:
	_boot(3)
	_match_running = true
	_music.start()
	var picker: MusicPickerScreen = _picker()
	await await_idle_frame()
	var playing: StringName = _deck.current()
	assert_str(picker.plays[playing].text).is_equal(MusicPickerScreen.STOP)
	var target: StringName = &"t02" if playing != &"t02" else &"t03"
	picker.plays[target].pressed.emit()
	assert_str(String(_deck.current())).is_equal(String(target))
	assert_bool(_music.is_running()).is_true()
	assert_str(picker.plays[target].text).is_equal(MusicPickerScreen.STOP)
	picker.plays[target].pressed.emit()  # STOP: the next ON track.
	assert_str(String(_deck.current())).is_not_equal(String(target))
	assert_bool(_music.is_running()).is_true()
	_stack.back()
	await await_idle_frame()
	assert_bool(_music.is_running()).is_true()
