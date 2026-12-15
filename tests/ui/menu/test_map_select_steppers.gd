extends GdUnitTestSuite
## The Skirmish steppers (plan row NS13): `‹ value ›` for SIDE, MAP and LEVEL that wrap round, the
## value as a target of its own, a locked value shown but never started, START the one filled
## button in the footer, and the two panes keyed to the measured room (never the orientation).

const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const PlayLevelStub: GDScript = preload("res://tests/ui/menu/support/play_level_stub.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _menu: Control
var _screen: MapSelect
var _progression: Node
var _flow: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_progression = FakeRank.new()
	_flow = FakeFlow.new()


func after_test() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)
	_close()
	for node: Node in [_progression, _flow]:
		if is_instance_valid(node):
			node.free()


func test_each_stepper_wraps_round_both_ways() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var lists: Dictionary[StringName, Array] = {
		&"side": MapSelect.SIDES, &"map": _screen.catalog.map_ids(), &"level": MapSelect.LEVELS
	}
	for key: StringName in lists:
		var ids: Array = lists[key]
		var start: StringName = _screen._current(key)
		assert_int(_stepper(key).count).is_equal(ids.size())
		for _step: int in ids.size():
			_stepper(key).next.pressed.emit()
		assert_str(String(_screen._current(key))).is_equal(String(start))  # A round: back.
		_stepper(key).prev.pressed.emit()  # Before the first is the last.
		var before_index: int = posmod(ids.find(start) - 1, ids.size())
		assert_str(String(_screen._current(key))).is_equal(String(ids[before_index]))


func test_a_locked_value_is_shown_but_never_started() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	_stepper(&"map").next.pressed.emit()  # River Valley, rank 2.
	assert_bool(_stepper(&"map").is_locked()).is_true()
	assert_bool(_screen._start.disabled).is_true()
	_screen._start.pressed.emit()
	assert_int(_flow.started.size()).is_equal(0)
	_stepper(&"map").prev.pressed.emit()
	assert_bool(_screen._start.disabled).is_false()
	_stepper(&"level").next.pressed.emit()  # Hard, rank 3.
	assert_str(_stepper(&"level").note_label.text).is_equal("RANK 3")
	_screen._start.pressed.emit()
	assert_int(_flow.started.size()).is_equal(0)
	_progression.rank_now = 3
	_progression.xp_changed.emit()
	assert_bool(_stepper(&"level").is_locked()).is_false()
	assert_bool(_screen._start.disabled).is_false()


## A locked level dims the picture as a locked map does (the help text says map or level): the
## picture is dim exactly while START is off for the rank.
func test_a_locked_level_dims_the_picture_and_an_open_one_does_not() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	assert_bool(_screen._preview_dim.visible).is_false()  # Open Plains, Normal: open.
	_stepper(&"level").next.pressed.emit()  # Hard, rank 3.
	assert_bool(_stepper(&"level").is_locked()).is_true()
	assert_bool(_screen._preview_dim.visible).is_true()
	_stepper(&"level").prev.pressed.emit()  # Normal again.
	assert_bool(_screen._preview_dim.visible).is_false()
	_stepper(&"level").next.pressed.emit()
	_progression.rank_now = 3
	_progression.xp_changed.emit()
	assert_bool(_stepper(&"level").is_locked()).is_false()
	assert_bool(_screen._preview_dim.visible).is_false()


## A current value that is not in the list (a map gone from the catalog) steps onto the first value
## going right and the last going left, never the one before the last.
func test_a_value_not_in_the_list_steps_onto_an_end() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var ids: Array[StringName] = _screen.catalog.map_ids()
	_screen.map_id = &"no_such_map"
	_stepper(&"map").next.pressed.emit()
	assert_str(String(_screen.map_id)).is_equal(String(ids[0]))
	_screen.map_id = &"no_such_map"
	_stepper(&"map").prev.pressed.emit()
	assert_str(String(_screen.map_id)).is_equal(String(ids[ids.size() - 1]))


func test_start_is_the_one_filled_button_in_the_footer_under_the_back_link() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var start: Button = _screen._start
		assert_str(_screen.back_link.accessibility_name).is_equal("Back to PLAY")
		(
			assert_bool(_screen.back_link.text in ["PLAY", ""])
			. override_failure_message(label)
			. is_true()
		)
		assert_object(start.get_parent()).is_same(_screen.footer_row)
		assert_bool(_screen.footer.get_global_rect().encloses(start.get_global_rect())).is_true()
		# P897: the back link is on top (bar or title row), START at the foot.
		assert_float(start.get_global_rect().position.y).override_failure_message(label).is_greater(
			_screen.back_link.get_global_rect().end.y - TOLERANCE_PX
		)
		assert_str(String(start.theme_type_variation)).is_equal("MenuPrimary")
		for button: Button in _screen.column.find_children("*", "Button", true, false):
			(
				assert_str(String(button.theme_type_variation))
				. override_failure_message(label)
				. is_not_equal("MenuPrimary")
			)
		_close()
		UiScale.clear_override()


func test_the_arrows_are_48_dp_squares_and_the_value_is_a_target_of_its_own() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		for key: StringName in [&"side", &"map", &"level"]:
			for arrow: Button in [_stepper(key).prev, _stepper(key).next]:
				var size: Vector2 = arrow.get_global_rect().size
				assert_float(size.x).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
				assert_float(size.y).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
			var value: Rect2 = _stepper(key).value.get_global_rect()
			assert_float(value.size.y).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
			assert_float(value.size.x).is_greater(UiScale.dp(48.0))
			assert_float(_stepper(key).prev.get_global_rect().end.x).is_less_equal(value.position.x)
			assert_float(value.end.x).is_less_equal(_stepper(key).next.get_global_rect().position.x)
		_close()
		UiScale.clear_override()


## Plan row 180a: two panes where the measured width holds both and the page is not taller than
## it is wide; an upright tablet stacks too.
func test_two_panes_follow_the_measured_room_and_the_pages_shape() -> void:
	var seen: Dictionary[bool, int] = {false: 0, true: 0}
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var page: Vector2 = _screen.page_room_px()
		var two: bool = (
			_screen.column_room_px() >= UiScale.dp(MapSelect.PANES_DP) and page.x >= page.y
		)
		seen[two] += 1
		assert_bool(_screen._two).override_failure_message(label).is_equal(two)
		var picture: Rect2 = _screen._slot.get_global_rect()
		var steppers: Rect2 = _screen._rows.get_global_rect()
		if two:  # The picture stands left of the steppers.
			assert_float(picture.end.x).override_failure_message(label).is_less_equal(
				steppers.position.x + TOLERANCE_PX
			)
		else:  # The picture stands over them.
			assert_float(picture.end.y).override_failure_message(label).is_less_equal(
				steppers.position.y + TOLERANCE_PX
			)
		(
			assert_float(_screen._title.get_global_rect().end.y)
			. override_failure_message(label)
			. is_less_equal(picture.position.y + TOLERANCE_PX)
		)
		_close()
		UiScale.clear_override()
	assert_int(seen[true]).is_greater(0)
	assert_int(seen[false]).is_greater(0)


func test_a_sideways_screen_with_too_little_room_keeps_one_pane() -> void:
	var land: UiMetrics = UiProfiles.smallest_phone()[&"smallest"]
	var inset: int = roundi(UiScale.window_px_per_dp(land) * 110.0)  # Leaves 420 dp.
	var safe: Rect2i = Rect2i(inset, 0, land.window_size.x - 2 * inset, land.window_size.y)
	await _open(UiProfiles.with_safe_area(land, safe))
	assert_bool(UiScale.is_portrait_size(land.window_size)).is_false()
	assert_float(_screen.column_room_px()).is_less(UiScale.dp(MapSelect.PANES_DP))
	assert_bool(_screen._two).is_false()
	assert_bool(_screen._body.vertical).is_true()
	assert_float(_screen._slot.get_global_rect().end.y).is_less_equal(
		_screen._rows.get_global_rect().position.y + TOLERANCE_PX
	)


## Text is never cut (Michael): every value's word, and its RANK note where it can be locked, fits
## its box at the four floor phones, locked (rank 1) and open (top rank). `name_label` clips, so a
## word that outgrows the box would vanish silently; this keeps it from happening. A word that
## cannot fit gets the running `TickerLabel` (NS20), not a clip.
func test_every_value_and_its_rank_note_fit_the_box_at_the_floor_phones() -> void:
	for profile_name: StringName in UiProfiles.smallest_phone():
		for rank: int in [1, 99]:
			_progression.rank_now = rank
			await _open(UiProfiles.smallest_phone()[profile_name])
			for key: StringName in [&"side", &"map", &"level"]:
				for _step: int in _screen._ids(key).size():
					await await_idle_frame()
					_assert_fits(_stepper(key), "%s rank %d %s" % [profile_name, rank, key])
					_stepper(key).next.pressed.emit()
			_close()
			UiScale.clear_override()


func _assert_fits(row: MenuStepper, label: String) -> void:
	var box: Rect2 = row.value.get_global_rect().grow(TOLERANCE_PX)
	var word: String = row.name_label.text
	var font: Font = row.name_label.get_theme_font("font")
	var font_size: int = row.name_label.get_theme_font_size("font_size")
	var word_px: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var at: String = "%s: %s" % [label, word]
	assert_float(word_px).override_failure_message(at).is_less_equal(
		row.name_label.size.x + TOLERANCE_PX
	)
	(
		assert_bool(box.encloses(row.name_label.get_global_rect()))
		. override_failure_message(at)
		. is_true()
	)
	if row.is_locked():
		var note: String = "%s (%s)" % [at, row.note_label.text]
		(
			assert_bool(box.encloses(row.note.get_global_rect()))
			. override_failure_message(note)
			. is_true()
		)
		assert_float(row.note.size.x).override_failure_message(note).is_greater_equal(
			row.note.get_combined_minimum_size().x - TOLERANCE_PX
		)


func _stepper(key: StringName) -> MenuStepper:
	return _screen._steppers[key]


func _open(profile: UiMetrics) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	var stack: MenuStack = _menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	stack.push(PlayLevelStub.new())
	_screen = MapSelect.new()
	_screen.progression = _progression
	_screen.flow = _flow
	_screen.catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	stack.push(_screen)
	for _frame: int in range(4):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	assert_bool(false).override_failure_message("no profile for %s" % size).is_true()
	return null
