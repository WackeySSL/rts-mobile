extends GdUnitTestSuite
## B27 on the pause menu: its Settings overlay is the same `SettingsScreen`, and its four sound
## sliders follow a finger (real touch events, no mouse). Portrait and landscape phone sizes.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const STEPS: int = 8

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = true
var _main: Node
var _menu: PauseMenu
var _state: HudState


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	MenuRig.begin()
	_quit_on_go_back_before = get_tree().quit_on_go_back


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	MenuRig.end()
	UiScale.clear_override()
	CommandQueue.clear()


func test_the_pause_settings_sliders_follow_a_finger() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _open_pause(size)
		var overlay: MenuStack = _menu.find_child("HelpOverlay", true, false) as MenuStack
		var screen: SettingsScreen = overlay.current() as SettingsScreen
		assert_object(screen).is_not_null()
		for slider: HSlider in [
			screen.sound_slider, screen.music_slider, screen.voice_slider, screen.commander_slider
		]:
			for index: int in screen.panes.size():  # The tab the slider stands on (NS11).
				if screen.panes[index].is_ancestor_of(slider):
					screen.tabs.select(index)
			await await_idle_frame()
			await await_idle_frame()
			var rect: Rect2 = slider.get_global_rect()
			var from: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.get_center().y)
			var label: String = "%s %s" % [size, slider.get_parent().name]
			slider.value = 5.0
			await _swipe(from, 0.35 * rect.size.x)
			assert_float(slider.value).override_failure_message(label).is_greater(5.0)
			slider.value = 5.0
			await _swipe(from, -0.35 * rect.size.x)
			assert_float(slider.value).override_failure_message(label).is_less(5.0)
		_close_main()


func _open_pause(size: Vector2i) -> void:
	get_window().size = size
	await await_idle_frame()
	_main = await MatchRig.open(self)
	_menu = _main.get_node("Hud/PauseMenu")
	_state = (_main.get_node("Hud/HudStateFeed") as HudStateFeed).state
	_menu.routes = MenuRoutes.new()
	_menu.routes.register(MenuRoutes.SETTINGS, SettingsScreen.new)
	_state.open(HudState.Unfold.PAUSE)
	await await_idle_frame()
	await await_idle_frame()
	(_menu.find_child("SettingsButton", true, false) as Button).pressed.emit()
	for _frame: int in range(3):
		await await_idle_frame()


func _close_main() -> void:
	if _main != null and is_instance_valid(_main):
		remove_child(_main)
		_main.free()
		_main = null
	UiScale.clear_override()


func _swipe(from: Vector2, dx: float) -> void:
	var vp: Viewport = get_window()
	TouchEvents.press(vp, 0, from)
	await await_idle_frame()
	for i: int in range(1, STEPS + 1):
		TouchEvents.drag(vp, 0, from + Vector2(dx * i / STEPS, 0.0), Vector2(dx / STEPS, 0.0))
		await await_idle_frame()
	TouchEvents.release(vp, 0, from + Vector2(dx, 0.0))
	await await_idle_frame()
