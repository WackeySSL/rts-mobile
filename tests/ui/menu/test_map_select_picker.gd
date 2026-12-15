extends GdUnitTestSuite
## The Skirmish pickers (plan row NS13b): a tap on a stepper's value pushes a level with a card per
## value, the current one marked by a check and an outline, a locked one disabled with its rank; a
## tap on an open card sets the stepper and pops back to Skirmish. It fits with no scroll.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const PlayLevelStub: GDScript = preload("res://tests/ui/menu/support/play_level_stub.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const TOLERANCE_PX: float = 0.5
const SHARE_MIN: float = 0.35  ## Stacked: the picture's least share of the tile's width.
const FILL_MIN: float = 0.6  ## ... and the art's least share of the picture's height.
const HEADINGS: Dictionary[StringName, String] = {&"side": "SIDE", &"map": "MAP", &"level": "LEVEL"}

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
	UiStateGuard.restore(get_window(), _window_size_before)
	_close()
	for node: Node in [_progression, _flow]:
		if is_instance_valid(node):
			node.free()


func test_a_value_tap_opens_the_picker_with_the_steppers_options() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var expected: Dictionary[StringName, Array] = {
		&"side": MapSelect.SIDES, &"map": _screen.catalog.map_ids(), &"level": MapSelect.LEVELS
	}
	for key: StringName in expected:
		var picker: SkirmishPicker = await _tap_value(key)
		assert_int(_stack.depth()).is_equal(3)
		assert_str(picker.heading).is_equal(HEADINGS[key])
		assert_array(picker.cards.keys()).is_equal(expected[key])
		assert_str(picker.back_link.text).is_equal("‹ SKIRMISH")
		assert_bool(picker.pager.visible).is_false()  # One page: no pager.
		_stack.pop()
		await _settle()


func test_picking_an_open_card_sets_the_stepper_and_pops_back() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var picker: SkirmishPicker = await _tap_value(&"side")
	picker.cards[MapSelect.RENEW].pressed.emit()
	await _settle()
	assert_object(_stack.current()).is_same(_screen)
	assert_str(String(_screen.side)).is_equal(String(MapSelect.RENEW))
	assert_str(_screen._steppers[&"side"].name_label.text).is_equal("FACET")
	assert_str(_screen._summary.text).contains("FACET")
	picker = await _tap_value(&"level")
	picker.cards[&"easy"].pressed.emit()
	await _settle()
	assert_str(String(_screen.level)).is_equal("easy")
	assert_bool(_screen._start.disabled).is_false()


func test_a_locked_option_shows_its_rank_and_cannot_be_picked() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var picker: SkirmishPicker = await _tap_value(&"map")
	var heron: Button = picker.cards[&"map_2"]  # Rank 2; the fake player is rank 1.
	assert_bool(heron.disabled).is_true()
	assert_str((heron.find_child("Note", true, false) as Label).text).is_equal("RANK 2")
	heron.pressed.emit()  # A disabled card has nothing connected to it.
	await _settle()
	assert_object(_stack.current()).is_same(picker)
	assert_str(String(_screen.map_id)).is_not_equal("map_2")
	assert_bool(picker.cards[_screen.map_id].disabled).is_false()


func test_the_current_value_is_marked_by_a_check_and_an_outline() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var picker: SkirmishPicker = await _tap_value(&"level")
	for id: StringName in picker.cards:
		var card: Button = picker.cards[id]
		var on: bool = id == _screen.level
		var check: Label = card.find_child("Check", true, false) as Label
		assert_str(check.text).is_equal("✓" if on else "")
		assert_str(String(card.theme_type_variation)).is_equal("MenuItemOn" if on else "MenuItem")


func test_every_picker_fits_with_no_scroll_at_the_floors() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		for key: StringName in HEADINGS:
			var picker: SkirmishPicker = await _tap_value(key)
			var label: String = "%s @ %s" % [key, profile.window_size]
			var bar: VScrollBar = picker.scroll.get_v_scroll_bar()
			assert_float(bar.max_value - bar.page).override_failure_message(label).is_less(
				TOLERANCE_PX
			)
			assert_int(picker.list.pages()).override_failure_message(label).is_equal(1)
			assert_bool(picker.pager.visible).is_false()
			var room: Rect2 = picker.scroll.get_global_rect().grow(TOLERANCE_PX)
			var upright: bool = UiScale.is_portrait_size(profile.window_size)
			assert_int(picker.list.columns()).override_failure_message(label).is_equal(
				1 if upright else picker.cards.size()
			)
			for card: Button in picker.cards.values():
				var rect: Rect2 = card.get_global_rect()
				var hint: String = "%s %s" % [label, card.name]
				assert_float(rect.size.y).override_failure_message(hint).is_greater_equal(
					UiScale.dp(SkirmishPicker.TILE_MIN_DP) - TOLERANCE_PX
				)
				assert_float(rect.size.x).override_failure_message(hint).is_greater_equal(
					UiScale.dp(48.0)
				)
				assert_bool(room.encloses(rect)).override_failure_message(hint).is_true()
				_assert_words_fit(picker, card, hint)
				if upright:
					_assert_picture_scales(card, key, hint)
			_stack.pop()
			await _settle()
		_close()
		UiScale.clear_override()


## Text is never cut: no label clips, no word is wider than its label, the info is at most two
## lines, and the label lies inside its tile.
func _assert_words_fit(picker: SkirmishPicker, card: Button, hint: String) -> void:
	for text: Label in picker.words:
		if not card.is_ancestor_of(text) or text.text == "":
			continue
		assert_bool(text.clip_text).override_failure_message(hint).is_false()
		var font: Font = text.get_theme_font("font")
		var size: int = text.get_theme_font_size("font_size")
		for word: String in text.text.split(" "):
			(
				assert_float(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
				. override_failure_message("%s word %s" % [hint, word])
				. is_less_equal(text.size.x + TOLERANCE_PX)
			)
		var lines: float = (
			font
			. get_multiline_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, text.size.x, size)
			. y
		)
		if text.name == &"Info":
			(
				assert_float(lines)
				. override_failure_message("%s info over two lines: %s" % [hint, text.text])
				. is_less_equal(
					float(SkirmishPicker.INFO_LINES_MAX) * font.get_height(size) + TOLERANCE_PX
				)
			)
		(
			assert_bool(card.get_global_rect().grow(TOLERANCE_PX).encloses(text.get_global_rect()))
			. override_failure_message("%s %s outside its tile" % [hint, text.text])
			. is_true()
		)


## Stacked tiles (one column, the picture at the left). The level's pips are drawn, not a texture:
## their frame is at least `SHARE_MIN` of the tile's width. A side's or a map's picture is a square
## (plan row 180b: no letterbox round its square art) as tall as the tile's words leave, and its art
## fills at least `FILL_MIN` of its height.
func _assert_picture_scales(card: Button, key: StringName, hint: String) -> void:
	var frame: Control = card.find_child("Picture", true, false) as Control
	if key == &"level":
		(
			assert_float(frame.size.x / card.size.x)
			. override_failure_message("%s picture share" % hint)
			. is_greater_equal(SHARE_MIN)
		)
		return
	(
		assert_float(frame.size.x)
		. override_failure_message("%s square picture %s" % [hint, frame.size])
		. is_equal_approx(frame.size.y, TOLERANCE_PX)
	)
	var stage: Control = frame.find_child("Stage", true, false) as Control
	var art: TextureRect = null
	for child: Node in stage.get_children():
		if child is TextureRect:
			art = child
			break
	assert_object(art).override_failure_message("%s art" % hint).is_not_null()
	var texture: Vector2 = art.texture.get_size()
	var drawn: float = minf(art.size.y, art.size.x * texture.y / texture.x)
	(
		assert_float(drawn / stage.size.y)
		. override_failure_message("%s art fill" % hint)
		. is_greater_equal(FILL_MIN)
	)


func test_a_tile_has_a_picture_a_name_and_an_info_line() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var picker: SkirmishPicker = await _tap_value(&"side")
	for id: StringName in picker.cards:
		var card: Button = picker.cards[id]
		assert_object(card.find_child("Picture", true, false)).is_not_null()
		assert_str((card.find_child("Info", true, false) as Label).text).is_not_empty()
	_stack.pop()
	await _settle()
	picker = await _tap_value(&"level")
	for index: int in MapSelect.LEVELS.size():
		var stage: Node = picker.cards[MapSelect.LEVELS[index]].find_child("Stage", true, false)
		var pips: SkirmishPicker.Pips = null
		for child: Node in stage.get_children():
			if child is SkirmishPicker.Pips:
				pips = child
		assert_object(pips).is_not_null()
		assert_int(pips.lit).is_equal(index + 1)


func test_a_locked_tile_is_disabled_and_shows_rank_over_its_dim_picture() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var picker: SkirmishPicker = await _tap_value(&"level")
	var hard: Button = picker.cards[&"hard"]
	assert_bool(hard.disabled).is_true()
	var note: Label = hard.find_child("Note", true, false) as Label
	assert_str(note.text).is_equal("RANK 3")
	assert_bool(note.is_visible_in_tree()).is_true()
	assert_float((hard.find_child("Stage", true, false) as Control).modulate.a).is_less(1.0)


## The help line under each title (what to do here): its words, at most two lines, never cut, at
## every floor.
func test_every_level_shows_a_help_line_under_its_title() -> void:
	var words: Dictionary[StringName, String] = {
		&"side": "Select side", &"map": "Select map", &"level": "Select level"
	}
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		for key: StringName in HEADINGS:
			var picker: SkirmishPicker = await _tap_value(key)
			var label: String = "%s @ %s" % [key, profile.window_size]
			var help: Label = picker.find_child("Help", true, false) as Label
			assert_object(help).override_failure_message(label).is_not_null()
			assert_str(help.text).is_equal(words[key])
			assert_bool(help.is_visible_in_tree()).override_failure_message(label).is_true()
			assert_str(String(help.theme_type_variation)).is_equal("MenuFooterHint")
			assert_bool(help.clip_text).is_false()
			assert_int(help.get_line_count()).override_failure_message(label).is_less_equal(2)
			assert_int(help.get_visible_line_count()).override_failure_message(label).is_equal(
				help.get_line_count()
			)
			var font: Font = help.get_theme_font("font")
			var size: int = help.get_theme_font_size("font_size")
			for word: String in help.text.split(" "):
				(
					assert_float(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
					. override_failure_message("%s word %s" % [label, word])
					. is_less_equal(help.size.x + TOLERANCE_PX)
				)
			_stack.pop()
			await _settle()
		_close()
		UiScale.clear_override()


## The screen leaves the tree under the picker and comes back on Back without a second `_ready`;
## it must follow the rank again (the unlock at a finished match shows at once).
func test_the_screen_follows_the_rank_again_after_a_trip_to_the_picker() -> void:
	await _open(UiProfiles.smallest_phone().values()[0])
	var picker: SkirmishPicker = await _tap_value(&"level")
	assert_bool(picker.cards[&"hard"].disabled).is_true()
	_stack.pop()  # Back: the screen is re-added with no _ready.
	await _settle()
	assert_object(_stack.current()).is_same(_screen)
	_screen._steppers[&"level"].next.pressed.emit()  # Hard, rank 3.
	assert_bool(_screen._steppers[&"level"].is_locked()).is_true()
	assert_bool(_screen._start.disabled).is_true()
	_progression.rank_now = 3
	_progression.xp_changed.emit()
	assert_bool(_screen._steppers[&"level"].is_locked()).is_false()
	assert_bool(_screen._start.disabled).is_false()


func _tap_value(key: StringName) -> SkirmishPicker:
	_screen._steppers[key].value.pressed.emit()
	await _settle()
	return _stack.current() as SkirmishPicker


func _settle() -> void:
	for _frame: int in range(4):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _open(profile: UiMetrics) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(PlayLevelStub.new())
	_screen = MapSelect.new()
	_screen.progression = _progression
	_screen.flow = _flow
	_screen.catalog = load(MapCatalog.DEFAULT_PATH) as MapCatalog
	_stack.push(_screen)
	await _settle()
