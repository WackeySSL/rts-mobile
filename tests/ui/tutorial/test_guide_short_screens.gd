extends GdUnitTestSuite
## The guide card on short screens (plan row P619b, Michael 2026-12-14, ADR 0048 note): below
## `card_short_below_dp` (400) of safe height the card may take `card_max_height_short_pct` (60) of
## it, else `card_max_height_pct` (45). The card never stands taller than the height it is given:
## its prompt gives way; and where that leaves the prompt not one line, `fits_a_line` is false (the
## coach mark then folds the card to its tab). The sweep gates the smallest phones
## (`test_coach_mark_keeps_off_controls`).

var _host: Control
var _fit: GuideCardFit
var _settings: GuideSettingsDef = load("res://data/tutorial/guide_settings.tres")


func before_test() -> void:
	_host = auto_free(Control.new())
	add_child(_host)
	_fit = GuideCardFit.new()
	_fit.build(&"PauseCard")
	_host.add_child(_fit.card)
	_fit.apply_metrics(1.0)
	_fit.prompt.text = "Drag the map with one finger to look around your base. ".repeat(6)


func test_the_data_holds_the_answer() -> void:
	assert_int(_settings.card_max_height_pct).is_equal(45)
	assert_int(_settings.card_max_height_short_pct).is_equal(60)
	assert_float(_settings.card_short_below_dp).is_equal(400.0)


func test_the_short_cap_holds_below_400_dp_only() -> void:
	assert_int(_settings.height_pct(336.0)).is_equal(60)  # 640 x 360 sideways, its safe height.
	assert_int(_settings.height_pct(399.0)).is_equal(60)
	assert_int(_settings.height_pct(400.0)).is_equal(45)
	assert_int(_settings.height_pct(720.0)).is_equal(45)
	var plain: GuideSettingsDef = _settings.duplicate()
	plain.card_max_height_short_pct = 0  # No short cap set: 45 everywhere.
	assert_int(plain.height_pct(336.0)).is_equal(45)


## A long prompt in a short height: the card is as tall as it is given, no taller, and the prompt
## scrolls in what is left, at least one line of it.
func test_the_card_never_stands_taller_than_its_height() -> void:
	for height: float in [160.0, 200.0, 300.0]:
		_fit.fit(220.0, height, 1.0, false, _settings)
		var why: String = "height %s: card %s" % [height, _fit.card.size]
		assert_float(_fit.card.size.y).override_failure_message(why).is_less_equal(height + 0.5)
		assert_bool(_fit.prompt_line).override_failure_message(why).is_true()


## Where the head and the buttons leave the prompt not one line, the fit says so.
func test_a_height_that_leaves_no_line_is_told() -> void:
	assert_bool(_fit.fits_a_line(220.0, 300.0, 1.0, false, _settings)).is_true()
	assert_bool(_fit.fits_a_line(220.0, 60.0, 1.0, false, _settings)).is_false()
