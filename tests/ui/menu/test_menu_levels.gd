extends GdUnitTestSuite
## `MenuLevel` and its two levels, PLAY and MORE (plan row NS10): every item routes where the plan
## says, a back goes up to the main menu, the items fit at the floor phones, a level with more rows
## than the room pages instead of scrolling, and the hint lines follow the data.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const MissionFixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const TOLERANCE_PX: float = 0.5

const ManyRows: GDScript = preload("res://tests/ui/menu/support/many_rows_level.gd")
const Marker: GDScript = preload("res://tests/ui/menu/support/marker_screen.gd")

var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _main: MainMenu
var _save: Node
var _progression: Node
var _routes: MenuRoutes
var _ad_harness: AdServiceHarness
var _ads: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_dir = "user://test_menu_levels_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = (load(SAVE_SCRIPT) as GDScript).new()
	_save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = (load(SERVICE_SCRIPT) as GDScript).new()
	_progression.call("bind", _save, null, null, MissionFixture.catalog(6))
	_routes = MenuRoutes.new()
	_ad_harness = AdServiceHarness.new()
	_ads = _ad_harness.make(false)  # No consent: no banner.


func after_test() -> void:
	UiScale.clear_override()
	_close()
	for node: Node in [_save, _progression, _ads]:
		if is_instance_valid(node):
			node.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)
	_ad_harness.dispose()


func test_play_lists_missions_skirmish_and_tutorial_with_their_hint_lines() -> void:
	var play: PlayLevel = await _open_level(PlayLevel.new()) as PlayLevel
	var words: Array[String] = []
	for row: MenuRowButton in play.items:
		words.append(row.word)
	assert_array(words).is_equal(["MISSIONS", "SKIRMISH", "TUTORIAL"])
	assert_str(play.items[0].hint).is_equal("0 / 12 done")
	assert_str(play.items[1].hint).is_equal("You against the computer")
	assert_str(play.items[2].hint).is_equal("%d lessons" % TutorialStart.ORDER.size())
	assert_str(play.items[0].theme_type_variation).is_equal("MenuRowOn")
	assert_float(play.items[0].get_global_rect().size.y).is_greater_equal(
		UiScale.dp(MenuRowButton.HINT_DP) - TOLERANCE_PX
	)


func test_play_hides_missions_without_a_catalog() -> void:
	_progression.call("bind", _save, null, null, MissionFixture.catalog(0))
	var empty: PlayLevel = await _open_level(PlayLevel.new()) as PlayLevel
	assert_int(empty.items.size()).is_equal(2)
	assert_str(empty.items[0].word).is_equal("SKIRMISH")


func test_more_lists_rank_how_to_play_and_credits_and_no_settings() -> void:
	var more: MoreLevel = await _open_level(MoreLevel.new()) as MoreLevel
	var words: Array[String] = []
	for row: MenuRowButton in more.items:
		words.append(row.text)
	assert_array(words).is_equal(["RANK · RECRUIT", "HOW TO PLAY", "CREDITS & LICENCES"])
	for row: MenuRowButton in more.items:
		assert_str(row.route).is_not_equal(MenuRoutes.SETTINGS)  # P897: on the main menu.


func test_every_item_of_play_routes_where_the_plan_says() -> void:
	var play: PlayLevel = await _open_level(PlayLevel.new()) as PlayLevel
	var routes: Array[StringName] = await _press_each(play)
	assert_array(routes).is_equal([MenuRoutes.MISSIONS, MenuRoutes.SKIRMISH, MenuRoutes.TUTORIAL])


func test_every_item_of_more_routes_where_the_plan_says() -> void:
	var more: MoreLevel = await _open_level(MoreLevel.new()) as MoreLevel
	var routes: Array[StringName] = await _press_each(more)
	assert_array(routes).is_equal([MenuRoutes.RANK, MenuRoutes.HOW_TO_PLAY, MenuRoutes.LICENCES])


func test_main_menu_items_open_the_levels_and_back_returns_to_the_main_menu() -> void:
	MenuRoutesDefaults.register(_routes)
	await _open_main()
	for item: MenuRowButton in [_main._play, _main._more]:
		item.pressed.emit()
		await await_idle_frame()
		var level: MenuLevel = _stack.current() as MenuLevel
		assert_object(level).is_not_null()
		assert_str(level.back_link.text).is_equal("MAIN MENU")
		level.back_link.pressed.emit()
		await await_idle_frame()
		assert_object(_stack.current()).is_same(_main)


## P897: SETTINGS opens from the main menu, and its back link returns there.
func test_settings_opens_from_the_main_menu_and_back_returns_to_it() -> void:
	MenuRoutesDefaults.register(_routes)
	await _open_main()
	_main._settings.pressed.emit()
	for _frame: int in range(3):
		await await_idle_frame()
	var settings: SettingsScreen = _stack.current() as SettingsScreen
	assert_object(settings).is_not_null()
	assert_str(settings.back_link.text).is_equal("MAIN MENU")
	settings.back_link.pressed.emit()
	await await_idle_frame()
	assert_object(_stack.current()).is_same(_main)


func test_a_screen_over_a_level_names_the_level_in_its_back_link() -> void:
	var more: MoreLevel = await _open_level(MoreLevel.new()) as MoreLevel
	more.items[1].pressed.emit()
	await await_idle_frame()
	assert_str((_stack.current() as MenuScreen).back_link.text).is_equal("MORE")


func test_a_route_nobody_registered_leaves_its_row_disabled() -> void:
	var more: MoreLevel = MoreLevel.new()
	more.progression = _progression
	more.routes = _routes
	await _push(more)
	assert_bool(more.items[0].disabled).is_true()
	_routes.register(MenuRoutes.RANK, Marker.new)
	assert_bool(more.items[0].disabled).is_false()


func test_the_levels_fit_at_the_smallest_phones_without_a_pager() -> void:
	var phones: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile_name: StringName in phones:
		for index: int in 2:
			UiScale.set_override(phones[profile_name])
			get_window().size = phones[profile_name].window_size
			var made: MenuLevel = PlayLevel.new() if index == 0 else MoreLevel.new()
			var level: MenuLevel = await _open_level(made)
			var label: String = "%s %d" % [profile_name, index]
			assert_int(level.list.pages()).override_failure_message(label).is_equal(1)
			assert_bool(level.pager.visible).override_failure_message(label).is_false()
			(
				assert_float(level.column.get_combined_minimum_size().y)
				. override_failure_message(label)
				. is_less_equal(level.scroll.size.y + TOLERANCE_PX)
			)
			var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
			for row: MenuRowButton in level.items:
				(
					assert_bool(safe.encloses(row.get_global_rect()))
					. override_failure_message(label)
					. is_true()
				)
			_close()
			UiScale.clear_override()


func test_more_rows_than_the_room_holds_page_instead_of_scrolling() -> void:
	var phone: UiMetrics = UiProfiles.smallest_phone()[&"smallest"]
	UiScale.set_override(phone)
	get_window().size = phone.window_size
	var many: MenuLevel = ManyRows.new()
	many.routes = _routes
	await _push(many)
	assert_int(many.list.pages()).is_greater(1)
	assert_bool(many.pager.visible).is_true()
	assert_float(many.column.get_combined_minimum_size().y).is_less_equal(
		many.scroll.size.y + TOLERANCE_PX
	)
	var seen: int = 0
	for _page: int in many.list.pages():
		for row: MenuRowButton in many.items:
			seen += 1 if row.visible else 0
		many.page_turn.emit(1)
		await await_idle_frame()
	assert_int(seen).is_equal(9)  # Every row on exactly one page.


func test_a_row_readied_after_it_was_numbered_keeps_its_number() -> void:
	# A row that enters the tree after `MenuLevel._refresh` numbered it (a list that adds rows late).
	var row: MenuRowButton = MenuRowButton.make("LATE", &"nowhere")
	row.show_as(5, false, true)
	add_child(row)
	assert_str(row.number.text).is_equal("05")
	remove_child(row)
	row.free()


func test_the_second_page_numbers_its_rows_on() -> void:
	var phone: UiMetrics = UiProfiles.smallest_phone()[&"smallest"]
	UiScale.set_override(phone)
	get_window().size = phone.window_size
	var many: MenuLevel = ManyRows.new()
	many.routes = _routes
	await _push(many)
	assert_int(many.list.pages()).is_greater(1)
	many.page_turn.emit(1)
	await await_idle_frame()
	var later: int = 0
	for index: int in many.items.size():
		var row: MenuRowButton = many.items[index]
		if row.is_inside_tree() and row.is_visible_in_tree():
			assert_str(row.number.text).override_failure_message(row.word).is_equal(
				"%02d" % (index + 1)
			)
			later += 1
	assert_int(later).is_greater(0)
	assert_bool(many.items[0].is_visible_in_tree()).is_false()  # Page 2, not page 1.


## Presses each row of `level` in turn: it opens a screen on top, which is popped again. Returns
## the routes of the rows.
func _press_each(level: MenuLevel) -> Array[StringName]:
	var routes: Array[StringName] = []
	for row: MenuRowButton in level.items:
		routes.append(row.route)
		assert_bool(row.disabled).is_false()
		var depth: int = _stack.depth()
		row.pressed.emit()
		await await_idle_frame()
		assert_object(_stack.current().get_script()).is_same(Marker)
		assert_int(_stack.depth()).is_equal(depth + 1)
		_stack.pop()
		await await_idle_frame()
	return routes


func _open_level(level: MenuLevel) -> MenuLevel:
	_routes.clear()
	MenuRoutesDefaults.register(_routes)
	for route: StringName in [
		MenuRoutes.MISSIONS,
		MenuRoutes.SKIRMISH,
		MenuRoutes.TUTORIAL,
		MenuRoutes.RANK,
		MenuRoutes.HOW_TO_PLAY,
		MenuRoutes.SETTINGS,
		MenuRoutes.LICENCES
	]:
		_routes.register(route, Marker.new)
	if level is PlayLevel:
		(level as PlayLevel).progression = _progression
	elif level is MoreLevel:
		(level as MoreLevel).progression = _progression
	level.routes = _routes
	await _push(level)
	return level


func _push(level: MenuLevel) -> void:
	if _menu == null:
		await _open_main()
	_stack.push(level)
	for _frame: int in range(3):
		await await_idle_frame()


func _open_main() -> void:
	_main = MainMenu.new()
	_main.routes = _routes
	_main.ad_service = _ads
	_main.resume_check = func() -> bool: return false
	_main.take_notice = func() -> StringName: return &""
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(_main)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
