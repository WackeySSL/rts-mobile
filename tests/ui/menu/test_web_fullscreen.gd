extends GdUnitTestSuite
## Plan row NS9 (ADR 0066 section 11): `WebFullscreen`'s decision as a table, and the node's
## handling of a touch (it asks on the release of the first tap, only when the table says so, and a
## refused request stops the asking). The browser call itself is checked on a phone.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TouchEvents: GDScript = preload("res://tests/support/touch_events.gd")
const WINDOWED: int = DisplayServer.WINDOW_MODE_WINDOWED
const FULL: int = DisplayServer.WINDOW_MODE_FULLSCREEN
const EXCLUSIVE: int = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
const AT: Vector2 = Vector2(100.0, 100.0)

var _node: WebFullscreen
var _asks: Array[int] = [0]
var _below: Array[bool] = [true]
var _mode: Array[int] = [WINDOWED]
var _mobile: Array[bool] = [true]
var _refused_before: bool


func before_test() -> void:
	_refused_before = WebFullscreen.refused
	WebFullscreen.refused = false
	_asks[0] = 0
	_below[0] = true
	_mode[0] = WINDOWED
	_mobile[0] = true
	_node = WebFullscreen.new()
	_node.is_mobile_web = func() -> bool: return _mobile[0]
	_node.mode_of = func() -> int: return _mode[0]
	_node.below_floor = func() -> bool: return _below[0]
	_node.ask = func() -> void: _asks[0] += 1
	add_child(_node)


func after_test() -> void:
	UiScale.clear_override()
	WebFullscreen.refused = _refused_before
	remove_child(_node)
	_node.free()


func test_the_decision_table() -> void:
	# [mobile web, mode, below the floor, refused before, asks]
	var table: Array[Array] = [
		[true, WINDOWED, true, false, true],  # The case: a phone tab below the floor.
		[true, WINDOWED, false, false, false],  # At the floor there is nothing to gain.
		[true, FULL, true, false, false],  # Already fullscreen.
		[true, EXCLUSIVE, true, false, false],
		[true, WINDOWED, true, true, false],  # The browser refused this session.
		[false, WINDOWED, true, false, false],  # Desktop web or the app.
		[false, FULL, false, true, false],
	]
	for row: Array in table:
		(
			assert_bool(WebFullscreen.should_request(row[0], row[1], row[2], row[3]))
			. override_failure_message(str(row))
			. is_equal(row[4])
		)


func test_the_release_of_a_tap_asks_and_the_press_does_not() -> void:
	TouchEvents.press(get_viewport(), 0, AT)
	assert_int(_asks[0]).is_equal(0)
	TouchEvents.release(get_viewport(), 0, AT)
	assert_int(_asks[0]).is_equal(1)


func test_a_drag_alone_does_not_ask() -> void:
	TouchEvents.press(get_viewport(), 0, AT)
	TouchEvents.drag(get_viewport(), 0, AT + Vector2(20.0, 0.0), Vector2(20.0, 0.0))
	assert_int(_asks[0]).is_equal(0)


func test_no_ask_off_the_mobile_web_at_the_floor_or_in_fullscreen() -> void:
	_mobile[0] = false
	TouchEvents.release(get_viewport(), 0, AT)
	_mobile[0] = true
	_below[0] = false
	TouchEvents.release(get_viewport(), 0, AT)
	_below[0] = true
	_mode[0] = FULL
	TouchEvents.release(get_viewport(), 0, AT)
	assert_int(_asks[0]).is_equal(0)


func test_a_request_that_did_not_take_is_refused_for_the_session() -> void:
	WebFullscreen.ask_browser()  # Marks the time; the headless window does not go fullscreen.
	await get_tree().create_timer(float(WebFullscreen.CHECK_MS) / 1000.0 + 0.2).timeout
	assert_bool(WebFullscreen.refused).is_true()
	TouchEvents.release(get_viewport(), 0, AT)
	assert_int(_asks[0]).is_equal(0)


func test_a_request_that_took_is_not_refused() -> void:
	WebFullscreen.ask_browser()
	_mode[0] = FULL
	await get_tree().create_timer(float(WebFullscreen.CHECK_MS) / 1000.0 + 0.2).timeout
	assert_bool(WebFullscreen.refused).is_false()


func test_the_floor_test_is_the_menu_screens_at_the_web_and_floor_profiles() -> void:
	var web: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	for key: StringName in [&"web_phone", &"web_phone_small"]:
		UiScale.set_override(web[key])
		var below: bool = MenuScreen.is_below_floor(get_viewport())
		assert_bool(below).override_failure_message(key).is_true()
	UiScale.set_override(UiProfiles.portrait()[&"web_phone_portrait"])  # 360 dp upright: the floor.
	assert_bool(MenuScreen.is_below_floor(get_viewport())).is_false()
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		UiScale.set_override(profile)
		assert_bool(MenuScreen.is_below_floor(get_viewport())).is_false()
