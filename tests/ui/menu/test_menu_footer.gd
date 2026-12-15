extends GdUnitTestSuite
## P672a and P897: the back link of the sub-screens. P672a put it at the left of the footer bar;
## P897 (Michael, 2026-12-14: at the foot it was missed) moved it to the top bar: above the scroll
## and every row of content, inside the safe rect, outside the scroll so a page scrolled to its
## end still shows it, at least 48 dp, the amber chevron before the name of the screen below
## ("MAIN MENU"), a press pops, and `on_back()` refusals hold. The footer bar shows only while it
## has something (the pager, a hint, START).

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const KINDS: Array[StringName] = [
	&"settings", &"map", &"how_to_play", &"licences", &"tutorial", &"more"
]
const NamedRoot: GDScript = preload("res://tests/ui/menu/support/named_root_screen.gd")
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _root: MenuScreen
var _screen: MenuScreen
var _progression: Node
var _flow: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()
	_progression = FakeRank.new()
	_flow = FakeFlow.new()


func after_test() -> void:
	UiScale.clear_override()
	_close()
	for node: Node in [_progression, _flow]:
		if is_instance_valid(node):
			node.free()
	PrefsRig.end()


func test_the_link_is_on_top_outside_the_scroll_and_48_dp_at_the_six_sizes() -> void:
	for kind: StringName in KINDS:
		for size: Vector2i in ScreenSizes.ALL:
			await _open(kind, _profile_with_window(size))
			var label: String = "%s %s" % [kind, size]
			var link: Button = _screen.back_link
			var in_row: bool = _screen.link_in_title_row()
			(
				assert_bool(_screen.scroll.is_ancestor_of(link))
				. override_failure_message(label)
				. is_equal(in_row)
			)
			assert_bool(_screen.top_bar.visible).override_failure_message(label).is_equal(
				not in_row
			)
			(
				assert_bool(_screen.footer.is_ancestor_of(link))
				. override_failure_message(label)
				. is_false()
			)
			assert_bool(link.is_visible_in_tree()).override_failure_message(label).is_true()
			if not in_row:  # Menus never scroll; a bar link stays put even if one did.
				_screen.scroll.scroll_vertical = 1000000
				await await_idle_frame()
			var rect: Rect2 = link.get_global_rect()
			var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
			assert_bool(safe.encloses(rect)).override_failure_message(label).is_true()
			var floor_px: float = UiScale.dp(48.0) - TOLERANCE_PX
			assert_float(rect.size.y).override_failure_message(label).is_greater_equal(floor_px)
			assert_float(rect.size.x).override_failure_message(label).is_greater_equal(floor_px)
			# Above the content: in the bar, the link ends where the scroll starts, at the top of the
			# safe rect; in a title row (P897), it is in the column's first row, its top the column's.
			if in_row:
				assert_float(rect.position.y).override_failure_message(label).is_less_equal(
					_screen.column.get_global_rect().position.y + TOLERANCE_PX
				)
			else:
				assert_float(rect.end.y).override_failure_message(label).is_less_equal(
					_screen.scroll.get_global_rect().position.y + TOLERANCE_PX
				)
				assert_float(rect.position.y).override_failure_message(label).is_less_equal(
					UiScale.safe_rect_base().position.y + TOLERANCE_PX
				)
			assert_that(link.get_meta(&"ui_cue")).is_equal(&"ui_back")
			_close()
			UiScale.clear_override()


## P897 and P672a: below the floor in a web tab a page may scroll and the web has no back event, so
## where the page scrolls even with the link in its title row the link stays in the fixed top bar,
## never in a row that scrolls away: scrolled to its end, the page still shows it. Skirmish fits at
## web_phone and (row 175) web_phone_small, so there the link stays in the row and the bar adds no
## scroll; a page made taller than the window pins it. The same window in the app shares the row.
func test_below_the_floor_in_a_web_tab_the_link_stays_pinned_over_a_scrolled_page() -> void:
	var web: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	await _open(&"map", web[&"web_phone"])
	await await_idle_frame()
	var fits: VScrollBar = _screen.scroll.get_v_scroll_bar()
	assert_bool(_screen.below_floor()).is_true()
	assert_bool(_screen.link_in_title_row()).is_true()
	assert_float(fits.max_value - fits.page).is_less_equal(TOLERANCE_PX)
	_close()
	UiScale.clear_override()
	await _open(&"map", web[&"web_phone_small"])
	await await_idle_frame()
	var small: VScrollBar = _screen.scroll.get_v_scroll_bar()
	assert_bool(_screen.link_in_title_row()).is_true()
	assert_float(small.max_value - small.page).is_less_equal(TOLERANCE_PX)
	var tall: Control = Control.new()  # A page the window cannot hold: it scrolls even so.
	tall.custom_minimum_size.y = 2000.0
	(_screen as MapSelect)._left.add_child(tall)
	_screen._pin_size = Vector2(-1.0, -1.0)  # Judged once per window size: judge this page again.
	_screen._apply()
	for _frame: int in range(MenuScreen.PIN_FRAMES + 3):
		await await_idle_frame()
	var link: Button = _screen.back_link
	assert_bool(_screen.below_floor()).is_true()
	assert_bool(_screen.link_in_title_row()).is_false()
	assert_bool(_screen.top_bar.visible).is_true()
	assert_bool(_screen.scroll.is_ancestor_of(link)).is_false()
	_screen.scroll.scroll_vertical = 1000000
	await await_idle_frame()
	var rect: Rect2 = link.get_global_rect()
	assert_bool(link.is_visible_in_tree()).is_true()
	assert_bool(UiScale.safe_rect_base().grow(TOLERANCE_PX).encloses(rect)).is_true()
	assert_float(rect.end.y).is_less_equal(
		_screen.scroll.get_global_rect().position.y + TOLERANCE_PX
	)
	_close()
	UiScale.clear_override()
	var app: UiMetrics = UiMetrics.create(
		"Android", 288, 3.0, 912.0 / 720.0, Vector2i(2400, 912), Rect2i()
	)
	await _open(&"map", app)
	await await_idle_frame()
	assert_bool(_screen.link_in_title_row()).is_true()


## P897: the link is the menu's amber, words and chevron, the chevron points back (left) and sits
## inside the link's left margin, before the words.
func test_the_link_and_its_chevron_are_amber_and_the_chevron_points_back() -> void:
	await _open(&"settings", _profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var link: Button = _screen.back_link
	var amber: Color = link.get_theme_color(&"money", &"HudTokens")
	assert_str(link.theme_type_variation).is_equal("MenuBackLink")
	assert_that(link.get_theme_color(&"font_color")).is_equal(amber)
	var chevron: TextureRect = link.get_node("BackChevron") as TextureRect
	assert_bool(chevron.is_visible_in_tree()).is_true()
	assert_bool(chevron.flip_h).is_true()
	assert_that(chevron.modulate).is_equal(amber)
	var margin: float = link.get_theme_stylebox(&"normal").get_margin(SIDE_LEFT)
	assert_float(chevron.get_rect().end.x).is_less_equal(margin + TOLERANCE_PX)
	assert_float(chevron.size.x).is_greater(0.0)


## P897: where the name does not fit beside a title (Skirmish's left pane at 640x360 dp) the link in
## the title row shows its chevron alone, centred in its 48 dp, and its accessible name still says
## where it goes; where it fits (a wider screen) the name shows.
func test_a_link_too_wide_for_its_title_row_shows_the_chevron_alone() -> void:
	await _open(&"map", UiProfiles.smallest_phone()[&"smallest"])
	var link: Button = _screen.back_link
	assert_bool(_screen.link_in_title_row()).is_true()
	assert_str(link.text).is_empty()
	assert_str(link.accessibility_name).is_equal("Back to MAIN MENU")
	var rect: Rect2 = link.get_global_rect()
	assert_float(rect.size.x).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
	assert_float(rect.size.y).is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
	var chevron: Rect2 = (link.get_node("BackChevron") as Control).get_global_rect()
	assert_float(absf(chevron.get_center().x - rect.get_center().x)).is_less_equal(1.0)
	_close()
	UiScale.clear_override()
	var named: int = 0
	for size: Vector2i in ScreenSizes.ALL:
		await _open(&"map", _profile_with_window(size))
		if _screen.link_in_title_row() and _screen.back_link.text == "MAIN MENU":
			named += 1
		_close()
		UiScale.clear_override()
	assert_int(named).is_greater(0)


## P897: the footer bar shows only while it holds something: not on Settings (the link moved up),
## with START on Skirmish, with the hint on the Tutorial list.
func test_the_footer_shows_only_with_something_in_it() -> void:
	var shown: Dictionary[StringName, bool] = {&"settings": false, &"map": true, &"tutorial": true}
	for kind: StringName in shown:
		await _open(kind, _profile_with_window(ScreenSizes.LANDSCAPE[0]))
		assert_bool(_screen.footer.visible).override_failure_message(kind).is_equal(shown[kind])
		_close()
		UiScale.clear_override()


func test_the_label_names_the_screen_below_and_a_press_pops() -> void:
	for kind: StringName in KINDS:
		await _open(kind, _profile_with_window(ScreenSizes.PORTRAIT[0]))
		var words: String = _screen.back_link.text
		# The name, or (P897) the chevron alone where the name does not fit beside a title.
		assert_bool(words in ["MAIN MENU", ""]).override_failure_message(kind).is_true()
		assert_str(_screen.back_link.accessibility_name).override_failure_message(kind).is_equal(
			"Back to MAIN MENU"
		)
		assert_int(_stack.depth()).is_equal(2)
		_screen.back_link.pressed.emit()
		await await_idle_frame()
		assert_int(_stack.depth()).override_failure_message(kind).is_equal(1)
		assert_object(_stack.current()).is_same(_root)
		_close()
		UiScale.clear_override()


func test_the_main_menu_names_itself_and_a_screen_without_a_below_reads_back() -> void:
	var main: MainMenu = auto_free(MainMenu.new())
	assert_str(main.screen_name()).is_equal("MAIN MENU")
	await _open(&"settings", _profile_with_window(ScreenSizes.LANDSCAPE[0]), false)
	assert_str(_screen.back_link.text).is_equal("BACK")  # Over the pause menu: nothing below.


func test_a_section_and_a_licence_text_name_their_list_and_go_back_to_it() -> void:
	await _open(&"how_to_play", _profile_with_window(ScreenSizes.PORTRAIT[0]))
	var how: HowToPlayScreen = _screen as HowToPlayScreen
	for _level: int in 2:  # The first group, then its first section.
		for node: Node in how.column.find_children("*", "Button", true, false):
			if node.is_visible_in_tree():
				(node as Button).pressed.emit()
				break
		await await_idle_frame()
		await await_idle_frame()
	assert_object(how.open_section).is_not_null()
	assert_str(how.back_link.text).is_equal("CONTROLS")
	how.back_link.pressed.emit()
	await await_idle_frame()
	assert_object(how.open_section).is_null()
	assert_str(how.back_link.text).is_equal("HOW TO PLAY")
	how.back_link.pressed.emit()
	await await_idle_frame()
	assert_int(_stack.depth()).is_equal(2)
	assert_str(how.back_link.text).is_equal("MAIN MENU")
	_close()
	await _open(&"licences", _profile_with_window(ScreenSizes.PORTRAIT[0]))
	var licences: LicencesScreen = _screen as LicencesScreen
	for node: Node in licences.column.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.get_parent() != licences.tabs:
			(node as Button).pressed.emit()
			break
	await await_idle_frame()
	assert_object(licences.open_entry).is_not_null()
	assert_str(licences.back_link.text).is_equal("CREDITS")  # The first tab is CREDITS.
	licences.back_link.pressed.emit()
	await await_idle_frame()
	assert_object(licences.open_entry).is_null()
	assert_int(_stack.depth()).is_equal(2)


func test_the_link_does_nothing_while_the_match_starts() -> void:
	await _open(&"map", _profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var map: MapSelect = _screen as MapSelect
	map._start.pressed.emit()
	map.back_link.pressed.emit()
	await await_idle_frame()
	assert_int(_stack.depth()).is_equal(2)
	_flow.release.emit()
	await await_idle_frame()


func _open(kind: StringName, profile: UiMetrics, with_root: bool = true) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	if with_root:
		_root = NamedRoot.new()
		_stack.push(_root)
		await await_idle_frame()
	_screen = _make(kind)
	_stack.push(_screen)
	for _frame: int in range(4):
		await await_idle_frame()


func _make(kind: StringName) -> MenuScreen:
	var screen: MenuScreen = _make_level(kind)
	if screen != null:
		return screen
	match kind:
		&"settings":
			var settings: SettingsScreen = SettingsScreen.new()
			settings.routes = MenuRoutes.new()
			settings.dev_enabled = func() -> bool: return false
			settings.in_match = func() -> bool: return false
			return settings
		&"map":
			var map: MapSelect = MapSelect.new()
			map.progression = _progression
			map.flow = _flow
			map.catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
			return map
		&"how_to_play":
			return HowToPlayScreen.new()
		&"licences":
			return LicencesScreen.new()
	return TutorialScreen.new()


## MORE, which reads the fake progression (Rank has its own suite: it needs a bound save).
func _make_level(kind: StringName) -> MenuScreen:
	if kind == &"more":
		var more: MoreLevel = MoreLevel.new()
		more.progression = _progression
		more.routes = MenuRoutes.new()
		return more
	return null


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
