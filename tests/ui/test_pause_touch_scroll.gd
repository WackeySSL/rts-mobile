extends GdUnitTestSuite
## Only the top screen scrolls (the pause menu under its Settings overlay): a finger drag on the
## Settings overlay moves that overlay's page and never the pause frame's page behind it; a menu
## on its own still scrolls; closing Settings gives the drag back to the pause frame. The touches
## are real events pushed into the window, at the six sizes of ADR 0015.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const SWIPE_DP: float = 120.0
const SWIPE_STEPS: int = 8
const LONG_ROWS: int = 40
const TALL_PX: float = 4000.0

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = true
var _main: Node
var _menu: PauseMenu
var _state: HudState
var _rows: int = LONG_ROWS


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	_quit_on_go_back_before = get_tree().quit_on_go_back
	_rows = LONG_ROWS


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_only_the_settings_overlay_scrolls_over_the_pause_menu() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open_pause(size)
		await _open_settings()
		var top: ScrollContainer = _overlay_scroll()
		var under: ScrollContainer = _pause_scroll()
		await _swipe(top.get_global_rect().get_center())
		var why: String = str(size)
		assert_int(top.scroll_vertical).override_failure_message(why).is_greater(0)
		assert_int(under.scroll_vertical).override_failure_message(why).is_equal(0)
		_close_main()


## A Settings page that fits has nothing to scroll, and the page under it must not take its drag.
func test_a_settings_page_that_fits_does_not_pass_the_drag_to_the_pause_frame() -> void:
	_rows = 1
	for size: Vector2i in ScreenSizes.ALL:
		await _open_pause(size)
		await _open_settings()
		var top: ScrollContainer = _overlay_scroll()
		await _swipe(top.get_global_rect().get_center())
		var why: String = str(size)
		assert_int(top.scroll_vertical).override_failure_message(why).is_equal(0)
		assert_int(_pause_scroll().scroll_vertical).override_failure_message(why).is_equal(0)
		_close_main()


func test_the_pause_frame_scrolls_on_its_own_and_again_after_settings_closes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open_pause(size)
		var under: ScrollContainer = _pause_scroll()
		var why: String = str(size)
		await _swipe(under.get_global_rect().get_center())
		assert_int(under.scroll_vertical).override_failure_message(why).is_greater(0)
		under.scroll_vertical = 0
		await _open_settings()
		await _swipe(_overlay_scroll().get_global_rect().get_center())
		assert_int(under.scroll_vertical).override_failure_message(why).is_equal(0)
		await _close_settings()
		await _swipe(under.get_global_rect().get_center())
		assert_int(under.scroll_vertical).override_failure_message(why).is_greater(0)
		_close_main()


func _open_pause(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	_main = await MatchRig.open(self)
	_menu = _main.get_node("Hud/PauseMenu")
	_state = (_main.get_node("Hud/HudStateFeed") as HudStateFeed).state
	_menu.routes = MenuRoutes.new()
	_menu.routes.register(MenuRoutes.SETTINGS, _make_settings)
	var filler: Control = Control.new()  # The pause page is tall enough to scroll at every size.
	filler.custom_minimum_size = Vector2(0.0, TALL_PX)
	_menu.column.add_child(filler)
	_state.open(HudState.Unfold.PAUSE)
	await await_idle_frame()
	await await_idle_frame()


func _make_settings() -> MenuScreen:
	var screen: MenuScreen = MenuScreen.new()
	screen.ready.connect(
		func() -> void:
			for row: int in _rows:
				screen.add_button("ROW %d" % row, func() -> void: pass)
	)
	return screen


func _open_settings() -> void:
	(_menu.find_child("SettingsButton", true, false) as Button).pressed.emit()
	await await_idle_frame()
	await await_idle_frame()
	await await_idle_frame()


func _close_settings() -> void:
	var overlay: MenuStack = _menu.find_child("HelpOverlay", true, false) as MenuStack
	overlay.pop()
	await await_idle_frame()
	await await_idle_frame()


func _overlay_scroll() -> ScrollContainer:
	var overlay: MenuStack = _menu.find_child("HelpOverlay", true, false) as MenuStack
	return overlay.current().scroll


func _pause_scroll() -> ScrollContainer:
	return _menu.find_children("*", "TouchScroll", true, false)[0] as ScrollContainer


func _close_main() -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
		_main = null
	UiScale.clear_override()


## One finger: press at `from` (window px), move up by `SWIPE_DP` in steps and release.
func _swipe(from: Vector2) -> void:
	var vp: Viewport = get_window()
	var to: Vector2 = from + Vector2(0.0, -UiScale.dp(SWIPE_DP))
	TouchEvents.press(vp, 0, from)
	await await_idle_frame()
	for i: int in range(1, SWIPE_STEPS + 1):
		TouchEvents.drag(vp, 0, from.lerp(to, float(i) / SWIPE_STEPS), (to - from) / SWIPE_STEPS)
		await await_idle_frame()
	TouchEvents.release(vp, 0, to)
	await await_idle_frame()
