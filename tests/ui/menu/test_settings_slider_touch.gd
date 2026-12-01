extends GdUnitTestSuite
## B27: the four sound sliders on the Settings page follow a finger. The project does not turn
## touch into mouse events (`emulate_mouse_from_touch` is off), and an HSlider reads only mouse
## events, so a sideways drag or a tap on a slider did nothing on a phone while the mouse worked.
## A sideways drag or a tap on a slider sets its step; a vertical drag that starts on it still
## scrolls the page. Run at the portrait and landscape phone sizes.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const STEPS: int = 8

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = true
var _menu: Control
var _screen: SettingsScreen


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_quit_on_go_back_before = get_tree().quit_on_go_back
	PrefsRig.begin()


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	UiScale.clear_override()
	_close()
	PrefsRig.end()


func test_a_sideways_drag_moves_each_slider_in_both_orientations() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _open(size)
		for slider: HSlider in _sliders():
			await _scroll_to(slider)
			var rect: Rect2 = slider.get_global_rect()
			var y: float = rect.get_center().y
			var label: String = "%s %s" % [size, slider.get_parent().name]
			slider.value = 5.0
			await _swipe(Vector2(rect.position.x + rect.size.x * 0.5, y), 0.35 * rect.size.x)
			assert_float(slider.value).override_failure_message(label + " right").is_greater(5.0)
			await _swipe(Vector2(rect.position.x + rect.size.x * 0.5, y), -0.35 * rect.size.x)
			assert_float(slider.value).override_failure_message(label + " back").is_less(8.0)
		_close()
		UiScale.clear_override()


func test_a_tap_on_a_slider_sets_its_step() -> void:
	await _open(ScreenSizes.PORTRAIT[0])
	var slider: HSlider = _screen.music_slider
	await _scroll_to(slider)
	var rect: Rect2 = slider.get_global_rect()
	slider.value = 5.0
	await _swipe(Vector2(rect.position.x + rect.size.x * 0.95, rect.get_center().y), 0.0)
	assert_float(slider.value).is_greater(8.0)
	await _swipe(Vector2(rect.position.x + rect.size.x * 0.05, rect.get_center().y), 0.0)
	assert_float(slider.value).is_less(2.0)


func test_a_vertical_drag_on_a_slider_scrolls_the_page_and_keeps_the_value() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var slider: HSlider = _screen.sound_slider
	slider.value = 5.0
	var rect: Rect2 = slider.get_global_rect()
	var from: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.get_center().y)
	var before_scroll: int = _screen.scroll.scroll_vertical
	TouchEvents.press(get_window(), 0, from)
	await await_idle_frame()
	for i: int in range(1, STEPS + 1):
		TouchEvents.drag(get_window(), 0, from + Vector2(0.0, -20.0 * i), Vector2(0.0, -20.0))
		await await_idle_frame()
	TouchEvents.release(get_window(), 0, from + Vector2(0.0, -20.0 * STEPS))
	await await_idle_frame()
	assert_int(_screen.scroll.scroll_vertical).is_greater(before_scroll)
	assert_float(slider.value).is_equal(5.0)


## Lens 2 of B27: `TouchScroll` keeps the release of a touch it scrolled, so the slider never sees
## it. Two page scrolls in a row that start on the same slider at another x must not jump it to the
## finger (a stale finger and start point from the first), and a sideways drag still moves it.
func test_two_scrolls_from_one_slider_keep_its_value_and_a_drag_still_moves_it() -> void:
	await _open(ScreenSizes.LANDSCAPE[0])
	var slider: HSlider = _screen.music_slider
	slider.value = 5.0
	for at: float in [0.2, 0.8]:
		await _scroll_to(slider)
		var rect: Rect2 = slider.get_global_rect()
		var from: Vector2 = Vector2(rect.position.x + rect.size.x * at, rect.get_center().y)
		TouchEvents.press(get_window(), 0, from)
		await await_idle_frame()
		var to: Vector2 = from
		for i: int in range(1, STEPS + 3):
			# Two steps under the slop first: the page has not claimed the drag yet, so the
			# slider sees them, as a finger's first movement on a phone.
			var step: Vector2 = Vector2(0.0, -2.0 if i <= 2 else -20.0)
			to += step
			TouchEvents.drag(get_window(), 0, to, step)
			await await_idle_frame()
		TouchEvents.release(get_window(), 0, to)
		await await_idle_frame()
		assert_float(slider.value).override_failure_message(str(at)).is_equal(5.0)
	await _scroll_to(slider)
	var rect: Rect2 = slider.get_global_rect()
	await _swipe(
		Vector2(rect.position.x + rect.size.x * 0.5, rect.get_center().y), rect.size.x * 0.3
	)
	assert_float(slider.value).is_greater(5.0)


func _sliders() -> Array[HSlider]:
	return [
		_screen.sound_slider, _screen.music_slider, _screen.voice_slider, _screen.commander_slider
	]


func _scroll_to(slider: Control) -> void:
	_screen.scroll.ensure_control_visible(slider)
	await await_idle_frame()
	await await_idle_frame()


## One finger at `from`, sideways by `dx` px (0 is a tap), then lifted. Events enter at the window
## as the engine delivers them.
func _swipe(from: Vector2, dx: float) -> void:
	TouchEvents.press(get_window(), 0, from)
	await await_idle_frame()
	if dx != 0.0:
		for i: int in range(1, STEPS + 1):
			TouchEvents.drag(
				get_window(), 0, from + Vector2(dx * i / STEPS, 0.0), Vector2(dx / STEPS, 0.0)
			)
			await await_idle_frame()
	TouchEvents.release(get_window(), 0, from + Vector2(dx, 0.0))
	await await_idle_frame()


func _open(size: Vector2i) -> void:
	var profile: UiMetrics = null
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				profile = profiles[profile_name]
	UiScale.set_override(profile)
	get_window().size = size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	var stack: MenuStack = _menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	_screen = SettingsScreen.new()
	stack.push(_screen)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
