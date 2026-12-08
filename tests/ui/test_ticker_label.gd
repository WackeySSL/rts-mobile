extends GdUnitTestSuite
## The running line (plan row NS20, Michael's answer of 2026-12-08): `TickerLabel.offset_at` is a
## pure function of the elapsed time (hold, run, hold, jump back); a line that fits never moves; a
## line that does not runs inside its rect, only while it is shown; under reduced effects it stands
## still and is trimmed; no object is made per frame; the speed and the hold are the theme's.

const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const THEME_PATH: String = "res://game/ui/theme.tres"
const SHORT: String = "Build"
const LONG: String = "Collect 1,500 credits · 0 of 1500 credits · and a good deal more words"
const FRAMES: int = 120
const DELTA: float = 1.0 / 60.0

var _host: Control


func before_test() -> void:
	_host = Control.new()
	_host.theme = load(THEME_PATH) as Theme
	add_child(_host)


func after_test() -> void:
	remove_child(_host)
	_host.free()


func test_offset_holds_runs_holds_and_jumps_back() -> void:
	# overflow 60 px at 30 px/s: a 2 s run between two 1.5 s holds, a 5 s cycle.
	assert_float(TickerLabel.offset_at(0.0, 60.0, 30.0, 1.5)).is_equal(0.0)
	assert_float(TickerLabel.offset_at(1.5, 60.0, 30.0, 1.5)).is_equal(0.0)
	assert_float(TickerLabel.offset_at(2.5, 60.0, 30.0, 1.5)).is_equal_approx(-30.0, 0.001)
	assert_float(TickerLabel.offset_at(3.5, 60.0, 30.0, 1.5)).is_equal_approx(-60.0, 0.001)
	assert_float(TickerLabel.offset_at(4.9, 60.0, 30.0, 1.5)).is_equal(-60.0)
	assert_float(TickerLabel.offset_at(5.0, 60.0, 30.0, 1.5)).is_equal(0.0)  # Back, and again.
	assert_float(TickerLabel.offset_at(7.5, 60.0, 30.0, 1.5)).is_equal_approx(-30.0, 0.001)
	for at: float in [0.0, 1.0, 2.5, 99.0]:
		assert_float(TickerLabel.offset_at(at, 0.0, 30.0, 1.5)).is_equal(0.0)  # It fits.
		assert_float(TickerLabel.offset_at(at, -5.0, 30.0, 1.5)).is_equal(0.0)
		assert_float(TickerLabel.offset_at(at, 60.0, 0.0, 1.5)).is_equal(0.0)


func test_the_speed_and_the_hold_are_the_themes() -> void:
	var theme: Theme = load(THEME_PATH) as Theme
	assert_int(theme.get_constant(&"speed_dp", TickerLabel.THEME_TYPE)).is_equal(30)
	assert_int(theme.get_constant(&"hold_ms", TickerLabel.THEME_TYPE)).is_equal(1500)


func test_a_line_that_fits_never_moves() -> void:
	var ticker: TickerLabel = await _ticker(SHORT, 400.0)
	assert_float(ticker.overflow_px()).is_equal(0.0)
	assert_bool(ticker.is_running()).is_false()
	for frame: int in FRAMES:
		ticker._process(DELTA)
		assert_float(ticker.offset()).is_equal(0.0)


func test_a_long_line_runs_inside_its_rect_and_comes_back() -> void:
	var ticker: TickerLabel = await _ticker(LONG, 120.0)
	var overflow: float = ticker.overflow_px()
	assert_float(overflow).is_greater(0.0)
	assert_bool(ticker.is_running()).is_true()
	assert_bool(ticker.clip_contents).is_true()
	var lowest: float = 0.0
	for frame: int in 60 * 30:  # 30 s: more than one cycle.
		ticker._process(DELTA)
		assert_float(ticker.offset()).is_between(-overflow - 0.001, 0.0)
		lowest = minf(lowest, ticker.offset())
	assert_float(lowest).is_equal_approx(-overflow, 0.001)  # It reached the end.


func test_a_hidden_line_stops_and_a_shown_one_runs_again() -> void:
	var ticker: TickerLabel = await _ticker(LONG, 120.0)
	ticker.hide()
	assert_bool(ticker.is_running()).is_false()
	assert_float(ticker.offset()).is_equal(0.0)
	ticker.show()
	assert_bool(ticker.is_running()).is_true()


func test_reduced_effects_stand_still_and_trim() -> void:
	var ticker: TickerLabel = await _ticker(LONG, 120.0)
	ticker.forced_reduced = 1
	assert_bool(ticker.is_running()).is_false()
	assert_bool(ticker.is_trimmed()).is_true()
	assert_float(ticker.offset()).is_equal(0.0)
	ticker.forced_reduced = 0
	assert_bool(ticker.is_running()).is_true()
	assert_bool(ticker.is_trimmed()).is_false()


## The player's Reduced effects is read again each time the line comes into view, so a switch made
## in the pause menu's Settings counts at once (no `forced_reduced`: the real prefs, on the menu
## rig's own save).
func test_the_prefs_are_read_again_when_the_line_comes_into_view() -> void:
	MenuRig.begin()
	assert_int(MenuPrefs.set_reduced_effects(false)).is_equal(OK)
	var ticker: TickerLabel = await _ticker(LONG, 120.0)
	ticker.forced_reduced = -1  # Follow the prefs.
	assert_bool(ticker.is_running()).is_true()
	assert_int(MenuPrefs.set_reduced_effects(true)).is_equal(OK)
	ticker.hide()
	ticker.show()
	assert_bool(ticker.is_running()).is_false()
	assert_bool(ticker.is_trimmed()).is_true()
	assert_int(MenuPrefs.set_reduced_effects(false)).is_equal(OK)
	ticker.hide()
	ticker.show()
	assert_bool(ticker.is_running()).is_true()
	assert_int(MenuPrefs.set_reduced_effects(true)).is_equal(OK)
	ticker.follow_prefs()  # The pause menu's call when its Settings overlay closes.
	assert_bool(ticker.is_running()).is_false()
	MenuRig.end()


func test_no_object_is_made_per_frame() -> void:
	var ticker: TickerLabel = await _ticker(LONG, 120.0)
	ticker._process(DELTA)  # Warm up.
	var before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for frame: int in FRAMES:
		ticker._process(DELTA)
	assert_int(int(Performance.get_monitor(Performance.OBJECT_COUNT))).is_equal(before)


## A ticker of `width` px under the theme, laid out, showing `text`.
func _ticker(text: String, width: float) -> TickerLabel:
	var ticker: TickerLabel = TickerLabel.new()
	_host.add_child(ticker)
	ticker.forced_reduced = 0  # Whatever the prefs say: the suite sets it.
	ticker.text = text
	ticker.size = Vector2(width, 40.0)
	await await_idle_frame()
	return ticker
