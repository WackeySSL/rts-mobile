extends GdUnitTestSuite
## The Rank screen's TROPHIES tab (plan P673d, ADR 0054 section 8; a paged grid from plan row
## NS16): the heading count equals `earned_count()`, lit cells read EARNED, dim cells read their
## hint and progress, entering the screen stamps a back-filled lesson trophy, every trophy is on
## exactly one page and each page's cells stay inside the column at the six sizes, at least
## `CELL_DP` wide and with no label cut short (a long name or hint runs, NS20), cells are
## `MOUSE_FILTER_PASS`, and a missing glyph draws the frame alone.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5
const LONG_HINT: String = "Win a skirmish on every map against every difficulty, one after another"

var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _screen: RankScreen
var _save: Node
var _progression: Node


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_dir = "user://test_rank_trophies_%d" % Time.get_ticks_usec()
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


func test_the_heading_count_equals_earned_count_and_there_is_a_row_per_trophy() -> void:
	_save.call("set_section", &"career", _career(7, 3, ["first_sortie", "ground_won"]))
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	var total: int = TrophyCatalog.load_default().trophies.size()
	assert_int(total).is_equal(19)
	assert_int(int(_progression.call("earned_count"))).is_equal(2)
	assert_array(_label_texts()).contains(["TROPHIES  2 / %d" % total])
	assert_int(_rows().size()).is_equal(total)


func test_lit_rows_read_earned_and_dim_rows_read_their_hint_and_progress() -> void:
	_save.call("set_section", &"career", _career(7, 3, ["first_sortie"]))
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_str(_text(&"first_sortie", &"Status")).is_equal("EARNED")
	assert_str(_text(&"long_haul", &"Hint")).is_equal("Finish 25 skirmishes")
	assert_str(_text(&"long_haul", &"Status")).is_equal("7/25")
	assert_str(_text(&"seasoned", &"Status")).is_equal("3/10")
	# A target of 1 shows no progress word.
	assert_object(_row(&"ironward_honours").find_child("Status", true, false)).is_null()
	assert_object(_row(&"iron_nerve").find_child("Status", true, false)).is_null()
	assert_bool((_row(&"first_sortie").get_child(0) as TrophyBadge).lit).is_true()
	assert_bool((_row(&"long_haul").get_child(0) as TrophyBadge).lit).is_false()


func test_entering_the_screen_stamps_a_back_filled_lesson_trophy() -> void:
	_save.call("set_section", &"tutorial", {"done": ["basics"]})
	assert_bool(bool(_progression.call("is_earned", &"briefed"))).is_false()
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	assert_bool(bool(_progression.call("is_earned", &"briefed"))).is_true()
	assert_str(_text(&"briefed", &"Status")).is_equal("EARNED")


func test_rows_are_read_only_pass_through_and_back_stays_48_dp() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	for row: Node in _rows():
		assert_int((row as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)
		assert_int((row.get_child(0) as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)
	assert_float(_screen.back_link.get_global_rect().size.y).is_greater_equal(
		UiScale.dp(48.0) - TOLERANCE_PX
	)


func test_every_trophy_is_on_one_page_and_each_page_fits_the_column_at_the_six_sizes() -> void:
	_save.call("set_section", &"career", _career(30, 12, ["first_sortie", "long_haul"]))
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var list: PagedList = _screen.trophies.list
		var seen: Dictionary[StringName, int] = {}
		for page: int in list.pages():
			await await_idle_frame()
			var column: Rect2 = _screen.column.get_global_rect().grow(TOLERANCE_PX)
			for row: Node in _rows():
				var cell: Control = row as Control
				if not cell.visible:
					continue
				var label: String = "%s p%d %s" % [size, page, row.name]
				seen[row.name] = seen.get(row.name, 0) + 1
				var box: Rect2 = cell.get_global_rect()
				assert_bool(column.encloses(box)).override_failure_message(label).is_true()
				assert_float(box.size.x).override_failure_message(label).is_greater_equal(
					UiScale.dp(RankTrophySection.CELL_DP) - TOLERANCE_PX
				)
				for text: Label in _labels(cell):
					(
						assert_float(text.size.y)
						. override_failure_message("%s %s clipped" % [label, text.text])
						. is_greater_equal(text.get_minimum_size().y - TOLERANCE_PX)
					)
			_screen.pager_next.pressed.emit()
		assert_int(seen.size()).override_failure_message(str(size)).is_equal(_rows().size())
		for id: StringName in seen:
			assert_int(seen[id]).override_failure_message("%s %s" % [size, id]).is_equal(1)
		_close()
		UiScale.clear_override()


## NS20's rule (Michael, 2026-12-08): a line that does not fit runs, it is never cut. At the four
## floor profiles the name and the hint of every cell are `TickerLabel`s, no label of a cell
## trims or clips, and a hint longer than its cell runs (and stands still, ending in "…", only
## under Reduced effects).
func test_a_long_hint_runs_at_the_floors_and_no_cell_line_is_cut() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		await await_idle_frame()
		for row: Node in _rows():
			if not (row as Control).visible:
				continue
			for part: String in ["Name", "Hint"]:
				var line: TickerLabel = row.find_child(part, true, false) as TickerLabel
				(
					assert_object(line)
					. override_failure_message("%s %s" % [row.name, part])
					. is_not_null()
				)
			for text: Label in _labels(row):
				(
					assert_bool(text.clip_text or text.text_overrun_behavior != 0)
					. override_failure_message("%s %s is cut" % [row.name, text.name])
					. is_false()
				)
		# Today's hints all fit a cell at the floors: a longer one (a translation) runs.
		var first: Node = _rows().filter(func(row: Node) -> bool: return (row as Control).visible)[0]
		var hint: TickerLabel = first.find_child("Hint", true, false) as TickerLabel
		hint.forced_reduced = 0
		hint.text = LONG_HINT
		await await_idle_frame()
		var label: String = "%s %s" % [profile.window_size, first.name]
		assert_float(hint.overflow_px()).override_failure_message(label).is_greater(0.0)
		assert_bool(hint.is_running()).override_failure_message(label).is_true()
		assert_bool(hint.is_trimmed()).is_false()
		hint.forced_reduced = 1
		assert_bool(hint.is_trimmed()).override_failure_message(label).is_true()
		assert_bool(hint.is_running()).is_false()
		_close()
		UiScale.clear_override()


func test_a_missing_glyph_draws_the_frame_alone() -> void:
	var badge: TrophyBadge = auto_free(TrophyBadge.new())
	(
		assert_error(func() -> void: badge.glyph = &"no_such_glyph_p673d")
		. is_push_warning(
			"TrophyBadge: no glyph file res://assets/art/svg/icons/no_such_glyph_p673d.svg; the frame alone"
		)
	)
	assert_object(badge._texture).is_null()
	badge.pips = 9
	assert_int(badge.pips).is_equal(TrophyCatalog.MAX_PIPS)


func test_progress_counts_a_counter_and_the_cells_of_a_grid() -> void:
	var career: CareerStats = CareerStats.new()
	career.finished = 40
	career.wins_grid = {"kestrel_flats": {"easy": 1}}
	var count: TrophyDef = TrophyDef.new()
	count.kind = TrophyDef.Kind.COUNT
	count.counter = &"finished"
	count.count = 25
	assert_vector(RankTrophySection.progress_of(count, career)).is_equal(Vector2i(25, 25))
	var grid: TrophyDef = TrophyDef.new()
	grid.kind = TrophyDef.Kind.WIN_GRID
	grid.map_ids = [&"kestrel_flats", &"heron_fords"]
	assert_vector(RankTrophySection.progress_of(grid, career)).is_equal(Vector2i(1, 2))
	var lessons: TrophyDef = TrophyDef.new()
	lessons.kind = TrophyDef.Kind.LESSONS
	assert_vector(RankTrophySection.progress_of(lessons, career)).is_equal(Vector2i.ZERO)


func _career(finished: int, wins: int, earned: Array) -> Dictionary:
	return {"format": 1, "finished": finished, "wins": wins, "earned": earned}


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
	_screen.tabs.select(RankScreen.TAB_TROPHIES)
	await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


## Every cell of the grid, on every page.
func _rows() -> Array[Node]:
	return _screen.trophies.list.get_children()


func _row(id: StringName) -> Node:
	for row: Node in _rows():
		if row.name == String(id):
			return row
	fail("no row %s" % id)
	return null


## The text of the label `label_name` in the row of trophy `id`.
func _text(id: StringName, label_name: StringName) -> String:
	return str(_row(id).find_child(String(label_name), true, false).get("text"))


func _label_texts() -> Array[String]:
	var texts: Array[String] = []
	for label: Label in _labels(_screen.column):
		texts.append(label.text)
	for line: Node in _screen.column.find_children("*", "TickerLabel", true, false):
		texts.append((line as TickerLabel).text)
	return texts


func _labels(node: Node) -> Array[Label]:
	var found: Array[Label] = []
	if node is Label:
		found.append(node as Label)
	for child: Node in node.get_children():
		found.append_array(_labels(child))
	return found


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	fail("no profile for %s" % size)
	return null
