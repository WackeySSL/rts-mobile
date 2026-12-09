extends GdUnitTestSuite
## The Missions screen (plan P708, ADR 0056 section 14) on a crafted 6 + 6 catalog: the tabs open
## on `last_side` and save a pick, each tab reads its word and progress, NEXT is the first unwon
## open mission, DONE rows carry their word and stars, a locked row its reason and the lock glyph, a
## locked tap starts nothing, an open tap opens its briefing, whose START starts the mission once
## (P709), and at the six sizes upright and sideways the shown rows stay inside the column with
## tabs of 48 dp and rows of 56 dp and no label clipped (NS14).

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const SAVE_SCRIPT: String = "res://game/meta/save_service.gd"
const SERVICE_SCRIPT: String = "res://game/meta/progression_service.gd"
const Fixture: GDScript = preload("res://tests/meta/support/mission_fixture.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const TOLERANCE_PX: float = 0.5


class FakeFlow:
	extends Node
	var started: Array[StringName] = []

	func start_mission(def: MissionDef) -> Error:
		started.append(def.id)
		await get_tree().process_frame
		return OK


var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _stack: MenuStack
var _screen: MissionsScreen
var _save: Node
var _progression: Node
var _flow: FakeFlow


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_dir = "user://test_missions_screen_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = (load(SAVE_SCRIPT) as GDScript).new()
	_save.call("set_path_override", _dir.path_join("save.cfg"))
	_progression = (load(SERVICE_SCRIPT) as GDScript).new()
	_progression.call("bind", _save, null, null, Fixture.catalog(6))
	_flow = FakeFlow.new()
	add_child(_flow)


func after_test() -> void:
	UiScale.clear_override()
	_close()
	for node: Node in [_save, _progression, _flow]:
		if is_instance_valid(node):
			node.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


## Saves wins: `stars` per mission id.
func _won(stars: Dictionary) -> void:
	var progress: MissionProgress = (_progression.get("missions") as MissionBook).progress()
	for id: StringName in stars:
		progress.record_win(id, int(stars[id]), 1000, 0, 0)
	_save.call("set_section", MissionProgress.SECTION, progress.to_section())


func test_it_opens_on_ironward_the_first_time_and_on_the_saved_side_after() -> void:
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	assert_str(String(_screen.side())).is_equal("fossil")
	assert_str(_text(&"c1m1", &"Title")).is_equal("COLD START")
	_screen.pick_side(&"renew")
	assert_str(_text(&"c2m1", &"Title")).is_equal("SILENT PARKS")
	assert_object(_screen.row(&"c1m1")).is_null()
	_close()
	await _open(_profile_with_window(ScreenSizes.PORTRAIT[0]))
	assert_str(String(_screen.side())).is_equal("renew")
	assert_bool(_tab(&"renew").button_pressed).is_true()
	assert_str(_tab(&"renew").theme_type_variation).is_equal("MenuTabOn")
	assert_bool(_tab(&"fossil").button_pressed).is_false()


func test_tabs_read_their_word_and_progress() -> void:
	_won({&"c1m1": 3, &"c1m2": 1})
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	# Sideways the title and the tabs share a row and a tab reads on one line (NS14).
	assert_bool((_screen.find_child("Head", true, false) as BoxContainer).vertical).is_false()
	assert_str(_tab(&"fossil").text).is_equal("IRONWARD  2/6")
	assert_str(_tab(&"renew").text).is_equal("FACET  0/6")
	assert_object(_tab(&"fossil").icon).is_not_null()
	assert_str(_heading_texts()[0]).is_equal("THE TREADLINE")
	_close()
	UiScale.clear_override()
	# On the upright floor phone the tabs stand under the title, two lines each.
	await _open(UiProfiles.smallest_phone()[&"smallest_portrait"])
	assert_bool((_screen.find_child("Head", true, false) as BoxContainer).vertical).is_true()
	assert_str(_tab(&"fossil").text).is_equal("IRONWARD\n2/6")


func test_next_done_and_locked_rows() -> void:
	_won({&"c1m1": 2})
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	assert_str(_text(&"c1m1", &"State")).is_equal("DONE")
	# The stars alone, no "2/3" beside them (NS14): two lit, one empty.
	assert_str(_text(&"c1m1", &"Stars")).is_equal("")
	assert_int(_end(&"c1m1").get_child_count()).is_equal(MissionDef.MAX_STARS)
	assert_str(_text(&"c1m2", &"State")).is_equal("NEXT")
	assert_str(_text(&"c1m2", &"Play")).is_equal("PLAY ›")
	assert_str(_text(&"c1m3", &"State")).is_equal("Win mission 2 first")
	assert_object(_end(&"c1m3").get_node_or_null("Lock")).is_not_null()
	assert_bool(_screen.row(&"c1m3").disabled).is_true()
	var chapter: MissionChapterDef = Fixture.catalog(6).chapter(1)
	var book: MissionBook = _progression.get("missions")
	assert_str(String(MissionsScreen.next_mission_id(chapter, book))).is_equal("c1m2")


func test_a_locked_tap_starts_nothing_and_an_open_tap_starts_once() -> void:
	await _open(_profile_with_window(ScreenSizes.LANDSCAPE[0]))
	var book: MissionBook = _progression.get("missions")
	_screen.open_mission(book.catalog.find(&"c1m4"))
	await await_idle_frame()
	assert_array(_flow.started).is_empty()
	_screen.row(&"c1m1").pressed.emit()
	_screen.row(&"c1m1").pressed.emit()  # A second tap while the briefing is on top opens none.
	await await_idle_frame()
	var briefing: MissionBriefing = _stack.current() as MissionBriefing
	assert_object(briefing).is_not_null()  # P709: an open tap opens the briefing.
	assert_str(String(briefing.def.id)).is_equal("c1m1")
	assert_int(_stack.depth()).is_equal(3)
	assert_array(_flow.started).is_empty()
	var start: Button = briefing.find_child("StartButton", true, false) as Button
	start.pressed.emit()
	start.pressed.emit()  # A second tap while it starts does nothing.
	await await_idle_frame()
	assert_array(_flow.started).is_equal([&"c1m1"])


func test_rows_fit_the_column_with_48_dp_tabs_and_56_dp_rows_at_the_six_sizes() -> void:
	_won({&"c1m1": 3, &"c1m2": 2, &"c1m3": 1})
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var column: Rect2 = _screen.column.get_global_rect().grow(TOLERANCE_PX)
		for side: StringName in MissionDef.SIDES:
			var tab_font: Font = _tab(side).get_theme_font("font")
			var tab_size: int = _tab(side).get_theme_font_size("font_size")
			for line: String in _tab(side).text.split("\n"):
				(
					assert_float(_tab(side).size.x)
					. override_failure_message("%s tab %s cut" % [size, line])
					. is_greater(
						tab_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tab_size).x
					)
				)
			(
				assert_float(_tab(side).get_global_rect().size.y)
				. override_failure_message("%s tab" % size)
				. is_greater_equal(UiScale.dp(48.0) - TOLERANCE_PX)
			)
			assert_bool(column.encloses(_tab(side).get_global_rect())).is_true()
		for id: StringName in Fixture.catalog(6).chapter(1).missions.map(
			func(def: MissionDef) -> StringName: return def.id
		):
			if not _screen.row(id).is_visible_in_tree():
				continue  # On another page.
			var rect: Rect2 = _screen.row(id).get_global_rect()
			(
				assert_bool(column.encloses(rect))
				. override_failure_message("%s %s outside" % [size, id])
				. is_true()
			)
			assert_float(rect.size.y).is_greater_equal(UiScale.dp(56.0) - TOLERANCE_PX)
		for label: Label in _labels(_screen.column):
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var font: Font = label.get_theme_font("font")
				var width: float = (
					font
					. get_string_size(
						label.text,
						HORIZONTAL_ALIGNMENT_LEFT,
						-1.0,
						label.get_theme_font_size("font_size")
					)
					. x
				)
				(
					assert_float(label.size.x)
					. override_failure_message("%s %s squeezed" % [size, label.text])
					. is_greater_equal(width - TOLERANCE_PX)
				)
			(
				assert_float(label.size.y)
				. override_failure_message("%s %s clipped" % [size, label.text])
				. is_greater_equal(label.get_minimum_size().y - TOLERANCE_PX)
			)
		_close()
		UiScale.clear_override()


## A chapter that outgrows a page pages with the footer pager (NS14): at the two floor phones every
## mission is on exactly one page, the shown rows are 56 dp and inside the column, two columns
## sideways and one upright, and the pager hides when one page holds the chapter.
func test_a_long_chapter_pages_at_the_floors() -> void:
	_progression.call("bind", _save, null, null, Fixture.catalog(9))
	for key: StringName in [&"smallest", &"smallest_portrait"]:
		await _open(UiProfiles.smallest_phone()[key])
		var list: PagedList = _screen.find_child("Rows", true, false) as PagedList
		assert_int(list.columns()).override_failure_message(key).is_equal(
			2 if key == &"smallest" else 1
		)
		assert_int(list.pages()).override_failure_message(key).is_greater(1)
		assert_bool(_screen.pager.visible).override_failure_message(key).is_true()
		var seen: Dictionary[StringName, int] = {}
		for page: int in list.pages():
			await await_idle_frame()
			var column: Rect2 = _screen.column.get_global_rect().grow(TOLERANCE_PX)
			for def: MissionDef in Fixture.catalog(9).chapter(1).missions:
				var button: Button = _screen.row(def.id)
				if not button.is_visible_in_tree():
					continue
				seen[def.id] = seen.get(def.id, 0) + 1
				var rect: Rect2 = button.get_global_rect()
				var label: String = "%s p%d %s" % [key, page, def.id]
				assert_bool(column.encloses(rect)).override_failure_message(label).is_true()
				assert_float(rect.size.y).override_failure_message(label).is_equal_approx(
					UiScale.dp(56.0), 1.0
				)
			_screen.pager_next.pressed.emit()
		assert_int(seen.size()).override_failure_message(key).is_equal(9)
		for id: StringName in seen:
			assert_int(seen[id]).override_failure_message("%s %s" % [key, id]).is_equal(1)
		_close()
		UiScale.clear_override()
	_progression.call("bind", _save, null, null, Fixture.catalog(6))
	await _open(UiProfiles.smallest_phone()[&"smallest"])
	assert_bool(_screen.pager.visible).is_false()  # Six missions: one page sideways.


## The rows fill down each column (the mockup): on every page the left column holds the page's
## first `rows` missions in order, top to bottom, the right column the next ones (NS14), at both
## floors and with a chapter of 6 and of 9.
func test_rows_fill_down_each_column_page_by_page() -> void:
	for count: int in [6, 9]:
		_progression.call("bind", _save, null, null, Fixture.catalog(count))
		for key: StringName in [&"smallest", &"smallest_portrait"]:
			await _open(UiProfiles.smallest_phone()[key])
			var list: PagedList = _screen.find_child("Rows", true, false) as PagedList
			var ids: Array = Fixture.catalog(count).chapter(1).missions.map(
				func(def: MissionDef) -> StringName: return def.id
			)
			for page: int in list.pages():
				await await_idle_frame()
				var first: int = page * list.per_page()
				for slot: int in mini(list.per_page(), ids.size() - first):
					var label: String = "%d %s p%d slot %d" % [count, key, page, slot]
					var here: Rect2 = _screen.row(ids[first + slot]).get_global_rect()
					var top: Rect2 = _screen.row(ids[first]).get_global_rect()
					var column: int = slot / list.page_rows()
					var row: int = slot % list.page_rows()
					var step: Vector2 = here.position - top.position
					assert_bool(column == 0).override_failure_message(label).is_equal(
						is_zero_approx(step.x)
					)
					var row_px: float = UiScale.dp(56.0) + UiScale.dp(MissionsScreen.ROW_GAP_DP)
					assert_float(step.y).override_failure_message(label).is_equal_approx(
						row * row_px, 1.0
					)
				_screen.pager_next.pressed.emit()
			_close()
			UiScale.clear_override()
	_progression.call("bind", _save, null, null, Fixture.catalog(6))


## Every shipped chapter fits one page at the four floor profiles (with and without a cutout, both
## ways): no pager, every mission shown (NS14).
func test_every_shipped_chapter_fits_one_page_at_the_floors() -> void:
	_progression.call("bind", _save, null)  # The shipped catalog.
	var book: MissionBook = _progression.get("missions") as MissionBook
	for key: StringName in [
		&"smallest", &"smallest_portrait", &"smallest_cut", &"smallest_cut_portrait"
	]:
		await _open(UiProfiles.smallest_phone()[key])
		for chapter: MissionChapterDef in book.catalog.chapters:
			_screen.pick_side(chapter.side)
			await await_idle_frame()
			var list: PagedList = _screen.find_child("Rows", true, false) as PagedList
			var label: String = "%s %s" % [key, chapter.side]
			assert_int(list.pages()).override_failure_message(label).is_equal(1)
			assert_bool(_screen.pager.visible).override_failure_message(label).is_false()
			for def: MissionDef in chapter.missions:
				(
					assert_bool(_screen.row(def.id).is_visible_in_tree())
					. override_failure_message("%s %s" % [label, def.id])
					. is_true()
				)
		_close()
		UiScale.clear_override()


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
	_screen = MissionsScreen.new()
	_screen.progression = _progression
	_screen.flow = _flow
	_stack.push(_screen)
	for _frame: int in range(3):
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


func _tab(side: StringName) -> Button:
	return _screen.find_child(String(side), true, false) as Button


func _end(id: StringName) -> Node:
	return _screen.row(id).get_parent().find_child("End", true, false)


## The text of label `part` in the row of mission `id` (Title and State sit in the words box).
func _text(id: StringName, part: StringName) -> String:
	var content: Node = _screen.row(id).get_parent().find_child("Content", true, false)
	var found: Node = content.find_child(String(part), true, false)
	return (found as Label).text if found is Label else ""


func _heading_texts() -> Array[String]:
	var texts: Array[String] = []
	for child: Node in _screen.column.get_children():
		if child is Label:
			texts.append((child as Label).text)
	return texts


func _labels(node: Node) -> Array[Label]:
	var found: Array[Label] = []
	if node is Label and (node as Label).is_visible_in_tree():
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
