extends GdUnitTestSuite
## The Battle music playlist of plan row M4: the prefs round trip of the OFF list (all ON when
## nothing or junk is saved), the Settings entry only while an in-match track is in the build and
## reading "BATTLE MUSIC", the rows (one per track, PLAY and ON/OFF, 48 dp), multi-select that
## saves and reaches `MatchMusic`, the last-ON guard and its note, PLAY/STOP/switch in the menu
## (the menu music returns on STOP and on close) and in a match. No orphan node and no running
## tween after a case. The six sizes are in test_menu_six_sizes.gd.

const Fixtures: GDScript = preload("res://tests/view/audio/support/music_fixtures.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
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
## The window size before a case: the floor cases set a profile's size, and a later suite that
## reads the orientation from the window (the pause menu's banner, upright only) must not see it.
var _window_size_before: Vector2i


func before_test() -> void:
	_window_size_before = get_window().size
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
	UiScale.clear_override()
	get_window().size = _window_size_before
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
	MenuPrefs.set_match_music_off([&"t99"])  # Unknown ids are ignored.
	_boot(3)
	var screen: SettingsScreen = _settings()
	await await_idle_frame()
	assert_str(screen.match_music_button.text).is_equal("BATTLE MUSIC \u203a")
	screen.match_music_button.pressed.emit()
	await await_idle_frame()
	var picker: MusicPickerScreen = _stack.current() as MusicPickerScreen
	assert_object(picker).is_not_null()
	_toggle(picker, &"t02")
	_stack.back()
	await await_idle_frame()
	assert_str(screen.match_music_button.text).is_equal("BATTLE MUSIC \u203a")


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


# ---- The pages (NS12). ----


## The picker of `count` tracks on the smallest phone `profile_name` names, settled.
func _paged(count: int, profile_name: StringName) -> MusicPickerScreen:
	var profile: UiMetrics = UiProfiles.smallest_phone()[profile_name]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_boot(count)
	_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var picker: MusicPickerScreen = _picker()
	for _frame: int in range(4):
		await await_idle_frame()
	return picker


func _visible_ids(picker: MusicPickerScreen) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in picker.toggles:
		if picker.toggles[id].is_visible_in_tree():
			out.append(id)
	return out


func test_every_track_is_on_exactly_one_page_in_order_and_the_count_follows_the_room() -> void:
	for profile_name: StringName in UiProfiles.smallest_phone():
		var picker: MusicPickerScreen = await _paged(12, profile_name)
		var seen: Array[StringName] = []
		var guard: int = 0
		while guard < 20:
			guard += 1
			seen.append_array(_visible_ids(picker))
			if picker.pager_next.disabled:
				break
			picker.pager_next.pressed.emit()
			await await_idle_frame()
		var all: Array[StringName] = picker.toggles.keys()
		assert_array(seen).override_failure_message(str(profile_name)).is_equal(all)
		assert_int(picker.list.pages()).is_equal(
			ceili(12.0 / float(picker.list.columns() * picker.list.rows()))
		)
		assert_bool(picker.list.pages() > 1).override_failure_message(str(profile_name)).is_true()
		_stack.free()
		_service.free()
		UiScale.clear_override()


func test_the_pager_shows_only_above_one_page() -> void:
	var one: MusicPickerScreen = await _paged(2, &"smallest")
	assert_int(one.list.pages()).is_equal(1)
	assert_bool(one.pager.visible).is_false()
	_stack.free()
	_service.free()
	var many: MusicPickerScreen = await _paged(12, &"smallest")
	assert_bool(many.pager.visible).is_true()
	assert_str(many.pager_label.text.strip_edges()).is_equal("1 / %d" % many.list.pages())
	assert_bool(many.pager_prev.disabled).is_true()


func test_a_toggle_on_page_two_saves() -> void:
	var picker: MusicPickerScreen = await _paged(12, &"smallest")
	picker.pager_next.pressed.emit()
	await await_idle_frame()
	var id: StringName = _visible_ids(picker)[0]
	assert_bool(picker.list.page() > 0).is_true()
	picker.toggles[id].button_pressed = false  # As a tap does.
	assert_array(MenuPrefs.match_music_off()).contains_exactly([id])
	assert_bool(_music.is_on(id)).is_false()


func test_a_turn_keeps_the_pages_first_track_in_view() -> void:
	var picker: MusicPickerScreen = await _paged(12, &"smallest")
	picker.pager_next.pressed.emit()
	await await_idle_frame()
	var first: StringName = _visible_ids(picker)[0]
	var profile: UiMetrics = UiProfiles.smallest_phone()[&"smallest_portrait"]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	for _frame: int in range(4):
		await await_idle_frame()
	assert_bool(_visible_ids(picker).has(first)).is_true()
