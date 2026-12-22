extends GdUnitTestSuite
## The Rank screen (plan P664, ADR 0052 section 3): the RANK tab's ladder (row 273) equals the
## numbers of `Progression` and follows `xp_changed` (its layout is test_rank_ladder's), 48 dp
## targets inside the safe area at the six sizes, BACK popping the stack, and the tabs of plan row
## NS16 (one pane each, the pager on a paged tab with two pages or more).

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5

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
	_dir = "user://test_rank_screen_%d" % Time.get_ticks_usec()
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


func test_the_content_equals_progressions_numbers() -> void:
	_save.call("set_section", &"progress", {"xp": 110})
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	var ladder: RankLadder = _screen.ladder
	assert_array(_label_texts()).contains(["COMMANDER", "HOW YOU EARN XP"])
	assert_str(ladder.title.text).is_equal("RANK 2  SCOUT")
	assert_float(ladder.bar.min_value).is_equal(float(_progression.call("rank_floor_xp")))
	assert_float(ladder.bar.max_value).is_equal(float(_progression.call("next_rank_xp")))
	assert_float(ladder.bar.value).is_equal(110.0)
	assert_str(ladder.numbers.text).is_equal("10 / 150 XP")  # Inside the rank, as the bar.
	assert_str(ladder.to_next.text).is_equal("140 XP to Lancer")
	var names: Array[String] = []
	for index: int in ladder.names.size():
		names.append(ladder.names[index].text)
		assert_int(ladder.badges[index].rank).is_equal(index + 1)
	var titles: Array = Array(
		(load("res://data/meta/progression.tres") as ProgressionDef).rank_titles
	)
	assert_array(names).is_equal(titles.map(func(word: String) -> String: return word.to_upper()))


## Each rank's badge and what it opens: the ranks below the player's earned, the ones above locked,
## with the padlock to match; a rank that opens nothing has no words.
func test_the_badges_and_the_padlocks_follow_the_rank() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var ladder: RankLadder = _screen.ladder
	for total: int in [0, 110, 600, 5000]:
		_save.call("set_section", &"progress", {"xp": total})
		_progression.emit_signal("xp_changed")
		var rank: int = int(_progression.call("rank"))
		for index: int in ladder.badges.size():
			var at: int = index + 1
			var state: RankBadge.State = RankBadge.State.CURRENT
			if at != rank:
				state = RankBadge.State.EARNED if at < rank else RankBadge.State.LOCKED
			var label: String = "%d xp, rank %d" % [total, at]
			assert_int(ladder.badges[index].state).override_failure_message(label).is_equal(state)
			var note: UnlockNote = ladder.notes[index]
			var art: Texture2D = UnlockNote.OPEN_ART if at <= rank else UnlockNote.LOCK_ART
			assert_object(note.glyph.texture).override_failure_message(label).is_same(art)
			assert_bool(note.glyph.visible).is_equal(note.label.text != "")
	var opens: Array[String] = []
	for note: UnlockNote in ladder.notes:
		opens.append(note.label.text.replace("\n", " "))
	assert_array(opens).is_equal(["", "River Valley", "Hard opponent", "High Ground", "", "", ""])
	assert_str(ladder.numbers.text).is_equal("5000 XP")  # The top rank: the total, no next.
	assert_str(ladder.to_next.text).is_empty()


func test_the_bar_at_a_rank_floor_is_empty_and_follows_xp_changed() -> void:
	_save.call("set_section", &"progress", {"xp": 250})
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var ladder: RankLadder = _screen.ladder
	assert_str(ladder.title.text).contains("RANK 3")
	assert_float(ladder.bar.value).is_equal(ladder.bar.min_value)
	_save.call("set_section", &"progress", {"xp": 300})
	_progression.emit_signal("xp_changed")
	assert_float(ladder.bar.value).is_equal(300.0)
	assert_str(ladder.numbers.text).is_equal("50 / 250 XP")


func test_every_target_is_48_dp_and_inside_the_safe_area_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var safe: Rect2 = UiScale.safe_rect_base().grow(TOLERANCE_PX)
		(
			assert_bool(safe.encloses(_screen.scroll.get_global_rect()))
			. override_failure_message(str(size))
			. is_true()
		)
		var column: Rect2 = _screen.column.get_global_rect()
		assert_float(column.end.x).override_failure_message(str(size)).is_less_equal(safe.end.x)
		var back: Button = _screen.back_link
		var in_row: bool = _screen.link_in_title_row()  # P897: beside the tabs where they fit.
		assert_bool(_screen.top_bar.visible).override_failure_message(str(size)).is_equal(
			not in_row
		)
		assert_float(back.get_global_rect().size.y).is_greater_equal(
			UiScale.dp(48.0) - TOLERANCE_PX
		)
		(
			assert_bool(safe.encloses(back.get_global_rect()))
			. override_failure_message(str(size))
			. is_true()
		)
		var top: float = (
			_screen.tabs.get_global_rect().position.y
			if in_row
			else _screen.scroll.get_global_rect().position.y
		)
		(  # P897: on top, above the content (or level with the tabs, beside them).
			assert_float(back.get_global_rect().position.y)
			. override_failure_message(str(size))
			. is_less_equal(top + TOLERANCE_PX)
		)
		_close()
		UiScale.clear_override()


func test_the_back_link_pops_the_stack() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	assert_str(_screen.back_link.text).is_not_empty()
	var depth: int = _stack.depth()
	_screen.back_link.pressed.emit()
	assert_int(_stack.depth()).is_equal(depth - 1)


## Three tabs, RANK open first; each shows its own pane alone. RANK has no pager; a paged tab shows
## the pager exactly while its body has two pages or more, and the pager turns that body.
func test_each_tab_shows_its_pane_and_the_pager_follows_its_pages() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var words: Array[String] = []
	for button: Node in _screen.tabs.get_children():
		words.append((button as Button).tooltip_text)
	assert_array(words).is_equal(["RANK", "TROPHIES", "RECORD"])
	assert_int(_screen.tabs.selected).is_equal(RankScreen.TAB_RANK)
	for index: int in 3:
		_screen.tabs.select(index)
		await await_idle_frame()
		for at: int in 3:
			assert_bool(_screen.panes[at].visible).override_failure_message(str(index)).is_equal(
				at == index
			)
		var view: PagedView = _screen.paged_view(index)
		if view == null:
			assert_bool(_screen.pager.visible).is_false()
			continue
		var pages: int = int(view.call(&"pages"))
		assert_bool(_screen.pager.visible).override_failure_message(str(index)).is_equal(pages > 1)
		if pages > 1:
			_screen.pager_next.pressed.emit()
			assert_int(int(view.call(&"page"))).is_equal(1)
			assert_str(_screen.pager_label.text.strip_edges()).is_equal("2 / %d" % pages)
	assert_object(_screen.paged_view(RankScreen.TAB_TROPHIES)).is_same(_screen.trophies.list)
	assert_object(_screen.paged_view(RankScreen.TAB_RECORD)).is_same(_screen.record)


## The paged body's reserved height is what stands above it: the title, the tabs and, on
## TROPHIES, the earned count, each with the column's separation.
func test_the_reserved_height_is_what_stands_above_the_body() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	var sep: float = float(_screen.column.get_theme_constant(&"separation"))
	var above: float = (
		_screen._title.get_combined_minimum_size().y
		+ _screen.tabs.get_combined_minimum_size().y
		+ 2.0 * sep
	)
	var plate: float = (
		_screen.plates[RankScreen.TAB_RECORD].get_theme_stylebox(&"panel").get_minimum_size().y
	)
	assert_float(plate).is_greater(0.0)
	_screen.tabs.select(RankScreen.TAB_RECORD)
	assert_float(_screen.record.reserved_px).is_equal_approx(above + plate, 0.01)
	_screen.tabs.select(RankScreen.TAB_TROPHIES)
	var heading: float = (
		_screen.trophies.heading.get_combined_minimum_size().y
		+ float(_screen.trophies.get_theme_constant(&"separation"))
	)
	assert_float(_screen.trophies.list.reserved_px).is_equal_approx(above + plate + heading, 0.01)


## The TROPHIES and RECORD bodies stand on the dark section plate (the hints read over the menu
## picture). The trophies' room is the plate's inside: the body fits it, the plate fits the column
## (the record's own fit is test_rank_progress's).
func test_the_paged_bodies_stand_on_a_plate_inside_the_column() -> void:
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]]:
		await _open(_profile_with_window(size))
		for index: int in [RankScreen.TAB_TROPHIES, RankScreen.TAB_RECORD]:
			_screen.tabs.select(index)
			await await_idle_frame()
			var plate: PanelContainer = _screen.plates[index]
			var label: String = "%s tab %d" % [size, index]
			assert_str(String(plate.theme_type_variation)).is_equal("MenuSectionPlate")
			var view: Control = _screen.paged_view(index)
			assert_bool(plate.is_ancestor_of(view)).override_failure_message(label).is_true()
			if index == RankScreen.TAB_RECORD:
				continue  # The record sizes to its plate, so a rect test there always holds.
			var column: Rect2 = _screen.column.get_global_rect().grow(TOLERANCE_PX)
			var box: Rect2 = plate.get_global_rect()
			assert_bool(column.encloses(box)).override_failure_message(label).is_true()
			(
				assert_bool(box.grow(TOLERANCE_PX).encloses(view.get_global_rect()))
				. override_failure_message(label)
				. is_true()
			)
		_close()
		UiScale.clear_override()


## A turn while a paged tab is open, then the screen popped and freed in the same frame: no
## error and no orphan.
func test_a_screen_freed_after_a_turn_leaves_nothing_behind() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	var screen: RankScreen = _screen
	screen.tabs.select(RankScreen.TAB_RECORD)
	var other: UiMetrics = _profile_with_window(ScreenSizes.LANDSCAPE[0])
	UiScale.set_override(other)
	get_window().size = other.window_size
	await await_idle_frame()
	_stack.back()
	_close()  # Freed in the same frame.
	assert_bool(is_instance_valid(screen)).is_false()
	for _frame: int in range(4):
		await await_idle_frame()
	# Reaching here without a script error is the check; gdUnit reports an orphan as a failure.


func _open(profile: UiMetrics) -> void:
	assert_object(profile).is_not_null()
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(MenuScreen.new())  # Something below, so BACK has a screen to return to.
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


func _label_texts() -> Array[String]:
	var texts: Array[String] = []
	_collect(_screen.column, texts)
	return texts


func _collect(node: Node, into: Array[String]) -> void:
	if node is Label:
		into.append((node as Label).text)
	for child: Node in node.get_children():
		_collect(child, into)


func _profile_with_window(size: Vector2i) -> UiMetrics:
	for profiles: Dictionary[StringName, UiMetrics] in [UiProfiles.all(), UiProfiles.portrait()]:
		for profile_name: StringName in profiles:
			if profiles[profile_name].window_size == size:
				return profiles[profile_name]
	fail("no profile for %s" % size)
	return null
