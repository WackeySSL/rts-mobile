extends GdUnitTestSuite
## The Tutorial screen (plan row P544, ADR 0044): at the six sizes of ADR 0015 section 6 the column
## is inside the safe rect and every button is 48 dp or more; the lessons are listed in order with
## the done mark and the NEXT mark; a tap starts the lesson through the flow, once; Back pops; the
## main menu and Settings reach it through the route.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = false
var _menu: Control
var _stack: MenuStack
var _screen: TutorialScreen
var _flow: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()
	_quit_on_go_back_before = get_tree().quit_on_go_back


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	UiStateGuard.restore(get_window(), _window_size_before)
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	PrefsRig.end()


func test_the_screen_fits_the_safe_area_with_big_targets_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var safe: Rect2 = UiScale.safe_rect_base()
		var scroll_rect: Rect2 = _screen.scroll.get_global_rect()
		var shown: Rect2 = _screen.column.get_global_rect().intersection(scroll_rect)
		(
			assert_bool(safe.grow(TOLERANCE_PX).encloses(shown))
			. override_failure_message(label)
			. is_true()
		)
		assert_int(_buttons().size()).is_equal(TutorialStart.ORDER.size())
		var floor_px: float = UiScale.dp(48.0) - TOLERANCE_PX
		for button: Button in _buttons():
			var rect: Rect2 = button.get_global_rect()
			assert_float(rect.size.y).override_failure_message(label).is_greater_equal(floor_px)
			assert_float(rect.size.x).override_failure_message(label).is_less_equal(
				safe.size.x + TOLERANCE_PX
			)
		_close()
		UiScale.clear_override()


func test_a_fresh_save_lists_the_lessons_in_order_and_marks_the_first_next() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	assert_str(_text(_buttons()[0])).is_equal("BASICS   NEXT")
	assert_str(_text(_buttons()[1])).is_equal("STRIKES AND THE SATELLITE")
	assert_str(_text(_buttons()[2])).is_equal("AIRCRAFT AND CARRIERS")
	assert_str(_text(_buttons()[3])).is_equal("REPAIR, SALE AND MINES")
	assert_int(_buttons().size()).is_equal(4)  # BACK is the footer's link, not a column row.


func test_a_finished_lesson_shows_done_in_words_and_the_next_one_moves_on() -> void:
	TutorialDirector.mark_done(&"basics")
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_str(_text(_buttons()[0])).is_equal("BASICS   DONE")
	assert_str(_text(_buttons()[1])).is_equal("STRIKES AND THE SATELLITE   NEXT")
	TutorialDirector.mark_done(&"strikes")
	_screen.refresh()  # What the screen does when it is back on top of the stack.
	assert_str(_text(_buttons()[1])).is_equal("STRIKES AND THE SATELLITE   DONE")
	assert_str(_text(_buttons()[2])).is_equal("AIRCRAFT AND CARRIERS   NEXT")


func test_the_next_lesson_is_scrolled_into_view_when_earlier_ones_are_done() -> void:
	for id: StringName in TutorialStart.ORDER.slice(0, TutorialStart.ORDER.size() - 1):
		TutorialDirector.mark_done(id)
	var profiles: Array[UiMetrics] = [
		_profile_with_window(ScreenSizes.PORTRAIT[0]),
		UiProfiles.notch_design()[&"notch_design_portrait"],
		_profile_with_window(ScreenSizes.LANDSCAPE[0]),
	]
	for profile: UiMetrics in profiles:
		await _open(profile)
		var next: Button = _buttons()[TutorialStart.ORDER.size() - 1]
		var label: String = "%s: %s" % [profile.window_size, _text(next)]
		assert_str(_text(next)).override_failure_message(label).ends_with("NEXT")
		var visible_rect: Rect2 = _screen.scroll.get_global_rect()
		(
			assert_bool(visible_rect.grow(TOLERANCE_PX).encloses(next.get_global_rect()))
			. override_failure_message(label)
			. is_true()
		)
		_close()
		UiScale.clear_override()


func test_a_tap_starts_that_lesson_once_even_when_it_is_done() -> void:
	TutorialDirector.mark_done(&"basics")
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	_buttons()[0].pressed.emit()  # A replay.
	_buttons()[0].pressed.emit()
	_buttons()[2].pressed.emit()
	assert_int(_flow.started.size()).is_equal(1)
	assert_str(String(_flow.started[0].lesson_id)).is_equal("basics")
	assert_bool(_screen.on_back()).is_true()  # Back waits while the lesson starts.
	assert_bool(_buttons()[1].disabled).is_true()
	_flow.release.emit()
	await await_idle_frame()


func test_a_refused_start_warns_and_the_screen_works_again() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	_flow.refuse = ERR_BUSY
	await (
		assert_error(func() -> void: _buttons()[1].pressed.emit())
		. is_push_warning("TutorialScreen: lesson strikes did not start (Busy)")
	)
	assert_bool(_screen.on_back()).is_false()
	assert_bool(_buttons()[1].disabled).is_false()


func test_back_pops_to_the_menu_below_and_the_android_back_is_not_taken() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_bool(_screen.on_back()).is_false()
	assert_int(_stack.depth()).is_equal(2)
	_screen.back_link.pressed.emit()
	await await_idle_frame()
	assert_int(_stack.depth()).is_equal(1)


func test_the_main_menu_and_settings_open_it_through_the_default_route() -> void:
	var routes: MenuRoutes = MenuRoutes.new()
	MenuRoutesDefaults.register(routes)
	assert_bool(routes.has(MenuRoutes.TUTORIAL)).is_true()
	var made: MenuScreen = routes.make(MenuRoutes.TUTORIAL)
	assert_object(made).is_instanceof(TutorialScreen)
	made.free()


func test_an_unpaid_lesson_shows_its_xp_tag_with_the_data_value_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var expected: String = "+%d XP" % Progression.lesson_xp()
		assert_int(Progression.lesson_xp()).is_greater(0)
		for index: int in range(_buttons().size()):
			var button: Button = _buttons()[index]
			var tag: Label = button.get_parent().find_child("XpTag", true, false) as Label
			assert_bool(tag.visible).override_failure_message(label).is_true()
			assert_str(tag.text).override_failure_message(label).is_equal(expected)
			(
				assert_float(button.get_global_rect().size.y)
				. override_failure_message(label)
				. is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
			)
			var rect: Rect2 = button.get_global_rect()
			# The tag is inside the row, at its right end, and clear of the title's room.
			(
				assert_bool(rect.grow(TOLERANCE_PX).encloses(tag.get_global_rect()))
				. override_failure_message(label)
				. is_true()
			)
			assert_float(tag.get_global_rect().end.x).override_failure_message(label).is_less_equal(
				rect.end.x
			)
			# The title stops at least 12 dp before the tag (NS19).
			var title: Label = button.get_parent().find_child("Title", true, false) as Label
			(
				assert_float(tag.get_global_rect().position.x - title.get_global_rect().end.x)
				. override_failure_message(label)
				. is_greater_equal(UiScale.dp(12.0) - TOLERANCE_PX)
			)
			(
				assert_int(tag.get_theme_color(&"font_color").to_rgba32())
				. override_failure_message(label)
				. is_equal(tag.get_theme_color(&"money", &"HudTokens").to_rgba32())
			)
		_close()
		UiScale.clear_override()


func test_a_paid_lesson_loses_its_tag_and_keeps_done() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	var summary: MatchSummary = MatchSummary.for_lesson(&"basics", &"", &"", 0, 0)
	assert_object(Progression.award_match(summary)).is_not_null()
	TutorialDirector.mark_done(&"basics")
	_screen.refresh()
	assert_str(_text(_buttons()[0])).is_equal("BASICS   DONE")
	(
		assert_bool((_buttons()[0].get_parent().find_child("XpTag", true, false) as Label).visible)
		. is_false()
	)
	(
		assert_bool((_buttons()[1].get_parent().find_child("XpTag", true, false) as Label).visible)
		. is_true()
	)


## The lessons never scroll (NS19): at the four floor profiles every lesson is on one page, in
## order, inside the column and 72 dp tall, two columns sideways and one upright; the hint line is
## the footer's.
func test_the_lessons_fit_one_page_at_the_floors() -> void:
	for key: StringName in [
		&"smallest", &"smallest_portrait", &"smallest_cut", &"smallest_cut_portrait"
	]:
		await _open(UiProfiles.smallest_phone()[key])
		var list: PagedList = _screen.find_child("Lessons", true, false) as PagedList
		assert_int(list.pages()).override_failure_message(key).is_equal(1)
		assert_bool(_screen.pager.visible).override_failure_message(key).is_false()
		var upright: bool = key.ends_with("portrait")
		assert_int(list.columns()).override_failure_message(key).is_equal(1 if upright else 2)
		var column: Rect2 = _screen.column.get_global_rect().grow(TOLERANCE_PX)
		for button: Button in _buttons():
			assert_bool(button.is_visible_in_tree()).override_failure_message(key).is_true()
			var rect: Rect2 = button.get_global_rect()
			assert_bool(column.encloses(rect)).override_failure_message(key).is_true()
			assert_float(rect.size.y).override_failure_message(key).is_equal_approx(
				UiScale.dp(TutorialScreen.ROW_DP), 1.0
			)
			var row: Node = button.get_parent()
			var tag: Label = row.find_child("XpTag", true, false) as Label
			var title: Label = row.find_child("Title", true, false) as Label
			(
				assert_float(tag.get_global_rect().position.x - title.get_global_rect().end.x)
				. override_failure_message("%s %s" % [key, title.text])
				. is_greater_equal(UiScale.dp(12.0) - TOLERANCE_PX)
			)
		assert_str(_screen.hint_label.text).is_equal(TutorialScreen.HINT)
		_close()
		UiScale.clear_override()


func _open(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	add_child(_menu)
	await await_idle_frame()
	_stack.push(MenuScreen.new())  # A root to pop back to.
	await await_idle_frame()
	_flow = auto_free(FakeFlow.new())
	add_child(_flow)
	_screen = TutorialScreen.new()
	_screen.flow = _flow
	_stack.push(_screen)
	await await_idle_frame()
	await await_idle_frame()


func _close() -> void:
	remove_child(_menu)
	_menu.free()
	_menu = null


## The lesson rows' buttons, in order (each row stands on the screen's `PagedList`, NS19).
func _buttons() -> Array[Button]:
	var found: Array[Button] = []
	var list: Node = _screen.find_child("Lessons", true, false)
	for child: Node in list.get_children() if list != null else []:
		var button: Button = child.get_node_or_null("Button") as Button
		if button != null:
			found.append(button)
	return found


## A row as it reads: its title, and its mark after three spaces when it has one.
func _text(button: Button) -> String:
	var row: Node = button.get_parent()
	var title: String = (row.find_child("Title", true, false) as Label).text
	var mark: String = (row.find_child("State", true, false) as Label).text
	return title if mark.is_empty() else "%s   %s" % [title, mark]


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null
