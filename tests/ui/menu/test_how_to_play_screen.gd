extends GdUnitTestSuite
## The How to play screen (plan row NS17, ADR 0066, ADR 0044 section 3): three levels, groups then
## sections then paged text, and nothing scrolls. The group list holds the four groups; a section
## list has two columns where the measured room holds them and one otherwise; the text is flowed
## onto pages with nothing lost or doubled, and no word is cut; Back climbs one level and the link
## names where it goes; a turn keeps the first entry in view. Real data, at the four floor
## profiles (both ways, with and without the cutout) and at the six sizes of ADR 0015.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const TOLERANCE_PX: float = 0.5
## A row is a whole pixel taller than its dp, so a list ends a px short.
const ROUND_PX: float = 2.0
const TWO_COLUMNS_DP: float = 540.0  ## What PagedList asks of a room for two columns.

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = false
var _menu: Control
var _stack: MenuStack
var _screen: HowToPlayScreen


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	_quit_on_go_back_before = get_tree().quit_on_go_back
	PrefsRig.begin()


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	UiScale.clear_override()
	_close()
	PrefsRig.end()


func test_the_group_level_lists_the_four_groups_and_no_pager() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		assert_array(_words()).is_equal(["CONTROLS", "BATTLE", "BASE", "MATCH & MENUS"])
		assert_bool(_screen.pager.visible).is_false()
		assert_str(_screen.back_link.text).is_equal("‹ BACK")  # Nothing named below it.
		_close()


func test_a_group_lists_its_sections_in_file_order() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"])
	var help: HelpDef = _screen.help
	for group: StringName in HelpDef.GROUPS:
		await _press(HowToPlayScreen.GROUP_TITLES[group])
		var wanted: Array[String] = []
		for section: HelpSectionDef in help.sections_of(group):
			wanted.append(section.title.to_upper())
		assert_array(await _all_words()).is_equal(wanted)
		assert_str(_screen.back_link.text).is_equal("‹ HOW TO PLAY")
		assert_bool(_screen.on_back()).is_true()
		await await_idle_frame()


func test_the_section_list_has_two_columns_where_the_measured_room_holds_them() -> void:
	var both: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	for profile_name: StringName in both:
		await _open(both[profile_name])
		await _press("CONTROLS")
		var room: float = _screen.page_room_px().x
		var wanted: int = 2 if room >= UiScale.dp(TWO_COLUMNS_DP) - 0.01 else 1
		assert_int(_list().columns()).override_failure_message(profile_name).is_equal(wanted)
		assert_bool(_screen.pager.visible).is_equal(_list().pages() > 1)  # Only a list with pages.
		_close()
	await _open(UiProfiles.portrait()[&"web_tablet_portrait"])
	await _press("CONTROLS")
	assert_int(_list().columns()).is_equal(2)  # A wide room, either way up.


func test_every_entry_is_on_the_pages_in_order_with_nothing_lost() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		var help: HelpDef = _screen.help
		for group: StringName in HelpDef.GROUPS:
			await _press(HowToPlayScreen.GROUP_TITLES[group])
			for section: HelpSectionDef in help.sections_of(group):
				await _press(section.title.to_upper())
				var shown: String = await _all_text()
				var wanted: String = ""
				for entry: HelpEntryDef in section.entries:
					wanted += entry.body
				assert_str(shown).override_failure_message(String(section.id)).is_equal(wanted)
				_screen.on_back()
				await await_idle_frame()
			_screen.on_back()
			await await_idle_frame()
		_close()


func test_no_word_is_cut_and_every_page_is_inside_the_room() -> void:
	for profile: UiMetrics in UiProfiles.smallest_phone().values():
		await _open(profile)
		var help: HelpDef = _screen.help
		for group: StringName in HelpDef.GROUPS:
			await _press(HowToPlayScreen.GROUP_TITLES[group])
			_assert_rows_whole(String(group))
			for section: HelpSectionDef in help.sections_of(group):
				await _press(section.title.to_upper())
				await _visit_pages(String(section.id))
				_screen.on_back()
				await await_idle_frame()
			_screen.on_back()
			await await_idle_frame()
		_close()


func test_the_text_has_its_name_on_top_and_the_pager_in_the_footer() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"])
	await _press("CONTROLS")
	await _press("CAMERA")
	var text: PagedText = _text()
	assert_int(text.page()).is_equal(0)
	assert_bool(_screen.pager.visible).is_true()
	assert_str(_screen.pager_label.text.strip_edges()).is_equal("1 / %d" % text.pages())
	assert_str(_screen.back_link.text).is_equal("‹ CONTROLS")
	var heading: Label = text.get_child(0) as Label
	assert_str(heading.text).is_equal("CAMERA")
	assert_bool(_screen.pager_prev.disabled).is_true()
	_screen.pager_next.pressed.emit()
	await await_idle_frame()
	assert_str(_screen.pager_label.text.strip_edges()).is_equal("2 / %d" % text.pages())
	assert_bool(_screen.pager_prev.disabled).is_false()


func test_back_climbs_one_level_and_the_list_pops() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"])
	assert_int(_stack.depth()).is_equal(2)
	await _press("BASE")
	await _press("ECONOMY")
	assert_object(_screen.open_section).is_not_null()
	_stack.back()  # The Android button: the text closes, the screen stays.
	await await_idle_frame()
	assert_object(_screen.open_section).is_null()
	assert_str(String(_screen.open_group)).is_equal("base")
	assert_str(_screen.back_link.text).is_equal("‹ HOW TO PLAY")
	_stack.back()
	await await_idle_frame()
	assert_str(String(_screen.open_group)).is_empty()
	assert_int(_stack.depth()).is_equal(2)
	_screen.back_link.pressed.emit()  # On the groups the link leaves the screen.
	await await_idle_frame()
	assert_int(_stack.depth()).is_equal(1)


func test_the_back_button_at_the_root_asks_the_quit_question() -> void:
	await _open(UiProfiles.smallest_phone()[&"smallest"])
	_stack.pop()
	await await_idle_frame()
	_stack.replace(HowToPlayScreen.new())
	await await_idle_frame()
	await await_idle_frame()
	var how_to: HowToPlayScreen = _stack.current() as HowToPlayScreen
	assert_int(_stack.depth()).is_equal(1)
	how_to.back_link.pressed.emit()
	await await_idle_frame()
	assert_bool(_stack.is_asking_to_quit()).is_true()


func test_a_turn_keeps_the_first_entry_of_the_open_page_in_view() -> void:
	var floors: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	await _open(floors[&"smallest"])
	await _press("MATCH & MENUS")
	await _press("MENUS")
	var text: PagedText = _text()
	for _step: int in 4:
		text.go(1)
	var before_block: int = text.first_block()
	assert_int(before_block).is_greater(0)
	await _turn_to(floors[&"smallest_portrait"])
	assert_int(_text().first_block()).is_less_equal(before_block)
	assert_int(_text().page()).is_greater(0)
	await _turn_to(floors[&"smallest"])
	assert_int(_text().first_block()).is_less_equal(before_block)
	assert_int(_text().page()).is_greater(0)


func test_the_levels_fit_at_the_six_sizes() -> void:
	for size: Vector2i in ScreenSizes.ALL:
		await _open(_profile_with_window(size))
		var label: String = str(size)
		await _assert_fits(label + " groups")
		await _press("CONTROLS")
		await _assert_fits(label + " sections")
		await _press("CAMERA")
		await _assert_fits(label + " text")
		_close()


## ---- Helpers ----


func _assert_fits(label: String) -> void:
	await await_idle_frame()
	var found: Array[String] = Cases.find(_screen)
	assert_array(found).override_failure_message("%s: %s" % [label, found]).is_empty()


## Every row of the open list is whole: inside the list, inside its cell and wide enough for its
## text (a row never cuts a word, and none runs into its neighbour).
func _assert_rows_whole(label: String) -> void:
	var list: PagedList = _list()
	var area: Rect2 = list.get_global_rect().grow(ROUND_PX)
	var rows: Array[Button] = _buttons()
	for button: Button in rows:
		var rect: Rect2 = button.get_global_rect()
		var name_in: String = (
			"%s %s %s in %s min %s" % [label, button.text, rect, area, button.get_minimum_size()]
		)
		assert_bool(area.encloses(rect)).override_failure_message(name_in).is_true()
		assert_float(rect.size.x).override_failure_message(name_in).is_greater_equal(
			button.get_minimum_size().x - TOLERANCE_PX
		)
		for other: Button in rows:
			if other != button:
				assert_bool(rect.grow(-TOLERANCE_PX).intersects(other.get_global_rect())).is_false()


## Walks every page of the open text: each label shows all its lines and the page stays in the
## room the screen gave it (its title included).
func _visit_pages(label: String) -> void:
	var text: PagedText = _text()
	var view: Rect2 = _screen.scroll.get_global_rect().grow(TOLERANCE_PX)
	var count: int = 0
	while true:
		await await_idle_frame()
		var page_label: String = "%s page %d" % [label, text.page()]
		(
			assert_bool(view.encloses(text.get_global_rect()))
			. override_failure_message(page_label)
			. is_true()
		)
		for node: Node in text.get_children():
			var line: Label = node as Label
			if line == null or not line.visible:
				continue
			(
				assert_bool(
					text.get_global_rect().grow(TOLERANCE_PX).encloses(line.get_global_rect())
				)
				. override_failure_message(
					(
						"%s %s %s in %s"
						% [
							page_label,
							line.text.left(20),
							line.get_global_rect(),
							text.get_global_rect()
						]
					)
				)
				. is_true()
			)
			assert_float(line.size.y).override_failure_message(page_label).is_greater_equal(
				line.get_minimum_size().y - TOLERANCE_PX
			)
			assert_int(line.get_visible_line_count()).is_equal(line.get_line_count())
			assert_bool(line.clip_text).is_false()
		count += 1
		if not text.has_next() or count > 200:
			break
		text.go(1)


## The words of the rows on every page of the open list, in order.
func _all_words() -> Array[String]:
	var out: Array[String] = []
	_rewind()
	while true:
		await await_idle_frame()
		out.append_array(_words())
		if not _screen.pager.visible or _screen.pager_next.disabled:
			break
		_screen.pager_next.pressed.emit()
	return out


## The body text of every page of the open section, put together.
func _all_text() -> String:
	var out: String = ""
	var text: PagedText = _text()
	while true:
		await await_idle_frame()
		for body: Label in text.body_labels():
			out += body.text
		if not text.has_next():
			break
		text.go(1)
	return out


func _rewind() -> void:
	while _screen.pager.visible and not _screen.pager_prev.disabled:
		_screen.pager_prev.pressed.emit()


func _words() -> Array[String]:
	var out: Array[String] = []
	for button: Button in _buttons():
		out.append(button.text)
	return out


func _buttons() -> Array[Button]:
	var out: Array[Button] = []
	for node: Node in _screen.column.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and not node.is_queued_for_deletion():
			out.append(node as Button)
	return out


## Presses the row reading `word` (turning the list's pages on from the first until it shows).
func _press(word: String) -> void:
	await await_idle_frame()
	_rewind()
	while true:
		await await_idle_frame()
		for button: Button in _buttons():
			if button.text == word:
				button.pressed.emit()
				await await_idle_frame()
				await await_idle_frame()
				return
		(
			assert_bool(_screen.pager_next.disabled)
			. override_failure_message("no row " + word)
			. is_false()
		)
		_screen.pager_next.pressed.emit()


func _list() -> PagedList:
	return _screen.column.find_children("*", "PagedList", true, false)[0] as PagedList


func _text() -> PagedText:
	return _screen.column.find_children("*", "PagedText", true, false)[0] as PagedText


func _turn_to(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	await await_idle_frame()
	await await_idle_frame()


## A menu with a root screen and the How to play screen on top of it, on the real data.
func _open(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(MenuScreen.new())
	await await_idle_frame()
	_screen = HowToPlayScreen.new()
	_stack.push(_screen)
	await await_idle_frame()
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
	return null
