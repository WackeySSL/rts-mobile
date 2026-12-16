extends GdUnitTestSuite
## NS22's look pass (Michael, 2026-12-16): a confirm dialog is an opaque plate with a wider inner
## margin than the menus' plate, so the pause menu shows nothing through it; a menu's footer row
## ends where a full-width column's rows end (the room's right edge less the scroll bar's share), so
## a right-aligned hint lines up with them; and a tablet-class screen (the safe rect's short side at
## least `MenuScreen.TABLET_DP`) centres a column narrower than its room, while a phone keeps it at
## the left as before, at both floors and the six sizes. The result screen's wrapped goal lines are
## test_mission_result's and test_mission_result_fits'.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const NamedRoot: GDScript = preload("res://tests/ui/menu/support/named_root_screen.gd")
const TOLERANCE_PX: float = 1.0
const PHONES: Array[StringName] = [
	&"android_6in", &"android_6in_portrait", &"web_phone", &"web_phone_portrait", &"web_phone_small"
]
const TABLETS: Array[StringName] = [&"desktop", &"web_tablet"]

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _screen: MenuScreen


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()


func after_test() -> void:
	UiScale.clear_override()
	_close()
	PrefsRig.end()


func test_a_confirm_dialog_is_an_opaque_plate_with_a_wider_margin() -> void:
	var dialog: ConfirmDialog = auto_free(ConfirmDialog.new())
	dialog.theme = load("res://game/ui/theme.tres") as Theme  # As the menu and the HUD carry it.
	dialog.question = "QUIT?"
	add_child(dialog)
	await await_idle_frame()
	assert_str(String(dialog.panel.theme_type_variation)).is_equal("ConfirmPanel")
	var plate: StyleBoxFlat = dialog.panel.get_theme_stylebox(&"panel") as StyleBoxFlat
	assert_float(plate.bg_color.a).is_equal(1.0)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_float(plate.get_margin(side)).is_greater_equal(16.0)
	var menu_plate: StyleBoxFlat = (
		dialog.panel.get_theme_stylebox(&"panel", &"HudPanel") as StyleBoxFlat
	)
	assert_float(menu_plate.bg_color.a).is_less(1.0)  # The pause menu's own plate is unchanged.
	assert_float(menu_plate.get_margin(SIDE_LEFT)).is_less(plate.get_margin(SIDE_LEFT))


func test_the_footer_row_ends_where_the_rows_end() -> void:
	var profiles: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	var sizes: Array[UiMetrics] = [profiles[&"smallest"], profiles[&"smallest_portrait"]]
	for size: Vector2i in ScreenSizes.ALL:
		sizes.append(_profile_with_window(size))
	for profile: UiMetrics in sizes:
		await _open(profile)
		var why: String = str(profile.window_size)
		var room: Rect2 = _screen.column.get_parent_control().get_global_rect()
		var bar: float = _screen.scroll.get_v_scroll_bar().get_combined_minimum_size().x
		var rows_end: float = room.end.x - bar  # Where a full-width column's rows end.
		var row: Rect2 = _screen.footer_row.get_global_rect()
		assert_bool(_screen.hint_label.is_visible_in_tree()).override_failure_message(why).is_true()
		assert_float(row.end.x).override_failure_message(why).is_equal_approx(
			rows_end, TOLERANCE_PX
		)
		assert_float(_screen.hint_label.get_global_rect().end.x).is_less_equal(
			rows_end + TOLERANCE_PX
		)
		_close()


func test_a_tablet_centres_a_narrow_column_and_a_phone_keeps_it_left() -> void:
	for profile_name: StringName in TABLETS:
		await _open(UiProfiles.by_name(profile_name), true)
		var why: String = String(profile_name)
		var room: Rect2 = _screen.column.get_parent_control().get_global_rect()
		var column: Rect2 = _screen.column.get_global_rect()
		assert_float(column.size.x).override_failure_message(why).is_less(room.size.x - 2.0)
		(
			assert_float(column.position.x - room.position.x)
			. override_failure_message(why)
			. is_equal_approx(room.end.x - column.end.x, TOLERANCE_PX)
		)
		_close()
	var phones: Array[UiMetrics] = []
	for profile_name: StringName in PHONES:
		phones.append(UiProfiles.by_name(profile_name))
	for floor_profile: UiMetrics in UiProfiles.smallest_phone().values():
		phones.append(floor_profile)
	for profile: UiMetrics in phones:
		await _open(profile, true)
		var why: String = str(profile.window_size)
		var room: Rect2 = _screen.column.get_parent_control().get_global_rect()
		assert_int(_screen.column.size_flags_horizontal).override_failure_message(why).is_equal(
			Control.SIZE_SHRINK_BEGIN
		)
		(
			assert_float(_screen.column.get_global_rect().position.x)
			. override_failure_message(why)
			. is_equal_approx(room.position.x, TOLERANCE_PX)
		)
		_close()


## The Tutorial list (a footer hint), or with `settings` Settings (a capped column).
func _open(profile: UiMetrics, settings: bool = false) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(NamedRoot.new())
	await await_idle_frame()
	if settings:
		var screen: SettingsScreen = SettingsScreen.new()
		screen.routes = MenuRoutes.new()
		screen.dev_enabled = func() -> bool: return false
		screen.in_match = func() -> bool: return false
		_screen = screen
	else:
		_screen = TutorialScreen.new()
	_stack.push(_screen)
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
	return null
