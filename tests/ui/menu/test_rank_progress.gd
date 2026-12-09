extends GdUnitTestSuite
## The Rank screen's RECORD tab (plan P673e, ADR 0054 section 8; paged from plan row NS16): the
## wins grid equals the career numbers, a locked cell shows the lock and its rank, the stat lines
## equal the career; the two blocks stand side by side, stacked or one a page by the measured room
## (never by orientation), a change of the reserved height plans again, and at the six sizes every
## page fits the room with nothing clipped or past the column.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5
const TICKS_PER_SECOND: int = 15

var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _screen: RankScreen
var _save: Node
var _progression: Node
var _maps: MapCatalog


func before() -> void:
	_window_size_before = get_window().size
	_maps = load(MapCatalog.DEFAULT_PATH) as MapCatalog


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_dir = "user://test_rank_progress_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = (load(SAVE_SCRIPT) as GDScript).new()
	_save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = (load(SERVICE_SCRIPT) as GDScript).new()
	_progression.call("bind", _save, null)


func after_test() -> void:
	UiScale.clear_override()
	_close()
	for node: Node in [_save, _progression]:
		if is_instance_valid(node):
			node.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


func test_the_grid_cells_equal_the_career_and_a_locked_cell_shows_the_lock_and_its_rank() -> void:
	_save.call("set_section", &"progress", {"xp": 5000, "next_award_id": 8})
	(
		_save
		. call(
			"set_section",
			&"career",
			{
				"format": 1,
				"finished": 7,
				"wins": 5,
				"wins_grid": {"kestrel_flats": {"easy": 3, "hard": 1}, "map_2": {"normal": 1}},
			}
		)
	)
	var section: RankProgressSection = await _section(PackedStringArray())
	assert_str(_value(section, "Cell_kestrel_flats_easy")).is_equal("3")
	assert_str(_value(section, "Cell_kestrel_flats_normal")).is_equal("0")
	assert_str(_value(section, "Cell_kestrel_flats_hard")).is_equal("1")
	assert_str(_value(section, "Cell_map_2_normal")).is_equal("1")
	assert_bool(section.find_child("Lock", true, false) == null).is_true()
	# Back at rank 1 the second map (rank 2), the Hard level (rank 3) and the third map (rank 4)
	# are locked, and a cell shows the larger of its two ranks.
	_save.call("set_section", &"progress", {"xp": 0, "next_award_id": 8})
	section.refresh(_progression, _maps, PackedStringArray())
	await await_idle_frame()
	assert_str(_value(section, "Cell_kestrel_flats_easy")).is_equal("3")
	assert_str(_value(section, "Cell_kestrel_flats_hard")).is_equal("RANK 3")
	assert_str(_value(section, "Cell_map_2_easy")).is_equal("RANK 2")
	assert_str(_value(section, "Cell_map_2_hard")).is_equal("RANK 3")
	var cell: Control = section.find_child("Cell_map_2_easy", true, false) as Control
	assert_object(cell.find_child("Lock", true, false)).is_not_null()
	assert_str(String(cell.theme_type_variation)).is_equal("RankCellLocked")
	var open: Control = section.find_child("Cell_kestrel_flats_easy", true, false) as Control
	assert_str(String(open.theme_type_variation)).is_equal("RankCellOn")
	assert_bool(open.find_child("Lock", true, false) == null).is_true()


func test_the_stat_lines_equal_the_career_and_the_lessons_come_from_the_save() -> void:
	(
		_save
		. call(
			"set_section",
			&"career",
			{
				"format": 1,
				"finished": 12,
				"wins": 5,
				"play_ticks": (3600 + 5 * 60) * TICKS_PER_SECOND,
				"best_win_ticks": (7 * 60 + 5) * TICKS_PER_SECOND,
			}
		)
	)
	var section: RankProgressSection = await _section(PackedStringArray(["basics", "air"]))
	assert_str(_stat(section, RankText.LESSONS)).is_equal("2 / 4")
	assert_str(_stat(section, RankText.MATCHES)).is_equal("12")
	assert_str(_stat(section, RankText.WINS)).is_equal("5")
	assert_str(_stat(section, RankText.TIME_PLAYED)).is_equal("1 h 05 min")
	assert_str(_stat(section, RankText.FASTEST_WIN)).is_equal("7:05")


func test_a_new_career_reads_zero_and_none_yet() -> void:
	var section: RankProgressSection = await _section(PackedStringArray())
	assert_str(_stat(section, RankText.LESSONS)).is_equal("0 / 4")
	assert_str(_stat(section, RankText.MATCHES)).is_equal("0")
	assert_str(_stat(section, RankText.WINS)).is_equal("0")
	assert_str(_stat(section, RankText.TIME_PLAYED)).is_equal("0 min 00 s")
	assert_str(_stat(section, RankText.FASTEST_WIN)).is_equal("None yet")
	assert_str(RankProgressSection.time_text(95 * TICKS_PER_SECOND)).is_equal("1 min 35 s")
	assert_str(RankProgressSection.fastest_text(59 * TICKS_PER_SECOND)).is_equal("0:59")


func test_every_control_of_the_section_lets_a_drag_through() -> void:
	var section: RankProgressSection = await _section(PackedStringArray())
	var seen: Array[Control] = []
	_controls(section, seen)
	assert_int(seen.size()).is_greater(20)
	for control: Control in seen:
		assert_int(control.mouse_filter).override_failure_message(str(control.name)).is_equal(
			Control.MOUSE_FILTER_PASS
		)


## The plan on crafted rooms: wide and tall puts the blocks side by side, narrow and tall stacks
## them, short pages them one a page (the pager's `go` turns, held at the ends); a larger reserved
## height alone plans again.
func test_the_plan_follows_the_room_and_the_reserved_height() -> void:
	var section: RankProgressSection = await _section(PackedStringArray())
	var gap: float = UiScale.dp(RankProgressSection.BLOCK_GAP_DP)
	var wide: float = 2.0 * UiScale.dp(RankProgressSection.SECTION_DP) + gap
	var narrow: float = UiScale.dp(RankProgressSection.SECTION_DP)
	var grid: float = section._height_at(section.grid_block, narrow)
	var stats: float = section._height_at(section.stats_block, narrow)
	var both: float = grid + gap + stats
	var pages: Array[Vector2i] = []
	section.page_changed.connect(
		func(page: int, count: int) -> void: pages.append(Vector2i(page, count))
	)
	section.set_room(Vector2(wide, both + 100.0))
	assert_int(section.plan()).is_equal(RankProgressSection.Plan.BESIDE)
	assert_int(section.pages()).is_equal(1)
	section.set_room(Vector2(narrow, both + 1.0))
	assert_int(section.plan()).is_equal(RankProgressSection.Plan.STACKED)
	assert_bool(section.grid_block.visible and section.stats_block.visible).is_true()
	section.set_room(Vector2(narrow, both - 1.0))
	assert_int(section.plan()).is_equal(RankProgressSection.Plan.PAGED)
	assert_int(section.pages()).is_equal(2)
	assert_bool(section.grid_block.visible).is_true()
	assert_bool(section.stats_block.visible).is_false()
	section.go(1)
	assert_int(section.page()).is_equal(1)
	assert_bool(section.grid_block.visible).is_false()
	assert_bool(section.stats_block.visible).is_true()
	section.go(1)  # Held at the last.
	assert_int(section.page()).is_equal(1)
	assert_vector(pages[-1]).is_equal(Vector2i(1, 2))
	section.go(-5)
	assert_int(section.page()).is_equal(0)
	section.set_room(Vector2(narrow, both + 1.0))
	assert_int(section.plan()).is_equal(RankProgressSection.Plan.STACKED)
	section.reserved_px = 2.0  # The same room, 2 px less of it: one block a page.
	assert_int(section.plan()).is_equal(RankProgressSection.Plan.PAGED)


## At each of the six sizes, on every page of the RECORD tab: the shown blocks are inside the column
## and above the foot of the room, no label is cut short, the cells of a level line up, and side by
## side the grid stands left of the stat lines.
## PAGED is two pages, one block each, so each block alone must fit the room at the floors: a
## catalog that outgrows it (a fourth map) fails here by name, not only in the fit guard. At the
## floors no label of any page is cut either (the widest word of a wrapped title fits its width).
func test_each_block_alone_fits_the_room_at_the_floors() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		_screen.tabs.select(RankScreen.TAB_RECORD)
		for _frame: int in range(3):
			await await_idle_frame()
		var record: RankProgressSection = _screen.record
		var room: Vector2 = record._room
		for block: VBoxContainer in [record.grid_block, record.stats_block]:
			var high: float = record._height_at(block, room.x)
			(
				assert_float(high)
				. override_failure_message(
					(
						"%s: the %s block is %.0f px in a room of %.0f; page it by rows"
						% [profile.window_size, block.name, high, room.y - record.reserved_px]
					)
				)
				. is_less_equal(room.y - record.reserved_px + TOLERANCE_PX)
			)
		for page: int in record.pages():  # And at the floor, no line or word of a page is cut.
			await await_idle_frame()
			for block: VBoxContainer in [record.grid_block, record.stats_block]:
				if not block.is_visible_in_tree():
					continue
				var box: Rect2 = block.get_global_rect().grow(TOLERANCE_PX)
				for text: Label in _labels(block):
					_assert_label_whole(text, box, "%s p%d" % [profile.window_size, page])
			record.go(1)
		_close()
		UiScale.clear_override()


func test_every_page_fits_the_room_at_the_six_sizes() -> void:
	var plans: Dictionary[int, int] = {}
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		_screen.tabs.select(RankScreen.TAB_RECORD)
		for _frame: int in range(3):
			await await_idle_frame()
		var record: RankProgressSection = _screen.record
		plans[record.plan()] = plans.get(record.plan(), 0) + 1
		for page: int in record.pages():
			var label: String = "%s p%d" % [size, page]
			await await_idle_frame()
			var column: Rect2 = _screen.column.get_global_rect().grow(TOLERANCE_PX)
			var foot: float = (
				_screen.scroll.get_global_rect().end.y - UiScale.dp(12.0) + TOLERANCE_PX
			)
			for block: VBoxContainer in [record.grid_block, record.stats_block]:
				if not block.is_visible_in_tree():
					continue
				var box: Rect2 = block.get_global_rect()
				assert_bool(column.encloses(box)).override_failure_message(label).is_true()
				assert_float(box.end.y).override_failure_message(label).is_less_equal(foot)
				# The planned height is the laid-out one (a short measure picks a plan that overruns).
				(
					assert_float(record._height_at(block, box.size.x))
					. override_failure_message("%s %s measured" % [label, block.name])
					. is_equal_approx(block.get_combined_minimum_size().y, 1.0)
				)
				for text: Label in _labels(block):
					_assert_label_whole(text, box.grow(TOLERANCE_PX), label)
			if record.grid_block.is_visible_in_tree():
				_assert_cells_align(label)
			if record.plan() == RankProgressSection.Plan.BESIDE:
				assert_float(record.grid_block.get_global_rect().end.x).is_less_equal(
					record.stats_block.get_global_rect().position.x + TOLERANCE_PX
				)
			_screen.pager_next.pressed.emit()
		_close()
		UiScale.clear_override()
	assert_int(plans.size()).override_failure_message(str(plans)).is_greater(1)


## A turn plans the record again: after each new size the plan is the one a fresh screen makes.
func test_the_plan_follows_the_window_as_it_turns_between_the_sizes() -> void:
	var want: Dictionary[Vector2i, int] = {}
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		_screen.tabs.select(RankScreen.TAB_RECORD)
		for _frame: int in range(3):
			await await_idle_frame()
		want[size] = _screen.record.plan()
		_close()
		UiScale.clear_override()
	await _open(_profile_with_window(ScreenSizes.ALL[0]))
	_screen.tabs.select(RankScreen.TAB_RECORD)
	for size: Vector2i in ScreenSizes.ALL:
		var profile: UiMetrics = _profile_with_window(size)
		UiScale.set_override(profile)
		get_window().size = profile.window_size
		for _frame: int in range(3):
			await await_idle_frame()
		assert_int(_screen.record.plan()).override_failure_message(str(size)).is_equal(want[size])


## `text` stands inside `box`, and a wrapped label is wide enough for its widest word, so no
## word is cut (a wrapped label's minimum width is 1 px, so its size says nothing of it).
func _assert_label_whole(text: Label, box: Rect2, label: String) -> void:
	var name: String = "%s: '%s'" % [label, text.text]
	assert_bool(box.encloses(text.get_global_rect())).override_failure_message(name).is_true()
	if text.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return
	var font: Font = text.get_theme_font(&"font")
	var size_px: int = text.get_theme_font_size(&"font_size")
	var inner: float = text.size.x - text.get_theme_stylebox(&"normal").get_minimum_size().x
	for word: String in text.text.split(" ", false):
		var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		(
			assert_float(wide)
			. override_failure_message(
				"%s: '%s' is cut (%.1f > %.1f px)" % [name, word, wide, inner]
			)
			. is_less_equal(inner + TOLERANCE_PX)
		)


func _labels(node: Node) -> Array[Label]:
	var found: Array[Label] = []
	if node is Label:
		found.append(node as Label)
	for child: Node in node.get_children():
		found.append_array(_labels(child))
	return found


## Every cell of a level column has one x and one width, locked or not.
func _assert_cells_align(label: String) -> void:
	for level: StringName in [&"easy", &"normal", &"hard"]:
		var xs: Array[float] = []
		var widths: Array[float] = []
		for map_id: StringName in _maps.map_ids():
			var cell: Control = _screen.find_child("Cell_%s_%s" % [map_id, level], true, false)
			xs.append(cell.get_global_rect().position.x)
			widths.append(cell.get_global_rect().size.x)
		for index: int in xs.size():
			(
				assert_float(xs[index])
				. override_failure_message("%s: %s cells differ in x" % [label, level])
				. is_equal_approx(xs[0], TOLERANCE_PX)
			)
			(
				assert_float(widths[index])
				. override_failure_message("%s: %s cells differ in width" % [label, level])
				. is_equal_approx(widths[0], TOLERANCE_PX)
			)


func _section(lessons: PackedStringArray) -> RankProgressSection:
	var section: RankProgressSection = RankProgressSection.new()
	add_child(section)
	auto_free(section)
	section.refresh(_progression, _maps, lessons)
	await await_idle_frame()
	return section


func _value(section: Node, cell: String) -> String:
	var node: Node = section.find_child(cell, true, false)
	assert_object(node).override_failure_message(cell).is_not_null()
	return (node.find_child("Value", true, false) as Label).text


func _stat(section: Node, key: StringName) -> String:
	var node: Node = section.find_child("Stat_" + String(key), true, false)
	assert_object(node).override_failure_message(str(key)).is_not_null()
	return (node.find_child("Value", true, false) as Label).text


func _controls(node: Node, into: Array[Control]) -> void:
	for child: Node in node.get_children():
		if child is Control:
			into.append(child as Control)
		_controls(child, into)


func _open(profile: UiMetrics) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(MenuScreen.new())
	_screen = RankScreen.new()
	_screen.progression = _progression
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
	fail("no profile for %s" % size)
	return null
