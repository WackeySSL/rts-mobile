extends GdUnitTestSuite
## The Skirmish pickers (plan row NS13b): a tap on a stepper's value pushes a level with a card per
## value, the current one marked by a check and an outline, a locked one disabled with its rank; a
## tap on an open card sets the stepper and pops back to Skirmish. It fits with no scroll.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const PlayLevelStub: GDScript = preload("res://tests/ui/menu/support/play_level_stub.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const TOLERANCE_PX: float = 0.5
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
	UiScale.clear_override()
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
			for card: Button in picker.cards.values():
				var rect: Rect2 = card.get_global_rect()
				assert_float(rect.size.y).override_failure_message(label).is_greater_equal(
					UiScale.dp(48.0) - TOLERANCE_PX
				)
				(
					assert_bool(picker.scroll.get_global_rect().grow(TOLERANCE_PX).encloses(rect))
					. is_true()
				)
				if card.is_visible_in_tree():  # Text is never cut: the face fits its card.
					var face: Control = picker.faces[StringName(
						String(card.name).trim_prefix("Card_")
					)]
					(
						assert_float(face.get_combined_minimum_size().x)
						. override_failure_message("%s %s" % [label, card.name])
						. is_less_equal(rect.size.x + TOLERANCE_PX)
					)
			_stack.pop()
			await _settle()
		_close()
		UiScale.clear_override()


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
