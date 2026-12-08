extends GdUnitTestSuite
## Plan row NS9 (ADR 0066 sections 11 and 12): the FULL SCREEN chip in the main menu's footer shows
## only in a web tab below the floor while not fullscreen, never in the app, is 48 dp or more and
## 16 dp or more above the banner, asks again on a tap, and on an iPhone reads ADD TO HOME SCREEN
## and shows the hint instead of asking.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const TOLERANCE_PX: float = 0.5
const AIR_DP: float = 16.0

var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _main: MainMenu
var _ads: Node
var _harness: RefCounted
var _save: Node
var _progression: Node
var _asks: Array[int] = [0]
var _mode: Array[int] = [DisplayServer.WINDOW_MODE_WINDOWED]
var _ios: Array[bool] = [false]


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_dir = "user://test_fullscreen_chip_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = (load(SAVE_SCRIPT) as GDScript).new()
	_save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = (load(SERVICE_SCRIPT) as GDScript).new()
	_progression.call("bind", _save, null)
	_asks[0] = 0
	_mode[0] = DisplayServer.WINDOW_MODE_WINDOWED
	_ios[0] = false


func after_test() -> void:
	UiScale.clear_override()
	_close()
	for node: Node in [_ads, _save, _progression]:
		if is_instance_valid(node):
			node.free()
	if _harness != null:
		_harness.dispose()
		_harness = null
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


func test_it_shows_in_a_web_tab_below_the_floor_only() -> void:
	var web: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	for key: StringName in [&"web_phone", &"web_phone_small"]:
		await _open(web[key])
		assert_bool(_chip().visible).override_failure_message(key).is_true()
		assert_str(_chip().text).is_equal("FULL SCREEN")
		_close()
	await _open(UiProfiles.portrait()[&"web_phone_portrait"])  # 360 dp wide upright: at the floor.
	assert_bool(_chip().visible).is_false()
	_close()
	for key: StringName in [&"web_tablet", &"desktop"]:  # Above the floor.
		await _open(web[key])
		assert_bool(_chip().visible).override_failure_message(key).is_false()
		_close()
	for profile: UiMetrics in UiProfiles.smallest_phone().values():  # On the floor, a web tab too.
		await _open(_as_web(profile))
		assert_bool(_chip().visible).override_failure_message(str(profile.window_size)).is_false()
		_close()


func test_it_never_shows_in_the_app_below_the_floor_or_above_it() -> void:
	var phone: UiMetrics = UiProfiles.all()[&"web_phone"]
	var app: UiMetrics = UiMetrics.create(
		"Android", 420, phone.screen_scale, phone.stretch_scale, phone.window_size, Rect2i()
	)
	await _open(app)
	assert_bool(_main.below_floor()).is_true()
	assert_bool(_chip().visible).is_false()
	_close()
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		assert_bool(_chip().visible).override_failure_message(str(size)).is_false()
		_close()


func test_it_goes_while_fullscreen_and_comes_back_on_leaving_it() -> void:
	await _open(UiProfiles.all()[&"web_phone"])
	_mode[0] = DisplayServer.WINDOW_MODE_FULLSCREEN
	get_viewport().size_changed.emit()  # Fullscreen resizes the canvas.
	await await_idle_frame()
	assert_bool(_chip().visible).is_false()
	_mode[0] = DisplayServer.WINDOW_MODE_WINDOWED
	get_viewport().size_changed.emit()
	await await_idle_frame()
	assert_bool(_chip().visible).is_true()


func test_it_is_48_dp_and_16_dp_clear_of_the_banner() -> void:
	var web: Dictionary[StringName, UiMetrics] = UiProfiles.all()
	for key: StringName in [&"web_phone", &"web_phone_small"]:
		await _open(web[key])
		var rect: Rect2 = _chip().get_global_rect()
		var floor_px: float = UiScale.dp(48.0) - TOLERANCE_PX
		assert_float(rect.size.x).override_failure_message(key).is_greater_equal(floor_px)
		assert_float(rect.size.y).override_failure_message(key).is_greater_equal(floor_px)
		var band: AdBannerBand = _main.slot.find_child("*", true, false) as AdBannerBand
		assert_object(band).override_failure_message(key + " band").is_not_null()
		var banner: Rect2 = band.global_banner_rect()
		assert_float(banner.size.y).override_failure_message(key + " banner").is_greater(0.0)
		var gap: float = banner.position.y - rect.end.y
		assert_float(gap).override_failure_message("%s gap %s" % [key, gap]).is_greater_equal(
			UiScale.dp(AIR_DP) - TOLERANCE_PX
		)
		_close()


func test_a_tap_asks_again_off_an_iphone() -> void:
	await _open(UiProfiles.all()[&"web_phone"])
	_chip().pressed.emit()
	assert_int(_asks[0]).is_equal(1)
	assert_bool(_main.hint_label.visible).is_false()


func test_on_an_iphone_the_chip_reads_add_to_home_screen_and_a_tap_shows_the_hint() -> void:
	_ios[0] = true
	await _open(UiProfiles.all()[&"web_phone_small"])
	assert_str(_chip().text).is_equal("ADD TO HOME SCREEN")
	assert_bool(_main.hint_label.visible).is_false()
	_chip().pressed.emit()
	assert_int(_asks[0]).is_equal(0)
	assert_bool(_main.hint_label.visible).is_true()
	assert_str(_main.hint_label.text).contains("Share")
	assert_str(_main.hint_label.text).contains("Add to Home Screen")


func _chip() -> Button:
	return _main.find_child("FullScreenChip", true, false) as Button


func _as_web(m: UiMetrics) -> UiMetrics:
	return UiMetrics.create(
		"Web", m.dpi, m.screen_scale, m.stretch_scale, m.window_size, m.safe_area
	)


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return _as_web(profiles[profile_name])
	assert_bool(false).override_failure_message("no profile for %s" % size).is_true()
	return null


func _open(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	if _harness == null:
		_harness = (load("res://tests/ads/ad_service_harness.gd") as GDScript).new()
		_ads = _harness.make(true)
		_ads.fake_auto_close = false
		add_child(_ads)
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_main = MainMenu.new()
	_main.routes = MenuRoutes.new()
	_main.progression = _progression
	_main.ad_service = _ads
	_main.resume_check = func() -> bool: return false
	_main.take_notice = func() -> StringName: return &""
	_main.fullscreen_ask = func() -> void: _asks[0] += 1
	_main.fullscreen_mode = func() -> int: return _mode[0]
	_main.is_ios = func() -> bool: return _ios[0]
	_stack.push(_main)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
