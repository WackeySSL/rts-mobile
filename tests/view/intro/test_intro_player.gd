extends GdUnitTestSuite
## IntroPlayer (ADR 0043 section 2, plan P521): the still frame as a layout, the loads, the consent
## and the timing, on a fake clock, a fake loader and a fake consent. The headless renderer draws
## nothing: the look is a phone check. The exits and the input are in test_intro_player_exit.gd.

const SETTINGS_PATH: String = "res://data/intro_settings.tres"
const MENU_PATH: String = "res://scenes/menu/main_menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const Harness: GDScript = preload("res://tests/ads/ad_service_harness.gd")

var _rig: IntroRig = IntroRig.new()
var _harness: RefCounted
var _size: Vector2 = Vector2(ScreenSizes.ALL[0])


func before_test() -> void:
	_rig.setup(self, load(MENU_PATH) as PackedScene, _size)


func after_test() -> void:
	_rig.teardown(self)
	if _harness != null:
		_harness.call("dispose")
		_harness = null


func test_settings_name_the_key_art_splash_and_the_timing() -> void:
	var settings: IntroSettings = load(SETTINGS_PATH) as IntroSettings
	assert_str(settings.keyart_splash_path).is_equal(ArtIntro.KEYART_SPLASH_PATH)
	assert_that(settings.background).is_equal(Color.html(ArtIntro.SPLASH_BG))
	var picture: Texture2D = load(settings.keyart_splash_path) as Texture2D
	assert_int(picture.get_width()).is_equal(settings.keyart_side)
	assert_int(settings.min_ms).is_equal(600)
	assert_int(settings.max_ms).is_equal(3000)


## SP2b (ADR 0058 section 2): the first frame is the boot splash under the engine's Cover stretch:
## the square scaled by the long side and centred, covering the screen, at the six sizes.
func test_still_frame_sits_where_the_cover_splash_does_at_the_six_sizes() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	var side: float = float(player.settings.keyart_side)
	for screen: Vector2i in ScreenSizes.ALL:
		var area: Vector2 = Vector2(screen)
		player.apply_layout(area, Rect2(Vector2.ZERO, area))
		var fit: float = maxf(area.x, area.y) / side
		var shown: Rect2 = Rect2(
			player.picture.position, Vector2.ONE * side * player.picture.scale.x
		)
		assert_float(player.picture.scale.x).is_equal_approx(fit, 0.0001)
		assert_that(shown.position).is_equal((area - Vector2.ONE * side * fit) / 2.0)
		assert_bool(shown.encloses(Rect2(Vector2.ZERO, area))).is_true()
		# The baked title, bar and wordmark, and the bar's percentage, are on screen at every size.
		for rect: Rect2i in [
			player.settings.title_rect,
			player.settings.bar_rect,
			player.settings.bar_label_rect,
			player.settings.keyart_wordmark_rect
		]:
			var on_screen: Rect2 = Rect2(
				shown.position + Vector2(rect.position) * fit, Vector2(rect.size) * fit
			)
			(
				assert_bool(Rect2(Vector2.ZERO, area).encloses(on_screen))
				. override_failure_message("%s at %s" % [rect, screen])
				. is_true()
			)


func test_the_first_frame_is_the_png_alone() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	assert_float(player.bar_fill.size.x).is_equal(0.0)
	assert_str(player.bar_label.text).is_equal("0 %")
	for flare: TextureRect in player.flares:
		assert_float(flare.modulate.a).is_equal(0.0)
	# On the web the theme may already be loaded at the first frame: still no "0 %" over the PNG.
	_rig.loader.states[player.settings.ui_theme_path] = IntroLoader.State.LOADED
	_rig.at(player, 0)
	assert_bool(player.bar_label.visible).is_false()
	_rig.at(player, 1)
	assert_bool(player.bar_label.visible).is_true()


func test_requests_the_menu_and_the_loads_and_starts_the_consent() -> void:
	var player: IntroPlayer = _rig.make(self, _size, false, true)
	assert_array(_rig.loader.requested).contains([MENU_PATH])
	assert_int(_rig.consent.calls).is_equal(1)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)


## ADR 0058 section 9: the menu track starts once, with the loads, so its intro section plays under
## the splash and runs on into the menu.
func test_starts_the_menu_music_once_with_the_loads() -> void:
	_rig.make(self, _size, false, true)
	assert_int(_rig.music_starts).is_equal(1)


func test_opens_out_at_min_ms_when_everything_is_ready() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 599)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)
	_rig.at(player, 600)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_waits_for_slow_loads_then_settles_and_the_bar_follows_the_progress() -> void:
	var player: IntroPlayer = _rig.make(self, _size)
	var full: float = float(player.settings.bar_rect.size.x)
	_rig.at(player, 0)
	_rig.at(player, 2999)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.DRIVE)
	assert_float(player.bar_fill.size.x).is_equal_approx(full * player.progress(), 0.001)
	_rig.at(player, 3000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	assert_float(player.bar_fill.size.x).is_equal_approx(full * player.progress(), 0.001)
	assert_float(player.bar_fill.size.x).is_greater(0.0)
	_rig.loader.finish()
	_rig.at(player, 9000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	assert_float(player.bar_fill.size.x).is_equal(full)


func test_never_ends_before_the_consent_returns() -> void:
	var player: IntroPlayer = _rig.make(self, _size, false, true)
	_rig.loader.finish()
	_rig.at(player, 0)
	_rig.at(player, 5000)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.SETTLED)
	_rig.consent.release.emit()
	_rig.at(player, 5001)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)


func test_awaits_ad_service_consent_in_fake_mode() -> void:
	_harness = Harness.new()
	var service: Node = _harness.call("make")
	add_child(auto_free(service))
	service.fake_auto_close = true
	var player: IntroPlayer = _rig.make(
		self, _size, false, false, Callable(service, "ensure_consent")
	)
	assert_bool(player.is_loaded()).is_false()  # The loads are still running.
	for _i: int in 60:
		if player.consent_done():
			break
		await get_tree().process_frame
	assert_bool(player.consent_done()).is_true()
	_rig.loader.finish()
	assert_bool(player.is_loaded()).is_true()
