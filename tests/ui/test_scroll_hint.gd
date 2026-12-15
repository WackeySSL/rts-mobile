extends GdUnitTestSuite
## `ScrollHint` (row 220) on a plain scroll list: hidden while the list fits (or only its foot room
## scrolls), shown while it holds more; dim at rest, lit by a scroll and faded back after
## `ACTIVE_S` and `FADE_S`; with reduced effects one alpha, no fade; its length is the share on
## view, at least `LEAST_DP`, and it stands `inset_px` beyond the list's right edge.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")

var _scroll: ScrollContainer
var _content: Control
var _hint: ScrollHint


## The override is static state: leaving one behind changes every later suite.
func after_test() -> void:
	UiScale.clear_override()


func before_test() -> void:
	UiScale.set_override(UiProfiles.all()[&"desktop"])  # One base px per dp, sideways.
	_scroll = auto_free(ScrollContainer.new())
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size = Vector2(200.0, 300.0)
	_content = Control.new()
	_content.custom_minimum_size = Vector2(200.0, 900.0)
	_scroll.add_child(_content)
	add_child(_scroll)
	_hint = auto_free(ScrollHint.new())
	_hint.scroll = _scroll
	_hint.inset_px = 2.5
	add_child(_hint)
	await await_idle_frame()


func test_it_shows_only_while_the_list_holds_more_than_its_foot_room() -> void:
	_hint.advance(0.0)
	assert_bool(_hint.visible).is_true()
	_hint.slack_px = 600.0  # The list's extra length is all foot room: nothing is hidden.
	_hint.advance(0.0)
	assert_bool(_hint.visible).is_false()
	_hint.slack_px = 0.0
	_content.custom_minimum_size.y = 300.0  # It fits.
	await await_idle_frame()
	_hint.advance(0.0)
	assert_bool(_hint.visible).is_false()


func test_it_rests_dim_lights_on_a_scroll_and_fades_back() -> void:
	_hint.reduced = false
	_hint.advance(0.0)  # Shown at rest: not lit.
	assert_float(_hint.modulate.a).is_equal_approx(ScrollHint.REST_ALPHA, 0.001)
	_scroll.scroll_vertical = 200
	_hint.advance(0.1)
	assert_float(_hint.modulate.a).is_equal_approx(ScrollHint.ACTIVE_ALPHA, 0.001)
	_hint.advance(ScrollHint.ACTIVE_S + ScrollHint.FADE_S * 0.5)
	assert_float(_hint.modulate.a).is_between(ScrollHint.REST_ALPHA, ScrollHint.ACTIVE_ALPHA)
	_hint.advance(ScrollHint.FADE_S)
	assert_float(_hint.modulate.a).is_equal_approx(ScrollHint.REST_ALPHA, 0.001)


func test_reduced_effects_keep_one_alpha() -> void:
	_hint.reduced = true
	_hint.advance(0.0)
	assert_float(_hint.modulate.a).is_equal_approx(ScrollHint.REDUCED_ALPHA, 0.001)
	_scroll.scroll_vertical = 200
	_hint.advance(0.1)
	assert_float(_hint.modulate.a).is_equal_approx(ScrollHint.REDUCED_ALPHA, 0.001)


## Its look is the theme's `ScrollHint` panel, never drawn in code.
func test_it_is_the_themes_scroll_hint_panel() -> void:
	assert_str(_hint.theme_type_variation).is_equal(String(ScrollHint.VARIATION))
	var theme: Theme = load("res://game/ui/theme.tres") as Theme
	assert_bool(theme.has_stylebox(&"panel", ScrollHint.VARIATION)).is_true()


## The same upright (the desktop profile turned): the pill knows no orientation.
func test_upright_its_length_and_place_are_the_same() -> void:
	UiScale.set_override(UiProfiles.portrait()[&"desktop_portrait"])
	await test_its_length_is_the_share_on_view_and_it_stands_beside_the_list()


func test_its_length_is_the_share_on_view_and_it_stands_beside_the_list() -> void:
	_hint.advance(0.0)
	var list: Rect2 = _scroll.get_global_rect()
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	var share: float = bar.page / bar.max_value
	assert_float(share).is_less(1.0)
	assert_float(_hint.size.y).is_equal_approx(list.size.y * share, 1.0)
	assert_float(_hint.global_position.x).is_equal_approx(list.end.x + 2.5, 0.01)
	assert_float(_hint.global_position.y).is_equal_approx(list.position.y, 0.01)
	_scroll.scroll_vertical = 600  # The end: the pill at the list's foot.
	_hint.advance(0.0)
	assert_float(_hint.get_global_rect().end.y).is_equal_approx(list.end.y, 1.0)
	_content.custom_minimum_size.y = 100000.0  # A very long list: never shorter than LEAST_DP.
	await await_idle_frame()
	_hint.advance(0.0)
	assert_float(_hint.size.y).is_greater_equal(UiScale.dp(ScrollHint.LEAST_DP) - 0.01)
