extends GdUnitTestSuite
## The Skirmish screen's look (plan row NS13, the NS5 mockups): the title, the map's picture and its
## summary, the three steppers and the offer under them, START and the back link in the footer, in
## order at the six sizes of ADR 0015 section 6, and the words it shows.

const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const PlayLevelStub: GDScript = preload("res://tests/ui/menu/support/play_level_stub.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _screen: MapSelect
var _progression: Node
var _flow: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_progression = FakeRank.new()
	_flow = FakeFlow.new()


func after_test() -> void:
	UiScale.clear_override()
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	for node: Node in [_progression, _flow]:
		if is_instance_valid(node):
			node.free()


func test_the_title_picture_steppers_and_offer_stand_in_order_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		var title: Rect2 = _screen._title.get_global_rect()
		var picture: Rect2 = _screen._slot.get_global_rect()
		var summary: Rect2 = _screen._summary.get_global_rect()
		var side: Rect2 = _screen._steppers[&"side"].get_global_rect()
		var map: Rect2 = _screen._steppers[&"map"].get_global_rect()
		var level: Rect2 = _screen._steppers[&"level"].get_global_rect()
		var offer: Rect2 = (
			(_screen.find_child("OfferSlot", true, false) as Control).get_global_rect()
		)
		# The title over the picture (over the summary in two panes; one column has none, plan row
		# 180a, and the code with the size stands under the picture); SIDE over MAP over LEVEL.
		assert_float(title.end.y).override_failure_message(label).is_less_equal(
			picture.position.y + TOLERANCE_PX
		)
		assert_bool(_screen._summary.visible).override_failure_message(label).is_equal(_screen._two)
		if _screen._two:
			assert_float(picture.end.y).override_failure_message(label).is_less_equal(
				summary.position.y + TOLERANCE_PX
			)
		assert_float(side.end.y).override_failure_message(label).is_less_equal(
			map.position.y + TOLERANCE_PX
		)
		assert_float(map.end.y).override_failure_message(label).is_less_equal(
			level.position.y + TOLERANCE_PX
		)
		assert_float(side.size.x).override_failure_message(label).is_equal_approx(
			level.size.x, TOLERANCE_PX
		)
		if _screen._two:  # Two panes: the picture and its summary left of the steppers.
			assert_float(summary.end.x).override_failure_message(label).is_less_equal(
				side.position.x + TOLERANCE_PX
			)
		else:  # One column: the steppers under the picture and its code line.
			var code: Rect2 = _screen._code_row.get_global_rect()
			assert_float(code.position.y).override_failure_message(label).is_greater_equal(
				picture.end.y - TOLERANCE_PX
			)
			assert_float(code.end.y).override_failure_message(label).is_less_equal(
				side.position.y + TOLERANCE_PX
			)
		# The offer's slot is under the steppers, in the right pane; START is in the footer.
		assert_object(_screen.find_child("OfferSlot", true, false).get_parent()).is_same(
			_screen._right
		)
		assert_float(offer.position.y).override_failure_message(label).is_greater_equal(
			level.end.y - TOLERANCE_PX
		)
		assert_bool(_screen.footer.visible).override_failure_message(label).is_true()
		assert_object(_screen._start.get_parent()).is_same(_screen.footer_row)
		_assert_one_line(label)
		_close()
		UiScale.clear_override()


## Plan row 180a: the upright tablet (960 dp wide, taller than wide) stacks in one column, and its
## picture grows past the two-pane cap (`PREVIEW_MAX_DP`) toward `STACKED_MAX_DP`, square, inside
## the column, with nothing scrolling.
func test_the_upright_tablet_stacks_with_a_large_picture() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[2]))  # The 4:3 tablet, upright.
	assert_bool(_screen._two).is_false()
	var side: float = _screen._preview.custom_minimum_size.y
	assert_float(side).is_greater(UiScale.dp(MapSelect.PREVIEW_MAX_DP))
	assert_float(side).is_less_equal(UiScale.dp(MapSelect.STACKED_MAX_DP) + TOLERANCE_PX)
	var bar: VScrollBar = _screen.scroll.get_v_scroll_bar()
	assert_float(bar.max_value - bar.page).is_less(1.0)
	assert_bool(_screen._summary.visible).is_false()


func test_the_words_the_emblem_and_no_numbered_steps() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var words: Array[String] = []
	_collect_label_text(_screen.column, words)
	for word: String in ["SKIRMISH", "SIDE", "MAP", "LEVEL", "IRONWARD", "OPEN PLAINS", "NORMAL"]:
		assert_array(words).override_failure_message(word).contains([word])
	for word: String in ["01", "02", "03", "CHOOSE YOUR SIDE", "SELECTED", "ALTERNATIVE"]:
		assert_array(words).override_failure_message(word).not_contains([word])
	assert_object(_screen._steppers[&"side"]._icon.texture).is_not_null()
	assert_object(_screen.find_child("MapPreviewSlot", true, false)).is_not_null()
	assert_str(_screen._start.text).is_equal("START BATTLE")
	assert_str(_screen.back_link.text).is_equal("PLAY")


func test_each_stepper_shows_its_choice_and_the_summary_follows_it() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var steppers: Dictionary[StringName, MenuStepper] = _screen._steppers
	assert_str(steppers[&"side"].name_label.text).is_equal("IRONWARD")
	assert_str(steppers[&"map"].name_label.text).is_equal("OPEN PLAINS")
	assert_str(steppers[&"level"].name_label.text).is_equal("NORMAL")
	assert_str(_screen._summary.text).is_equal(
		"IRONWARD\u00a0· OPEN PLAINS\u00a0· MEDIUM\u00a0· NORMAL"
	)
	steppers[&"side"].next.pressed.emit()
	steppers[&"level"].prev.pressed.emit()
	assert_str(steppers[&"side"].name_label.text).is_equal("FACET")
	assert_str(steppers[&"level"].name_label.text).is_equal("EASY")
	assert_str(_screen._summary.text).is_equal("FACET\u00a0· OPEN PLAINS\u00a0· MEDIUM\u00a0· EASY")
	# An open value shows no lock row; only the stepper's own words are lit.
	for stepper: MenuStepper in steppers.values():
		assert_bool(stepper.is_locked()).is_false()


## No word wraps: a value is one line, and a lock note one line under it (two at most).
func _assert_one_line(label: String) -> void:
	for stepper: MenuStepper in _screen._steppers.values():
		var word: Label = stepper.name_label
		# The value clips rather than wrap, so its minimum says nothing: its string must fit.
		var font: Font = word.get_theme_font("font")
		var font_size: int = word.get_theme_font_size("font_size")
		var word_px: float = (
			font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		)
		(
			assert_float(word_px)
			. override_failure_message("%s %s clipped" % [label, word.text])
			. is_less_equal(word.size.x + 0.5)
		)
		assert_int(stepper.caption.get_line_count()).override_failure_message(label).is_equal(1)
	assert_int(_screen._title.get_line_count()).override_failure_message(label).is_equal(1)


func _collect_label_text(node: Node, into: Array[String]) -> void:
	for child: Node in node.get_children():
		if child is Label:
			into.append((child as Label).text)
		_collect_label_text(child, into)


func _open(profile: UiMetrics) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_screen = MapSelect.new()
	_screen.progression = _progression
	_screen.flow = _flow
	_screen.catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	_stack.push(PlayLevelStub.new())
	_stack.push(_screen)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	assert_bool(false).override_failure_message("no profile for %s" % size).is_true()
	return null
