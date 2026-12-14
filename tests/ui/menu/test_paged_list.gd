extends GdUnitTestSuite
## Plan row NS6 (ADR 0066 section 6): `PagedList` and the footer pager of `MenuScreen`. Every item
## is on exactly one page, in order; the page count follows the measured room (both floor phones
## and a tall tablet); a turn of the phone keeps the page of the first item in view; the pager
## clamps at the ends; its targets are 48 dp; it never overlaps Back or the banner; and turning
## pages and relaying out allocate no object.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const Stage: GDScript = preload("res://tests/ui/menu/support/paged_stage_screen.gd")
const NamedRoot: GDScript = preload("res://tests/ui/menu/support/named_root_screen.gd")
const TOLERANCE_PX: float = 0.5
const BANNER_AIR_DP: float = 16.0
const MANY: int = 31

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _stage: MenuScreen
var _list: PagedList
var _harness: RefCounted
var _service: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()


func after_test() -> void:
	UiScale.clear_override()
	_close()
	if is_instance_valid(_service):
		remove_child(_service)
		_service.free()
	_service = null
	if _harness != null:
		_harness.dispose()  # Frees the harness's own SaveService and its temp files.
		_harness = null
	PrefsRig.end()


func test_every_item_is_on_exactly_one_page_in_order() -> void:
	for key: StringName in _keys():
		await _open(key, MANY)
		var seen: Array[String] = []
		for page: int in _list.pages():
			assert_int(_list.page()).override_failure_message(key).is_equal(page)
			for item: Control in _items():
				if item.visible:
					seen.append((item as Button).text)
			_list.go(1)
		var want: Array[String] = []
		for i: int in MANY:
			want.append("ITEM %d" % (i + 1))
		assert_array(seen).override_failure_message(key).is_equal(want)
		_close()


func test_the_page_count_follows_the_room() -> void:
	var pages: Dictionary[StringName, int] = {}
	for key: StringName in _keys():
		await _open(key, MANY)
		assert_int(_list.per_page()).override_failure_message(key).is_equal(
			_list.columns() * _list.rows()
		)
		assert_int(_list.pages()).override_failure_message(key).is_equal(
			ceili(float(MANY) / float(_list.per_page()))
		)
		var room: Vector2 = _stage.page_room_px()
		assert_float(_list.get_minimum_size().y).override_failure_message(key).is_less_equal(
			room.y - _list.reserved_px + TOLERANCE_PX
		)
		pages[key] = _list.pages()
		if key == &"smallest":  # Two columns sideways, from the measured width.
			assert_int(_list.columns()).is_equal(2)
		if key == &"smallest_portrait":  # One column upright.
			assert_int(_list.columns()).is_equal(1)
		_close()
	# The tall tablet holds more per page than either phone, so it needs fewer pages.
	assert_int(pages[&"tablet"]).is_less(pages[&"smallest"])
	assert_int(pages[&"tablet_portrait"]).is_less(pages[&"smallest_portrait"])


func test_a_turn_keeps_the_page_of_the_first_item_in_view() -> void:
	await _open(&"smallest", MANY)
	_list.go(2)
	var first: int = _list.first_index()
	assert_int(first).is_greater(0)
	for key: StringName in [&"smallest_portrait", &"smallest", &"tablet", &"smallest_portrait"]:
		var profile: UiMetrics = _profile(key)
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		await _settle()
		assert_int(_list.page()).override_failure_message(key).is_equal(_list.page_of(first))
		assert_bool(_items()[first].is_visible_in_tree()).override_failure_message(key).is_true()


func test_the_arrows_clamp_at_the_ends_and_are_disabled_there() -> void:
	await _open(&"smallest", MANY)
	assert_int(_list.page()).is_equal(0)
	assert_bool(_stage.pager_prev.disabled).is_true()
	assert_bool(_stage.pager_next.disabled).is_false()
	_stage.pager_prev.pressed.emit()  # A press at the start goes nowhere.
	assert_int(_list.page()).is_equal(0)
	for _i: int in _list.pages() + 3:
		_stage.pager_next.pressed.emit()
	var last: int = _list.pages()
	assert_int(_list.page()).is_equal(last - 1)
	assert_bool(_stage.pager_next.disabled).is_true()
	assert_bool(_stage.pager_prev.disabled).is_false()
	assert_str(_stage.pager_label.text.strip_edges()).is_equal("%d / %d" % [last, last])
	_stage.pager_prev.pressed.emit()
	assert_str(_stage.pager_label.text.strip_edges()).is_equal("%d / %d" % [last - 1, last])
	_list.go(-100)
	assert_int(_list.page()).is_equal(0)


func test_an_empty_list_has_one_page_and_both_arrows_off() -> void:
	await _open(&"smallest", 0)
	assert_int(_list.pages()).is_equal(1)
	assert_bool(_stage.pager_prev.disabled).is_true()
	assert_bool(_stage.pager_next.disabled).is_true()
	assert_str(_stage.pager_label.text.strip_edges()).is_equal("1 / 1")


func test_the_targets_are_48_dp() -> void:
	for key: StringName in _keys():
		await _open(key, MANY)
		var floor_px: float = UiScale.dp(48.0) - TOLERANCE_PX
		var controls: Array[Control] = [_stage.pager_prev, _stage.pager_next, _stage.back_link]
		for item: Control in _items():
			if item.visible:
				controls.append(item)
		for control: Control in controls:
			var rect: Rect2 = control.get_global_rect()
			assert_float(rect.size.x).override_failure_message(key).is_greater_equal(floor_px)
			assert_float(rect.size.y).override_failure_message(key).is_greater_equal(floor_px)
		_close()


func test_the_pager_does_not_touch_back_and_stays_16_dp_above_the_banner() -> void:
	for key: StringName in _keys():
		await _open(key, MANY)
		assert_bool(_stage.slot.host(_real_band())).is_true()
		await _settle()
		var pager: Rect2 = _stage.pager.get_global_rect()
		var back: Rect2 = _stage.back_link.get_global_rect()
		assert_bool(pager.intersects(back)).override_failure_message(key).is_false()
		# P897: the back link is in the top bar, the pager in the footer bar under the list.
		assert_float(pager.position.y).override_failure_message(key).is_greater_equal(
			back.end.y - TOLERANCE_PX
		)
		assert_bool(_stage.footer.get_global_rect().grow(TOLERANCE_PX).encloses(pager)).is_true()
		assert_bool(UiScale.safe_rect_base().grow(TOLERANCE_PX).encloses(pager)).is_true()
		var band: AdBannerBand = _stage.slot.get_child(0) as AdBannerBand
		var banner: Rect2 = band.global_banner_rect()
		(
			assert_float(banner.position.y - pager.end.y)
			. override_failure_message(key)
			. is_greater_equal(UiScale.dp(BANNER_AIR_DP) - TOLERANCE_PX)
		)
		_close()


func test_turning_pages_and_relaying_out_allocate_no_object() -> void:
	await _open(&"smallest", MANY)
	for _warm: int in 3:
		_list.go(1)
		await await_idle_frame()
	_list.go(-100)
	await _settle()
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for _turn: int in 40:
		_list.go(1 if _list.has_next() else -100)
		await await_idle_frame()
	for _frame: int in 30:
		_list.queue_sort()
		await await_idle_frame()
	# Never more than before (the engine may free a leftover of an earlier suite meanwhile).
	assert_float(Performance.get_monitor(Performance.OBJECT_COUNT)).is_less_equal(objects)


func test_binding_twice_then_to_a_second_list_turns_only_the_second() -> void:
	await _open(&"smallest", MANY)
	var first: PagedList = _list
	_stage.bind_pager(first, first.reserved_px)  # The same list again: no error, one link.
	var second: PagedList = PagedList.new()
	_stage.column.add_child(second)
	var rows: Array[Control] = []
	for i: int in MANY:
		var row: Button = Button.new()
		row.text = "SECOND %d" % i
		rows.append(row)
	second.set_items(rows)
	_stage.bind_pager(second, first.reserved_px)
	await _settle()
	_stage.page_turn.emit(1)
	assert_int(first.page()).is_equal(0)
	assert_int(second.page()).is_equal(1)
	assert_str(_stage.pager_label.text.strip_edges()).is_equal("2 / %d" % second.pages())


func test_set_items_keeps_an_item_it_is_given_again() -> void:
	await _open(&"smallest", 3)
	var kept: Control = _items()[1]
	var gone: Control = _items()[0]
	var fresh: Button = Button.new()
	var again: Array[Control] = [kept, fresh]
	_list.set_items(again)
	await await_idle_frame()
	assert_bool(is_instance_valid(kept)).is_true()
	assert_bool(kept.is_inside_tree()).is_true()
	assert_object(kept.get_parent()).is_same(_list)
	assert_bool(is_instance_valid(gone)).is_false()
	assert_int(_list.item_count()).is_equal(2)


func test_the_grid_is_a_pure_function_of_the_room() -> void:
	var sideways: Vector2i = PagedList.grid_for(Vector2(616.0, 287.0), 48.0, 12.0, 264.0, 2)
	assert_that(sideways).is_equal(Vector2i(2, 4))
	var narrow: Vector2i = PagedList.grid_for(Vector2(539.0, 287.0), 48.0, 12.0, 264.0, 2)
	assert_that(narrow).is_equal(Vector2i(1, 4))
	var upright: Vector2i = PagedList.grid_for(Vector2(336.0, 535.0), 48.0, 12.0, 264.0, 2)
	assert_that(upright).is_equal(Vector2i(1, 9))
	var tiny: Vector2i = PagedList.grid_for(Vector2(10.0, 10.0), 48.0, 12.0, 264.0, 2)
	assert_that(tiny).is_equal(Vector2i(1, 1))


## A reserved height that changes after the first plan plans again (plan row NS16): fewer rows a
## page, more pages, the word told; the same value again plans nothing.
func test_a_new_reserved_height_plans_the_pages_again() -> void:
	var list: PagedList = auto_free(PagedList.new())
	list.max_columns = 1
	var items: Array[Control] = []
	for index: int in 10:
		items.append(Control.new())
	list.set_items(items)
	var row: float = UiScale.dp(list.row_dp) + UiScale.dp(list.gap_dp)
	list.set_room(Vector2(UiScale.dp(300.0), 5.0 * row))
	var told: Array[int] = []
	list.page_changed.connect(func(_page: int, pages: int) -> void: told.append(pages))
	var rows: int = list.rows()
	list.reserved_px = 2.0 * row
	assert_int(list.rows()).is_equal(rows - 2)
	assert_int(told.size()).is_equal(1)
	assert_int(told[0]).is_equal(list.pages())
	list.reserved_px = 2.0 * row  # The same: no new plan.
	assert_int(told.size()).is_equal(1)


## `column_major` fills each page down its first column, then the next (NS14); the default fills
## row by row. A page holds the same items either way, and the next page carries on.
func test_column_major_fills_down_each_column() -> void:
	for major: bool in [false, true]:
		var list: PagedList = PagedList.new()
		list.column_major = major
		add_child(list)
		var items: Array[Control] = []
		for index: int in 8:
			items.append(Control.new())
		list.set_items(items)
		var row: float = UiScale.dp(list.row_dp) + UiScale.dp(list.gap_dp)
		list.set_room(Vector2(UiScale.dp(600.0), 3.0 * row))
		list.size = list.get_combined_minimum_size()
		await await_idle_frame()
		assert_int(list.per_page()).is_equal(6)
		var left: float = items[0].position.x
		for index: int in 6:
			var column: int = index / 3 if major else index % 2
			var line: int = index % 3 if major else index / 2
			var label: String = "%s %d" % [major, index]
			(
				assert_bool(is_equal_approx(items[index].position.x, left))
				. override_failure_message(label)
				. is_equal(column == 0)
			)
			assert_float(items[index].position.y).override_failure_message(label).is_equal_approx(
				line * row, 0.5
			)
		list.go(1)
		assert_bool(items[6].visible and items[7].visible and not items[0].visible).is_true()
		remove_child(list)
		list.free()


## The two floor phones (640x360 and 360x640 dp) and a tall tablet, both ways.
func _keys() -> Array[StringName]:
	return [&"smallest", &"smallest_portrait", &"tablet", &"tablet_portrait"]


func _profile(key: StringName) -> UiMetrics:
	match key:
		&"tablet":
			return UiProfiles.all()[&"web_tablet"]
		&"tablet_portrait":
			return UiProfiles.portrait()[&"web_tablet_portrait"]
	return UiProfiles.smallest_phone()[key]


func _items() -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in _list.get_children():
		out.append(child as Control)
	return out


func _open(key: StringName, count: int) -> void:
	var profile: UiMetrics = _profile(key)
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(NamedRoot.new())
	await await_idle_frame()
	_stage = Stage.new()
	_stage.set("count", count)
	_stack.push(_stage)
	await _settle()
	_list = _stage.get("list") as PagedList


func _settle() -> void:
	for _frame: int in 4:
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _real_band() -> AdBannerBand:
	if not is_instance_valid(_service):
		_harness = (load("res://tests/ads/ad_service_harness.gd") as GDScript).new()
		_service = _harness.make(true)
		_service.fake_auto_close = false
		add_child(_service)
	var band: AdBannerBand = AdBannerBand.new()
	band.service = _service
	return band


func test_fill_mode_shares_the_room_height_and_never_has_more_columns_than_items() -> void:
	var list: PagedList = auto_free(PagedList.new()) as PagedList
	list.fill = true
	list.row_dp = 120.0
	list.max_columns = 3
	list.min_column_dp = 168.0  # Room for three columns, so only the item count caps it at two.
	add_child(list)
	var items: Array[Control] = []
	for _i: int in 2:
		items.append(Control.new())
	list.set_items(items)
	var room: Vector2 = Vector2(UiScale.dp(552.0), UiScale.dp(300.0))
	list.set_room(room)
	list.size = list.get_combined_minimum_size()
	await await_idle_frame()
	assert_int(list.columns()).is_equal(2)  # Two items: two columns, not three.
	assert_int(list.pages()).is_equal(1)
	assert_float(items[0].size.y).is_equal_approx(room.y, 1.0)  # One row as tall as the room.
	assert_float(items[0].size.x + items[1].size.x + UiScale.dp(list.gap_dp)).is_equal_approx(
		room.x, 1.0
	)
	list.reserved_px = UiScale.dp(60.0)  # A title above it takes its height off.
	list.set_room(room + Vector2.ONE)
	await await_idle_frame()
	assert_float(items[0].size.y).is_equal_approx(room.y - UiScale.dp(60.0) + 1.0, 1.0)
	await _assert_fill_rows_are_the_page_rows()


## A new least column width after the items are set (`set_min_column_dp`, as LicencesScreen measures
## its rows once they are in the tree) plans the pages again in `fill` mode, row by row and down the
## columns alike: fewer columns, the same shared row height, and the items paged.
func test_a_new_min_column_width_plans_a_fill_list_again() -> void:
	for down: bool in [false, true]:
		var label: String = "column_major" if down else "row_major"
		var list: PagedList = auto_free(PagedList.new()) as PagedList
		list.fill = true
		list.column_major = down
		list.row_dp = 120.0
		list.max_columns = 3
		list.min_column_dp = 168.0
		add_child(list)
		var items: Array[Control] = []
		for _i: int in 4:
			items.append(Control.new())
		list.set_items(items)
		var room: Vector2 = Vector2(UiScale.dp(552.0), UiScale.dp(300.0))
		list.set_room(room)
		var row: float = (room.y - UiScale.dp(list.gap_dp)) / 2.0  # Two rows share the room.
		assert_int(list.columns()).override_failure_message(label).is_equal(3)
		assert_int(list.pages()).override_failure_message(label).is_equal(1)
		list.set_min_column_dp(400.0)  # Only one column of 400 dp fits 552 dp.
		list.size = list.get_combined_minimum_size()
		await await_idle_frame()
		assert_int(list.columns()).override_failure_message(label).is_equal(1)
		assert_int(list.rows()).override_failure_message(label).is_equal(2)
		assert_int(list.pages()).override_failure_message(label).is_equal(2)
		assert_float(items[0].size.y).override_failure_message(label).is_equal_approx(
			floorf(row), 1.0
		)
		assert_float(items[0].size.x).override_failure_message(label).is_equal_approx(room.x, 1.0)
		list.set_min_column_dp(168.0)  # Back to three columns: one page again.
		assert_int(list.columns()).override_failure_message(label).is_equal(3)
		assert_int(list.pages()).override_failure_message(label).is_equal(1)
		remove_child(list)


## Fill mode and `page_rows` share one row count (NS13b on NS19): three tiles in two columns use
## two rows in either order, the tiles share the room's height over those two rows, and the
## minimum height is those rows, so the tiles fill the room without overrunning it.
func _assert_fill_rows_are_the_page_rows() -> void:
	for major: bool in [false, true]:
		var list: PagedList = auto_free(PagedList.new()) as PagedList
		list.fill = true
		list.column_major = major
		list.row_dp = 60.0
		list.max_columns = 2
		list.min_column_dp = 168.0
		add_child(list)
		var items: Array[Control] = []
		for _i: int in 3:
			items.append(Control.new())
		list.set_items(items)
		var room: Vector2 = Vector2(UiScale.dp(400.0), UiScale.dp(300.0))
		list.set_room(room)
		list.size = list.get_combined_minimum_size()
		await await_idle_frame()
		var label: String = "column_major %s" % major
		assert_int(list.page_rows()).override_failure_message(label).is_equal(2)
		var gap: float = UiScale.dp(list.gap_dp)
		var tile: float = items[0].size.y
		assert_float(tile * 2.0 + gap).override_failure_message(label).is_equal_approx(room.y, 1.0)
		(
			assert_float(list.get_combined_minimum_size().y)
			. override_failure_message(label)
			. is_equal_approx(tile * 2.0 + gap, 1.0)
		)


func test_fill_mode_stacks_the_tiles_in_one_column_and_pages_what_does_not_fit() -> void:
	var list: PagedList = auto_free(PagedList.new()) as PagedList
	list.fill = true
	list.row_dp = 120.0
	list.min_column_dp = 168.0
	list.max_columns = 3
	add_child(list)
	var items: Array[Control] = []
	for _i: int in 5:
		items.append(Control.new())
	list.set_items(items)
	list.set_room(Vector2(UiScale.dp(336.0), UiScale.dp(492.0)))
	assert_int(list.columns()).is_equal(1)
	assert_int(list.rows()).is_equal(3)  # 3 x 120 and two gaps fit 492; a fourth does not.
	assert_int(list.pages()).is_equal(2)
	assert_float(list.get_combined_minimum_size().y).is_less_equal(UiScale.dp(492.0) + 0.5)
