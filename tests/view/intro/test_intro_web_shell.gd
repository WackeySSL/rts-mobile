extends GdUnitTestSuite
## Row 248 (Michael, 2026-12-16, on the web preview: no loading percentage or bar when the game
## opens): the web page shows P898's bar before the engine's first frame. The Web preset's
## `html/head_include` draws the fill and the percentage over the boot PNG's baked track, in the
## intro's place, colours and face, with the download as 0 to `web_shell_share`; the intro goes on
## from that share and removes the page's bar once its own is drawn, so the bar never jumps.

const MENU_PATH: String = "res://scenes/menu/main_menu.tscn"
const PRESETS_PATH: String = "res://export_presets.cfg"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")

var _rig: IntroRig = IntroRig.new()
var _size: Vector2 = Vector2(ScreenSizes.ALL[0])


func before_test() -> void:
	_rig.setup(self, load(MENU_PATH) as PackedScene, _size)


func after_test() -> void:
	_rig.teardown(self)


## The page's script carries the intro's numbers: the picture's side, the bar and the label boxes,
## the label size and the theme's tracking for it, the web share and both colours. One change in
## `IntroSettings` without the preset (or back) fails here.
func test_the_page_bar_uses_the_intro_settings() -> void:
	var settings: IntroSettings = IntroSettings.new()
	var ui: Theme = load(settings.ui_theme_path) as Theme
	var face: FontVariation = ui.get_font(&"font", settings.bar_label_type) as FontVariation
	assert_object(face).is_not_null()
	var bar: Rect2i = settings.bar_rect
	var pct: Rect2i = settings.bar_label_rect
	var from: Color = settings.bar_from_color
	var to: Color = settings.bar_to_color
	var numbers: String = (
		(
			"{side:%d,bar:[%d,%d,%d,%d],pct:[%d,%d,%d,%d],px:%d,"
			+ "track:%d,share:%s,from:[%d,%d,%d],to:[%d,%d,%d]}"
		)
		% [
			settings.keyart_side,
			bar.position.x,
			bar.position.y,
			bar.size.x,
			bar.size.y,
			pct.position.x,
			pct.position.y,
			pct.size.x,
			pct.size.y,
			settings.bar_label_px,
			face.spacing_glyph,
			str(settings.web_shell_share),
			from.r8,
			from.g8,
			from.b8,
			to.r8,
			to.g8,
			to.b8,
		]
	)
	var head: String = _web_head_include()
	assert_str(head).override_failure_message(numbers).contains(numbers)
	assert_str(head).contains("window.%s = function" % IntroPlayer.SHELL_HAND_OVER)
	assert_str(head).contains("#status-splash.fullsize--true { object-fit: cover; }")


## On the web the intro's bar starts at the page's share, so the hand-over from the page's last
## frame ("90 %") is no jump, and fills on to full. Its first frame draws the bar and, with the
## theme in, the percentage (the page's stood there), and removes the page's bar, once: from then
## on only the intro's bar shows, moving with the drifting picture.
func test_on_the_web_the_bar_goes_on_from_the_page_and_takes_over_once() -> void:
	var player: IntroPlayer = _rig.make(self, _size, false, false, Callable(), true, true)
	var share: float = player.settings.web_shell_share
	var full: float = float(player.settings.bar_rect.size.x)
	_rig.loader.finish()
	_rig.at(player, 0)
	assert_float(player.bar_fill.size.x).is_equal_approx(full * share, 0.001)
	assert_str(player.bar_label.text).is_equal("%d %%" % roundi(share * 100.0))
	assert_bool(player.bar_label.visible).is_true()
	assert_int(_rig.hand_overs).is_equal(1)
	_rig.at(player, 600)
	assert_float(player.bar_fill.size.x).is_equal_approx(full * (share + (1.0 - share) * 0.5), 0.01)
	_rig.at(player, player.settings.bar_min_fill_ms)
	assert_str(player.bar_label.text).is_equal("100 %")
	_rig.at(player, player.settings.bar_min_fill_ms + player.settings.bar_hold_ms)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	assert_int(_rig.hand_overs).is_equal(1)


## With the theme not loaded yet the intro still takes over on its first frame: its bar stands at
## the share with no number until the theme is in, never a stale page "90 %" over a fuller bar.
func test_on_the_web_a_slow_theme_still_takes_over_at_once() -> void:
	var player: IntroPlayer = _rig.make(self, _size, false, false, Callable(), true, true)
	_rig.at(player, 0)
	assert_bool(player.bar_label.visible).is_false()
	assert_int(_rig.hand_overs).is_equal(1)


## A tap before the first frame starts the open-out at once; the page's bar goes with it.
func test_on_the_web_an_early_exit_still_removes_the_page_bar() -> void:
	var player: IntroPlayer = _rig.make(self, _size, false, false, Callable(), true, true)
	_rig.loader.finish()
	player.skip()
	_rig.at(player, 0)
	assert_int(player.phase).is_equal(IntroPlayer.Phase.OPEN)
	assert_int(_rig.hand_overs).is_equal(1)


## Off the web (Android) nothing changes: the bar starts empty and nothing is handed over.
func test_off_the_web_the_bar_starts_empty_and_hands_nothing_over() -> void:
	var player: IntroPlayer = _rig.make(self, _size, false, false, Callable(), true)
	_rig.loader.finish()
	_rig.at(player, 0)
	assert_float(player.bar_fill.size.x).is_equal(0.0)
	assert_str(player.bar_label.text).is_equal("0 %")
	_rig.at(player, 2000)
	assert_int(_rig.hand_overs).is_equal(0)


func _web_head_include() -> String:
	var presets: ConfigFile = ConfigFile.new()
	assert_int(presets.load(PRESETS_PATH)).is_equal(OK)
	for section: String in presets.get_sections():
		if (
			section.ends_with(".options")
			or str(presets.get_value(section, "platform", "")) != "Web"
		):
			continue
		var options: String = section + ".options"
		return str(presets.get_value(options, "html/head_include", ""))
	return ""
