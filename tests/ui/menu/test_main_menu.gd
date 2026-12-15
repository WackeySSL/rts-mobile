extends GdUnitTestSuite
## The main menu (plan P524) at the six sizes of ADR 0015 section 6: inside the safe area, touch
## targets of 48 dp or more, the start-page banner band lined up with the banner, the slot 0 tall
## without a banner, Continue only with a resume file, the
## buttons through the route table, and the quit question at the root.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const AdBandAsserts: GDScript = preload("res://tests/ui/support/ad_band_asserts.gd")
const TOLERANCE_PX: float = 0.5
const VERSION_KEY: String = "application/config/version"

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = false
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _main: MainMenu
var _ads: Node
var _harness: RefCounted
var _routes: MenuRoutes
var _resume: Array[bool] = [false]
var _notice: Array[StringName] = [&""]
var _quits: Array[int] = [0]
var _version_before: Variant


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_quit_on_go_back_before = get_tree().quit_on_go_back
	_dir = "user://test_main_menu_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_routes = MenuRoutes.new()
	_resume[0] = false
	_notice[0] = &""
	_quits[0] = 0
	_version_before = (
		ProjectSettings.get_setting(VERSION_KEY)
		if ProjectSettings.has_setting(VERSION_KEY)
		else null
	)


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	UiScale.clear_override()
	_close()
	MenuRoutes.shared.clear()
	ProjectSettings.set_setting(VERSION_KEY, _version_before)
	for node: Node in [_ads]:
		if is_instance_valid(node):
			node.free()
	if _harness != null:
		_harness.dispose()
		_harness = null
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


func test_everything_fits_inside_the_safe_area_with_48_dp_targets_at_the_six_sizes() -> void:
	_resume[0] = true
	_routes.register(MenuRoutes.PLAY, MenuScreen.new)
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size), true)
		var label: String = str(size)
		var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
		(
			assert_bool(safe.encloses(_main.column.get_global_rect()))
			. override_failure_message(label)
			. is_true()
		)
		(
			assert_bool(safe.encloses(_main.scroll.get_global_rect()))
			. override_failure_message(label)
			. is_true()
		)
		(
			assert_float(_main.column.get_combined_minimum_size().y)
			. override_failure_message(label)
			. is_less_equal(_main.scroll.size.y + TOLERANCE_PX)
		)
		assert_int(_main.items().size()).override_failure_message(label).is_equal(4)
		for button: Button in _main.items():
			(
				assert_float(button.get_global_rect().size.y)
				. override_failure_message(label)
				. is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
			)
		_close()
		UiScale.clear_override()


func test_the_band_lines_up_on_the_start_page_and_the_slot_is_tall_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size), true)
		var label: String = str(size)
		var band: AdBannerBand = _main.slot.get_child(0) as AdBannerBand
		assert_bool(band.start_page).is_true()
		assert_float(band.gap_dp()).is_equal(16.0)
		assert_float(_main.slot.size.y).override_failure_message(label).is_equal_approx(
			band.reserved_px(), 1.0
		)
		assert_float(_main.slot.size.y).override_failure_message(label).is_greater(0.0)
		AdBandAsserts.assert_lines_up(self, band, _ads, _main.scroll, band.gap_dp(), label)
		_close()
		UiScale.clear_override()


func test_the_slot_is_0_tall_without_a_banner() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]), false)
	assert_bool(_main.slot.has_band()).is_true()
	assert_float(_main.slot.size.y).is_equal_approx(0.0, 0.01)
	assert_float(_main.slot.get_global_rect().end.y).is_equal_approx(
		UiScale.safe_rect_base().end.y, TOLERANCE_PX
	)


func test_continue_shows_only_with_a_resume_file() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	var shown: Callable = func() -> bool: return _main._continue.visible
	assert_bool(shown.call()).is_false()
	_resume[0] = true
	_stack.push(MenuScreen.new())  # Covered, then back: the menu looks again.
	await await_idle_frame()
	_stack.pop()
	await await_idle_frame()
	assert_bool(shown.call()).is_true()


func test_a_failed_restore_leaves_a_notice_on_the_menu() -> void:
	_notice[0] = MainMenuText.RESTORE_FAILED
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	var texts: Array[String] = []
	_collect(_main, texts)
	assert_array(texts).contains([MainMenuText.ENGLISH[MainMenuText.RESTORE_FAILED]])


func test_back_at_the_root_asks_the_quit_question() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]), false)
	_stack.back()
	assert_bool(_stack.is_asking_to_quit()).is_true()
	assert_int(_quits[0]).is_equal(0)


func test_the_title_the_sides_and_the_tagline_show() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	var texts: Array[String] = []
	_collect(_main.column, texts)
	assert_array(texts).contains(
		["TREADLINE", "OIL AND GAS AGAINST WIND AND SUN. CHOOSE YOUR SIDE."]
	)
	assert_array(texts).contains(["IRONWARD", "FACET"])


## `consent`: the fake ad service has consent, so the banner shows (false: no banner).
func test_the_version_line_shows_the_version_or_only_the_copyright() -> void:
	ProjectSettings.set_setting(VERSION_KEY, "1.2.3")
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	var texts: Array[String] = []
	_collect(_main.column, texts)
	assert_array(texts).contains(["v1.2.3 · © AppCode ApS"])
	_close()
	ProjectSettings.set_setting(VERSION_KEY, "")
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	texts.clear()
	_collect(_main.column, texts)
	assert_array(texts).contains(["© AppCode ApS"])
	assert_bool(texts.any(func(text: String) -> bool: return text.contains(" · "))).is_false()


func _open(profile: UiMetrics, consent: bool) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	if _harness == null:
		_harness = (load("res://tests/ads/ad_service_harness.gd") as GDScript).new()
		_ads = _harness.make(consent)
		_ads.fake_auto_close = false  # The strip stays, so the band can be lined up with it.
		add_child(_ads)
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.quit_handler = func() -> void: _quits[0] += 1
	_main = MainMenu.new()
	_main.routes = _routes
	_main.ad_service = _ads
	_main.resume_check = func() -> bool: return _resume[0]
	_main.take_notice = func() -> StringName: return _notice[0]
	_stack.push(_main)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _buttons() -> Array[MenuRowButton]:
	return _main.items()


func _collect(node: Node, into: Array[String]) -> void:
	if node is Label:
		into.append((node as Label).text)
	for child: Node in node.get_children():
		_collect(child, into)


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	assert_bool(false).override_failure_message("no profile for %s" % size).is_true()
	return null


func _label_texts() -> Array[String]:
	var texts: Array[String] = []
	_collect(_main.column, texts)
	return texts


func _all_of(node: Node, type: Variant) -> Array[Node]:
	var found: Array[Node] = []
	for child: Node in node.get_children():
		if is_instance_of(child, type):
			found.append(child)
		found.append_array(_all_of(child, type))
	return found


func test_there_is_no_profile_line_and_no_footer_bar_without_the_web_chip() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _open(_profile_with_window(size), false)
		for text: String in _label_texts():
			assert_bool(text.begins_with("COMMANDER") or text.ends_with(" XP")).is_false()
		assert_bool(_main.footer.visible).override_failure_message(str(size)).is_false()
		for button: Node in _all_of(_main, Button):
			assert_bool((button as Button).text.begins_with("COMMANDER")).is_false()
		_close()
		UiScale.clear_override()


func test_two_panes_start_the_items_level_with_the_tagline_and_one_pane_does_not() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size), false)
		var label: String = str(size)
		var tagline: Control = _main._head.get_child(1) as Control
		var rows_top: float = _main.items()[0].get_global_rect().position.y
		if _main._two:
			assert_float(rows_top).override_failure_message(label).is_equal_approx(
				tagline.get_global_rect().position.y, 1.0
			)
			assert_float(rows_top).override_failure_message(label).is_greater_equal(
				_main._title.get_global_rect().end.y - TOLERANCE_PX
			)
		else:
			assert_float(rows_top).override_failure_message(label).is_greater_equal(
				_main._head.get_global_rect().end.y - TOLERANCE_PX
			)
		_close()
		UiScale.clear_override()


func test_the_items_are_continue_play_more_settings_and_continue_shows_only_with_a_file() -> void:
	_resume[0] = true
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	assert_array(_words()).is_equal(["CONTINUE", "PLAY", "MORE", "SETTINGS"])
	assert_array(_numbers()).is_equal(["01", "02", "03", "04"])
	assert_str(_main.items()[0].theme_type_variation).is_equal("MenuRowOn")
	_resume[0] = false
	_main._refresh()
	assert_array(_words()).is_equal(["PLAY", "MORE", "SETTINGS"])
	assert_array(_numbers()).is_equal(["01", "02", "03"])
	assert_str(_main._settings.route).is_equal(MenuRoutes.SETTINGS)
	assert_str(_main._settings.theme_type_variation).is_equal("MenuRow")  # Same row style.
	assert_str(_main._play.theme_type_variation).is_equal("MenuRowOn")
	assert_array(_all_of(_main.column, ProgressBar)).is_empty()  # No XP bar on the front page.


func test_the_panes_stand_side_by_side_only_where_the_measured_width_holds_them() -> void:
	var two: int = 0
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size), false)
		var fits: bool = _main.column_room_px() >= UiScale.dp(MainMenu.PANES_DP)
		two += 1 if fits else 0
		var head: Rect2 = _main._head.get_global_rect()
		var rows: Rect2 = _main._rows.get_global_rect()
		var beside: bool = rows.position.x >= head.end.x - TOLERANCE_PX
		assert_bool(beside).override_failure_message(str(size)).is_equal(fits)
		assert_bool(_main._version.get_parent() == _main._head).is_equal(fits)
		_close()
		UiScale.clear_override()
	assert_int(two).is_greater(0)
	assert_int(two).is_less(ScreenSizes.ALL.size())


func test_the_smallest_phone_has_two_panes_sideways_and_one_column_upright() -> void:
	var phones: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile_name: StringName in phones:
		await _open(phones[profile_name], true)
		var head: Rect2 = _main._head.get_global_rect()
		var rows: Rect2 = _main._rows.get_global_rect()
		var sideways: bool = not UiScale.is_portrait_size(phones[profile_name].window_size)
		(
			assert_bool(rows.position.x >= head.end.x - TOLERANCE_PX)
			. override_failure_message(str(profile_name))
			. is_equal(sideways)
		)
		_close()
		UiScale.clear_override()


func test_a_route_nobody_registered_is_disabled_and_a_registered_one_opens() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	for button: MenuRowButton in _buttons():
		assert_bool(button.disabled).is_true()
	_routes.register(MenuRoutes.PLAY, MenuScreen.new)
	var play: MenuRowButton = _main._play
	assert_bool(play.disabled).is_false()
	assert_bool(play.arrow.visible).is_true()
	_routes.clear()
	assert_bool(play.disabled).is_true()
	_routes.register(MenuRoutes.PLAY, MenuScreen.new)
	play.pressed.emit()
	await await_idle_frame()
	assert_int(_stack.depth()).is_equal(2)
	assert_object(_stack.current()).is_not_same(_main)


func test_the_banner_gap_is_16_dp_and_the_items_stay_clear_of_the_band() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]), true)
	var band: AdBannerBand = _main.slot.get_child(0) as AdBannerBand
	assert_float(band.gap_dp()).is_equal(16.0)
	var last: Rect2 = _main.items()[-1].get_global_rect()
	assert_float(band.get_global_rect().position.y - last.end.y).is_greater_equal(
		UiScale.dp(16.0) - TOLERANCE_PX
	)


func _words() -> Array[String]:
	var out: Array[String] = []
	for item: MenuRowButton in _main.items():
		out.append(item.text)
	return out


func _numbers() -> Array[String]:
	var out: Array[String] = []
	for item: MenuRowButton in _main.items():
		out.append(item.number.text)
	return out
