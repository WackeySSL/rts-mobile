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
const STRIP_MIN_PX: float = 8.0

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = true
var _main: Node
var _menu: PauseMenu
var _state: HudState
var _rows: int = LONG_ROWS
var _real_settings: bool = false
var _stack: MenuStack


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	_quit_on_go_back_before = get_tree().quit_on_go_back
	_rows = LONG_ROWS
	_real_settings = false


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


## The case a phone hits: upright, the pause page reaches a little past the Settings page, so a
## finger that starts in that strip is outside the Settings scroll and inside the pause scroll. It
## must not move the pause page behind the overlay (it is seen after Back). Since P897 the strip
## lies above the Settings page (its back link bar) when none is left below it.
func test_a_drag_in_the_strip_below_the_settings_page_leaves_the_pause_page_alone() -> void:
	_real_settings = true
	var tried: int = 0
	for size: Vector2i in ScreenSizes.PORTRAIT:
		await _open_pause(size)
		await _open_settings()
		var under: ScrollContainer = _pause_scroll()
		var top_rect: Rect2 = _overlay_scroll().get_global_rect()
		var under_rect: Rect2 = under.get_global_rect()
		var strip: float = under_rect.end.y - top_rect.end.y
		var finger: Vector2 = Vector2(under_rect.get_center().x, top_rect.end.y + strip / 2.0)
		if strip < STRIP_MIN_PX:
			strip = top_rect.position.y - under_rect.position.y
			finger.y = under_rect.position.y + strip / 2.0
		if strip < STRIP_MIN_PX or not under_rect.has_point(finger) or top_rect.has_point(finger):
			_close_main()
			continue
		var bar: VScrollBar = under.get_v_scroll_bar()
		var parked: int = int((bar.max_value - bar.page) / 2.0)
		if parked < 1:
			_close_main()
			continue
		under.scroll_vertical = parked
		tried += 1
		await await_idle_frame()
		assert_int(under.scroll_vertical).override_failure_message(str(size)).is_equal(parked)
		await _swipe(finger)
		await _close_settings()
		assert_int(under.scroll_vertical).override_failure_message(str(size)).is_equal(parked)
		_close_main()
	assert_int(tried).override_failure_message("a portrait size with the strip").is_greater(0)


## A plain menu screen, no modal open: it scrolls (a cover check that always said yes fails here).
func test_a_plain_menu_screen_scrolls_when_no_modal_is_open() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		var screen: MenuScreen = await _open_stack(size)
		await _swipe(screen.scroll.get_global_rect().get_center())
		assert_int(screen.scroll.scroll_vertical).override_failure_message(str(size)).is_greater(0)
		_close_stack()


## The pause page under its open Restart question: the question covers it, so it does not scroll.
func test_the_pause_page_does_not_scroll_under_its_confirm_dialog() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open_pause(size)
		(_menu.find_child("RestartButton", true, false) as Button).pressed.emit()
		await await_idle_frame()
		await await_idle_frame()
		var under: ScrollContainer = _pause_scroll()
		await _swipe(under.get_global_rect().get_center())
		assert_int(under.scroll_vertical).override_failure_message(str(size)).is_equal(0)
		_close_main()


## A screen under the stack's own quit question (Back at the root) does not scroll.
func test_a_screen_does_not_scroll_under_the_stack_quit_question() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		var screen: MenuScreen = await _open_stack(size)
		_stack.back()
		await await_idle_frame()
		await await_idle_frame()
		await _swipe(screen.scroll.get_global_rect().get_center())
		assert_int(screen.scroll.scroll_vertical).override_failure_message(str(size)).is_equal(0)
		_close_stack()


## The coach card is drawn above the modals and opts out: its prompt still scrolls with a
## ModalFrame visible that was added after it (tree order says the modal is on top).
func test_the_coach_card_scrolls_under_a_modal_added_after_it() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		get_window().size = size
		await await_idle_frame()
		var host: Control = Control.new()
		add_child(host)
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var fit: GuideCardFit = GuideCardFit.new()
		fit.build(&"PauseCard")
		host.add_child(fit.card)
		fit.card.position = Vector2(40.0, 40.0)
		fit.card.size = Vector2(360.0, 160.0)
		fit.prompt.text = "LINE\n".repeat(80)
		var modal: ModalFrame = ModalFrame.new()
		host.add_child(modal)
		modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await await_idle_frame()
		modal.visible = true
		await await_idle_frame()
		await await_idle_frame()
		var card_scroll: ScrollContainer = fit.scroll
		await _swipe(card_scroll.get_global_rect().get_center())
		assert_int(card_scroll.scroll_vertical).override_failure_message(str(size)).is_greater(0)
		remove_child(host)
		host.free()
		UiScale.clear_override()


func _open_stack(size: Vector2i) -> MenuScreen:
	get_window().size = size
	await await_idle_frame()
	_stack = MenuStack.new()
	add_child(_stack)
	_stack.slide_ms = 0
	var screen: MenuScreen = MenuScreen.new()
	_stack.push(screen)
	await await_idle_frame()
	for row: int in LONG_ROWS:
		screen.add_button("ROW %d" % row, func() -> void: pass)
	await await_idle_frame()
	await await_idle_frame()
	return screen


func _close_stack() -> void:
	if _stack != null and is_instance_valid(_stack):
		remove_child(_stack)
		_stack.free()
		_stack = null
	UiScale.clear_override()


func _open_pause(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	_main = await MatchRig.open(self)
	_menu = _main.get_node("Hud/PauseMenu")
	_state = (_main.get_node("Hud/HudStateFeed") as HudStateFeed).state
	_menu.routes = MenuRoutes.new()
	_menu.routes.register(
		MenuRoutes.SETTINGS, SettingsScreen.new if _real_settings else _make_settings
	)
	var filler: Control = Control.new()
	# The pause page is tall enough to scroll at every size.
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
