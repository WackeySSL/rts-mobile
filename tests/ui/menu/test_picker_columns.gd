extends GdUnitTestSuite
## The Skirmish pickers' columns and pictures (plan row 180b): the column count is the one whose
## tiles give the largest square picture while every value stays on one page. Sideways it is what
## the width allows, as before, at every profile; upright (the tablet too) the maps stack as rows.
## A map's or a side's picture is a square at every size, so no letterbox shows round its art.

const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const FakeRank: GDScript = preload("res://tests/ui/support/fake_rank_progression.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_start_flow.gd")
const PlayLevelStub: GDScript = preload("res://tests/ui/menu/support/play_level_stub.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const TOLERANCE_PX: float = 0.5
const KEYS: Array[StringName] = [&"side", &"map", &"level"]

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
	_progression.set("rank_now", 99)
	_flow = FakeFlow.new()


func after_test() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)
	_close()
	UiScale.clear_override()
	for node: Node in [_progression, _flow]:
		if is_instance_valid(node):
			node.free()


func test_sideways_every_picker_keeps_the_columns_the_width_allows() -> void:
	var profiles: Dictionary = UiProfiles.all()
	for floor_name: StringName in [&"smallest", &"smallest_cut"]:
		profiles[floor_name] = UiProfiles.smallest_phone()[floor_name]
	profiles[&"notch_design"] = UiProfiles.notch_design()[&"notch_design"]
	profiles[&"review_phone"] = UiProfiles.review_phone()[&"review_phone"]
	for profile_name: StringName in profiles:
		await _open(profiles[profile_name])
		for key: StringName in KEYS:
			var picker: SkirmishPicker = await _tap_value(key)
			var label: String = "%s @ %s" % [key, profile_name]
			var list: PagedList = picker.list
			var widest: int = (
				PagedList
				. grid_for(
					list.size,
					UiScale.dp(list.row_dp),
					UiScale.dp(list.gap_dp),
					UiScale.dp(list.min_column_dp),
					list.max_columns
				)
				. x
			)
			assert_int(list.columns()).override_failure_message(label).is_equal(
				mini(widest, picker.cards.size())
			)
			assert_int(list.pages()).override_failure_message(label).is_equal(1)
			_assert_square_art(picker, label)
			_stack.pop()
			await _settle()
		_close()


func test_upright_the_maps_stack_as_rows_with_square_pictures_on_every_phone_and_tablet() -> void:
	var profiles: Dictionary = UiProfiles.portrait()
	for group: Dictionary in [
		UiProfiles.smallest_phone(), UiProfiles.notch_design(), UiProfiles.review_phone()
	]:
		for profile_name: StringName in group:
			if UiScale.is_portrait_size((group[profile_name] as UiMetrics).window_size):
				profiles[profile_name] = group[profile_name]
	for profile_name: StringName in profiles:
		await _open(profiles[profile_name])
		var picker: SkirmishPicker = await _tap_value(&"map")
		var label: String = "map @ %s" % profile_name
		assert_int(picker.list.columns()).override_failure_message(label).is_equal(1)
		assert_int(picker.list.pages()).override_failure_message(label).is_equal(1)
		assert_bool(picker.pager.visible).override_failure_message(label).is_false()
		_assert_square_art(picker, label)
		_stack.pop()
		await _settle()
		_close()


func test_the_rule_takes_the_largest_square_and_never_a_count_that_pages() -> void:
	await _open(UiProfiles.portrait()[&"web_tablet_portrait"])
	var picker: SkirmishPicker = await _tap_value(&"map")
	var dp: float = UiScale.dp(1.0)
	# Tall and narrow: one column of rows gives the bigger picture.
	assert_int(picker._best_columns(Vector2(900, 1200) * dp, 3, 3)).is_equal(1)
	# Wide and short: the three stand side by side.
	assert_int(picker._best_columns(Vector2(1500, 500) * dp, 3, 3)).is_equal(3)
	# Too short for three rows of TILE_MIN_DP: one column would page, so it is never picked.
	var short: float = SkirmishPicker.TILE_MIN_DP * 2.5 * dp
	assert_int(picker._best_columns(Vector2(400 * dp, short), 3, 3)).is_greater(1)
	# No count keeps one page: the width's count, as before (the list pages).
	assert_int(picker._best_columns(Vector2(400, 50) * dp, 3, 2)).is_equal(2)


## `column_rule` (plan row 180b) is asked with the room under the reserved part, the item count
## and the width's columns; it may take fewer (never fewer than one, never more than the width's).
func test_a_column_rule_may_take_fewer_columns_and_is_held_to_one_up_to_the_widths() -> void:
	var list: PagedList = auto_free(PagedList.new()) as PagedList
	list.fill = true
	list.row_dp = 120.0
	list.max_columns = 3
	list.min_column_dp = 168.0
	list.reserved_px = UiScale.dp(40.0)
	add_child(list)
	var asked: Array = []
	var answer: Array[int] = [1]
	list.column_rule = func(room: Vector2, count: int, most: int) -> int:
		asked.append([room, count, most])
		return answer[0]
	var items: Array[Control] = []
	for _i: int in 3:
		items.append(Control.new())
	list.set_items(items)
	var room: Vector2 = Vector2(UiScale.dp(552.0), UiScale.dp(440.0))
	list.set_room(room)
	assert_int(list.columns()).is_equal(1)
	assert_int(list.pages()).is_equal(1)  # Three rows of at least 120 dp fit 400 dp.
	var last: Array = asked.back()
	assert_object(last[0]).is_equal(Vector2(room.x, room.y - UiScale.dp(40.0)))
	assert_int(last[1]).is_equal(3)
	assert_int(last[2]).is_equal(3)
	answer[0] = 9  # Held to the width's three.
	list.set_room(room + Vector2.ONE)
	assert_int(list.columns()).is_equal(3)
	answer[0] = 0  # Held to one.
	list.set_room(room)
	assert_int(list.columns()).is_equal(1)


## The boundary the list floors at (lens 2, #1198): rooms a pixel short of three rows of
## `TILE_MIN_DP` never take one column, so no value goes to a second page; a pixel over does.
func test_one_column_is_never_taken_a_pixel_short_of_three_rows() -> void:
	await _open(UiProfiles.portrait()[&"android_6in_portrait"])
	var picker: SkirmishPicker = await _tap_value(&"map")
	var three: float = (
		3.0 * UiScale.dp(SkirmishPicker.TILE_MIN_DP) + 2.0 * UiScale.dp(picker.list.gap_dp)
	)
	var wide: float = UiScale.dp(400.0)
	for delta: float in [0.1, 1.0, 1.4]:
		var short: int = picker._best_columns(Vector2(wide, three - delta), 3, 2)
		assert_int(short).override_failure_message("short by %s" % delta).is_equal(2)
	assert_int(picker._best_columns(Vector2(wide, three + 1.0), 3, 2)).is_equal(1)
	# The list refuses a rule's answer its rows cannot hold, at the same boundary.
	var list: PagedList = auto_free(PagedList.new()) as PagedList
	list.fill = true
	list.row_dp = SkirmishPicker.TILE_MIN_DP
	list.gap_dp = picker.list.gap_dp
	list.max_columns = 3
	list.min_column_dp = 168.0
	add_child(list)
	list.column_rule = func(_room: Vector2, _count: int, _most: int) -> int: return 1
	var items: Array[Control] = []
	for _i: int in 3:
		items.append(Control.new())
	list.set_items(items)
	list.set_room(Vector2(UiScale.dp(552.0), three - 1.0))
	assert_int(list.columns()).is_equal(3)  # The width's count: one column would page.
	assert_int(list.pages()).is_equal(1)
	list.set_room(Vector2(UiScale.dp(552.0), three + 1.0))
	assert_int(list.columns()).is_equal(1)
	assert_int(list.pages()).is_equal(1)


## Each map's or side's picture is square and lies inside its tile; its art fills it.
func _assert_square_art(picker: SkirmishPicker, label: String) -> void:
	for id: StringName in picker.cards:
		var card: Button = picker.cards[id]
		var face: BoxContainer = picker.faces[id]
		if not face.get_meta(&"square", false):
			continue
		var frame: Control = card.find_child("Picture", true, false) as Control
		var hint: String = "%s %s %s" % [label, id, frame.size]
		assert_float(frame.size.x).override_failure_message(hint).is_equal_approx(
			frame.size.y, TOLERANCE_PX
		)
		(
			assert_bool(card.get_global_rect().grow(TOLERANCE_PX).encloses(frame.get_global_rect()))
			. override_failure_message(hint)
			. is_true()
		)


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
