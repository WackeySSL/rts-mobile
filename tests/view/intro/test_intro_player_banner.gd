extends GdUnitTestSuite
## No banner over the splash (plan row B15, admob-policy: banners only in menus): the main menu the
## intro fades in holds its ad band until the fade-in is done, in landscape and portrait, for the
## open-out and the reduced fade. Counts the AdService autoload's banner requests.

const MENU_PATH: String = "res://scenes/menu/main_menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")

var _rig: IntroRig = IntroRig.new()
var _window_size_before: Vector2i
var _set_up: bool = false
## The real main menu asks the AdService autoload for consent; put its answer back after.
var _ads_before: Dictionary = {}


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	# A save with some play history: no first-launch lesson starts from the menu (as in the exit
	# suite).
	PrefsRig.begin()
	for key: String in ["_consent_known", "_can_request_ads", "_initialised"]:
		_ads_before[key] = AdService.get(key)
	SaveService.set_section(&"progress", {"xp": 10})


func after_test() -> void:
	if _set_up:
		_rig.teardown(self)
		_set_up = false
	PrefsRig.end()
	for key: String in _ads_before:
		AdService.set(key, _ads_before[key])
	UiStateGuard.restore(get_window(), _window_size_before)


func test_landscape_open_out_requests_the_banner_only_when_the_menu_is_shown() -> void:
	await _check_open_out(ScreenSizes.LANDSCAPE[0])


func test_portrait_open_out_requests_the_banner_only_when_the_menu_is_shown() -> void:
	await _check_open_out(ScreenSizes.PORTRAIT[0])


func test_landscape_reduced_fade_requests_the_banner_only_when_the_menu_is_shown() -> void:
	await _check_reduced(ScreenSizes.LANDSCAPE[0])


func test_portrait_reduced_fade_requests_the_banner_only_when_the_menu_is_shown() -> void:
	await _check_reduced(ScreenSizes.PORTRAIT[0])


## The hold covers only the faded menu: a band elsewhere asks as before.
func test_a_band_outside_a_hold_asks_at_once() -> void:
	var before_count: int = AdService._banner_requests
	var band: AdBannerBand = auto_free(AdBannerBand.new())
	add_child(band)
	assert_int(AdService._banner_requests).is_equal(before_count + 1)
	remove_child(band)
	assert_int(AdService._banner_requests).is_equal(before_count)


func _check_open_out(size: Vector2i) -> void:
	var player: IntroPlayer = _start(size, false)
	var base: int = AdService._banner_requests
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 600)  # The open-out starts: the menu is in the tree at alpha 0.
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	var band: AdBannerBand = _band()
	assert_object(band).is_not_null()
	assert_bool(band.is_held()).is_true()
	assert_int(AdService._banner_requests).is_equal(base)
	_rig.at(player, 900)  # Mid fade.
	assert_int(AdService._banner_requests).is_equal(base)
	_rig.at(player, 1000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DONE)
	assert_bool(band.is_held()).is_false()
	assert_int(AdService._banner_requests).is_equal(base + 1)
	await get_tree().process_frame


func _check_reduced(size: Vector2i) -> void:
	var player: IntroPlayer = _start(size, true)
	var base: int = AdService._banner_requests
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 600)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.FADE)
	assert_int(AdService._banner_requests).is_equal(base)
	_rig.at(player, 725)
	assert_int(AdService._banner_requests).is_equal(base)
	_rig.at(player, 850)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DONE)
	assert_int(AdService._banner_requests).is_equal(base + 1)
	await get_tree().process_frame


func _start(size: Vector2i, reduced: bool) -> IntroPlayer:
	var profile: UiMetrics = _profile_with_window(size)
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	_rig.setup(self, load(MENU_PATH) as PackedScene, Vector2(size))
	_set_up = true
	return _rig.make(self, Vector2(size), reduced)


func _band() -> AdBannerBand:
	var found: Array[Node] = _rig.host.find_children("*", "AdBannerBand", true, false)
	return found[0] as AdBannerBand if found.size() == 1 else null


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	return null
