extends GdUnitTestSuite
## The CREDITS & LICENCES level (plan row NS18, ADR 0066): two tabs of paged entries, each entry
## opening its text, and the text the one scroll of any menu (Michael's exception 5b), with its bar
## always shown. Run at the four floor profiles of the smallest phone: sideways and upright, with
## and without the 32 dp cutout.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const ShortCatalog: GDScript = preload("res://tests/ui/menu/support/short_licence_catalog.gd")
const LongCatalog: GDScript = preload("res://tests/ui/menu/support/long_licence_catalog.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const LONG_ENTRY: String = "Godot copyright"
const SWIPE_DP: float = 160.0
const SWIPE_STEPS: int = 8

var _window_size_before: Vector2i
var _quit_on_go_back_before: bool = false
var _menu: Control
var _stack: MenuStack
var _screen: LicencesScreen


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	UiStateGuard.restore(get_window(), _window_size_before)


func before_test() -> void:
	_quit_on_go_back_before = get_tree().quit_on_go_back


func after_test() -> void:
	get_tree().quit_on_go_back = _quit_on_go_back_before
	_close()
	UiStateGuard.restore(get_window(), _window_size_before)


func test_every_entry_is_on_exactly_one_tab_and_one_page() -> void:
	for profile_name: StringName in _floors():
		await _open(_floors()[profile_name], _catalog())
		var seen: Dictionary[String, String] = {}
		for tab: int in LicencesScreen.TAB_WORDS.size():
			await _select(tab)
			var pages: int = 0
			while true:
				pages += 1
				for title: String in _row_titles():
					var where: String = "%s tab %d page %d" % [profile_name, tab, pages]
					assert_bool(seen.has(title)).override_failure_message(where + title).is_false()
					seen[title] = where
				if not _next().is_visible_in_tree() or _next().disabled:
					break
				_next().pressed.emit()
				await Cases.frames(2)
		var wanted: Array[String] = []
		for entry: LicenceEntry in _catalog().build():
			wanted.append(entry.title.to_upper())
		var got: Array[String] = []
		got.assign(seen.keys())
		wanted.sort()
		got.sort()
		assert_array(got).override_failure_message(str(profile_name)).is_equal(wanted)
		_close()


func test_the_tabs_split_credits_from_licences_and_the_pager_shows_only_above_one_page() -> void:
	for profile_name: StringName in _floors():
		var label: String = str(profile_name)
		await _open(_floors()[profile_name], _catalog())
		assert_int(_screen.tab).override_failure_message(label).is_equal(0)
		assert_array(_row_titles()).override_failure_message(label).is_equal(
			["GAME ART AND AUDIO", "ASSET CREDITS (CC BY)", "VOICES", "AI MUSIC"]
		)
		assert_bool(_screen.pager.visible).override_failure_message(label + " credits").is_false()
		await _select(1)
		assert_bool(_screen.pager.visible).override_failure_message(label + " licences").is_true()
		assert_str(_screen.pager_label.text).override_failure_message(label).starts_with(" 1 / ")
		assert_array(_row_titles()).override_failure_message(label).not_contains(["VOICES"])
		_close()


func test_a_tab_with_room_for_every_row_shows_no_pager() -> void:
	await _open(_floors()[&"smallest_portrait"], ShortCatalog.new())
	await _select(1)
	assert_bool(_screen.pager.visible).is_false()
	assert_int(_row_titles().size()).is_equal(2)


func test_every_entry_opens_its_reflowed_text_with_the_back_link_naming_its_tab() -> void:
	await _open(_floors()[&"smallest_cut"], _catalog())
	for tab: int in LicencesScreen.TAB_WORDS.size():
		await _select(tab)
		for entry: LicenceEntry in _screen.entries_of(tab):
			await _open_entry(entry)
			assert_object(_screen.open_entry).override_failure_message(entry.title).is_same(entry)
			# The text as `LicenceReflow` shows it (the credit lines, a record per line, as stored,
			# but for a CRLF file's line ends): the labels wrap by line feed.
			var wanted: String = entry.text.replace("\r\n", "\n")
			if entry.reflow:
				wanted = LicenceReflow.for_display(entry.text)
			assert_str(_shown_text()).override_failure_message(entry.title).is_equal(wanted)
			assert_str(_screen.back_link.text).is_equal("‹ " + LicencesScreen.TAB_WORDS[tab])
			assert_bool(_screen.pager.visible).override_failure_message(entry.title).is_false()
			_screen.back_link.pressed.emit()
			await Cases.frames(2)
			assert_object(_screen.open_entry).is_null()


func test_the_bar_is_shown_and_wide_on_a_long_text_and_on_a_short_one_at_the_floors() -> void:
	for profile_name: StringName in _floors():
		var label: String = str(profile_name)
		await _open(_floors()[profile_name], _catalog())
		await _select(1)
		await _open_entry(_entry(LONG_ENTRY))
		var scroll: ScrollContainer = _screen.text_scroll
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		assert_int(scroll.vertical_scroll_mode).is_equal(ScrollContainer.SCROLL_MODE_SHOW_ALWAYS)
		assert_int(scroll.horizontal_scroll_mode).is_equal(ScrollContainer.SCROLL_MODE_DISABLED)
		assert_bool(bar.is_visible_in_tree()).override_failure_message(label + " bar").is_true()
		assert_float(bar.size.x).override_failure_message(label).is_greater_equal(
			UiScale.dp(Cases.ALLOWED_BAR_DP) - 0.5
		)
		assert_float(bar.max_value).override_failure_message(label).is_greater(bar.page * 2.0)
		# The grabber keeps a length a finger finds, however long the text.
		assert_float(bar.get_theme_stylebox(&"grabber").get_minimum_size().y).is_greater_equal(
			UiScale.dp(LicencesScreen.GRAB_MIN_DP) - 0.5
		)
		assert_array(Cases.allowed_problems(scroll, label)).is_empty()
		_screen.back_link.pressed.emit()
		await Cases.frames(2)
		await _select(0)
		await _open_entry(_entry("Voices"))  # One sentence: the bar still shows, with no range.
		assert_bool(_screen.text_scroll.get_v_scroll_bar().is_visible_in_tree()).is_true()
		assert_array(Cases.allowed_problems(_screen.text_scroll, label)).is_empty()
		_close()


func test_one_finger_drag_scrolls_the_text_and_never_sideways() -> void:
	for profile_name: StringName in _floors():
		var label: String = str(profile_name)
		await _open(_floors()[profile_name], _catalog())
		await _select(1)
		await _open_entry(_entry(LONG_ENTRY))
		var scroll: ScrollContainer = _screen.text_scroll
		var from: Vector2 = scroll.get_global_rect().get_center()
		await _swipe(from, from + Vector2(UiScale.dp(SWIPE_DP), 0.0))
		assert_int(scroll.scroll_vertical).override_failure_message(label + " sideways").is_equal(0)
		await _swipe(from, from + Vector2(0.0, -UiScale.dp(SWIPE_DP)))
		assert_int(scroll.scroll_vertical).override_failure_message(label).is_greater(0)
		assert_int(scroll.scroll_horizontal).is_equal(0)
		_close()


func test_back_goes_from_a_text_to_its_tab_and_page_then_up_a_level() -> void:
	await _open(_floors()[&"smallest"], _catalog())
	await _select(1)
	var last: LicenceEntry = _screen.entries_of(1)[_screen.entries_of(1).size() - 1]
	await _open_entry(last)  # On a later page: Back returns to that page, not the first.
	assert_int(_stack.depth()).is_equal(2)
	_stack.back()
	await Cases.frames(2)
	assert_object(_screen.open_entry).is_null()
	assert_int(_screen.tab).is_equal(1)
	assert_array(_row_titles()).contains([last.title.to_upper()])
	assert_int(_stack.depth()).is_equal(2)
	_stack.back()
	await Cases.frames(2)
	assert_int(_stack.depth()).is_equal(1)


func test_the_back_link_of_a_list_pops_to_the_screen_below() -> void:
	await _open(_floors()[&"smallest_portrait"], _catalog())
	assert_str(_screen.back_link.text).is_equal("‹ BACK")  # The plain screen under it.
	_screen.back_link.pressed.emit()
	await Cases.frames(2)
	assert_int(_stack.depth()).is_equal(1)


func test_every_visible_row_fits_its_cell_and_stays_inside_the_list_at_the_floors() -> void:
	for profile_name: StringName in _floors():
		for catalog: LicenceCatalog in [_catalog(), LongCatalog.new()]:
			await _open(_floors()[profile_name], catalog)
			for tab: int in LicencesScreen.TAB_WORDS.size():
				await _select(tab)
				while true:
					_assert_rows_fit("%s tab %d" % [profile_name, tab])
					if not _next().is_visible_in_tree() or _next().disabled:
						break
					_next().pressed.emit()
					await Cases.frames(2)
			_close()


## A row that needs 300 dp never shares a row with another at the floors: the list falls back to
## one column wherever two would be narrower than the row's own words.
func test_a_long_title_drops_the_list_to_one_column_where_two_would_cut_it() -> void:
	for profile_name: StringName in _floors():
		await _open(_floors()[profile_name], LongCatalog.new())
		await _select(1)
		var list: PagedList = _list()
		var label: String = str(profile_name)
		var widest: float = 0.0
		for button: Button in _row_buttons():
			widest = maxf(widest, _needed_px(button))
		var two_fit: bool = (list.size.x - UiScale.dp(list.gap_dp)) / 2.0 >= widest
		assert_bool(two_fit).override_failure_message(label + " title too short").is_false()
		assert_int(list.columns()).override_failure_message(label + " one column").is_equal(1)
		_close()


func test_the_title_of_every_entry_fits_its_text_screen_at_the_floors() -> void:
	for profile_name: StringName in _floors():
		await _open(_floors()[profile_name], _catalog())
		for entry: LicenceEntry in _catalog().build():
			await _select(0 if entry.credit else 1)
			await _open_entry(entry)
			var title: Label = _screen.column.find_children("*", "Label", false, false)[0]
			assert_float(title.size.x).override_failure_message(entry.title).is_less_equal(
				_screen.column.size.x + 0.5
			)
			(
				assert_int(title.get_visible_line_count())
				. override_failure_message(entry.title)
				. is_equal(title.get_line_count())
			)
			assert_bool(title.clip_text).is_false()
			_screen.back_link.pressed.emit()
			await Cases.frames(2)
		_close()


func test_a_turn_keeps_the_open_entry_the_tab_and_the_place_in_the_text() -> void:
	await _open(_floors()[&"smallest"], _catalog())
	await _select(1)
	await _open_entry(_entry(LONG_ENTRY))
	var entry: LicenceEntry = _screen.open_entry
	var scroll: TouchScroll = _screen.text_scroll
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	scroll.scroll_vertical = int((bar.max_value - bar.page) / 2.0)
	await Cases.frames(2)
	var kept: int = scroll.scroll_vertical
	assert_int(kept).is_greater(0)
	var upright: UiMetrics = _floors()[&"smallest_portrait"]
	UiScale.set_override(upright)
	get_window().size = upright.window_size
	await Cases.frames(4)
	assert_object(_screen.open_entry).is_same(entry)
	assert_int(_screen.tab).is_equal(1)
	assert_object(_screen.text_scroll).is_same(scroll)
	var range_now: int = int(maxf(bar.max_value - bar.page, 0.0))
	assert_int(scroll.scroll_vertical).is_equal(mini(kept, range_now))
	assert_float(_screen.scroll.get_v_scroll_bar().max_value).is_less_equal(
		_screen.scroll.get_v_scroll_bar().page
	)


func test_the_tabs_are_words_only_and_the_open_one_is_pressed() -> void:
	await _open(_floors()[&"smallest_portrait"], _catalog())
	var words: Array[String] = []
	for node: Node in _screen.tabs.get_children():
		var button: Button = node as Button
		words.append((button.find_child("Word", true, false) as Label).text)
		assert_bool(button.button_pressed).is_equal(words.size() - 1 == _screen.tab)
	assert_array(words).is_equal(["CREDITS", "LICENCES"])


func test_a_text_is_cut_into_chunks_that_keep_every_character() -> void:
	await _open(_floors()[&"smallest_portrait"], _catalog())
	var paragraph: String = "x".repeat(900)
	var text: String = "\n\n".join(PackedStringArray([paragraph, paragraph, paragraph, "end"]))
	var chunks: PackedStringArray = _screen._chunks(text)
	assert_int(chunks.size()).is_equal(2)
	assert_str("\n\n".join(chunks)).is_equal(text)


func test_one_paragraph_longer_than_a_chunk_stays_whole_on_its_own() -> void:
	await _open(_floors()[&"smallest_portrait"], _catalog())
	var long_paragraph: String = "y".repeat(LicencesScreen.CHUNK_CHARS + 500)
	var chunks: PackedStringArray = _screen._chunks("a\n\n" + long_paragraph + "\n\nb")
	assert_int(chunks.size()).is_equal(3)
	assert_str(chunks[1]).is_equal(long_paragraph)


func _floors() -> Dictionary[StringName, UiMetrics]:
	return UiProfiles.smallest_phone()


## Every row of the build, whatever the machine: the Android and kernel rows both on.
func _catalog() -> LicenceCatalog:
	var catalog: LicenceCatalog = LicenceCatalog.new()
	catalog.android = true
	catalog.kernels = true
	return catalog


func _entry(title: String) -> LicenceEntry:
	for entry: LicenceEntry in _catalog().build():
		if entry.title == title:
			return entry
	fail("no entry " + title)
	return LicenceEntry.new()


func _row_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for node: Node in _screen.column.find_children("*", "Button", true, false):
		var button: Button = node as Button
		var in_tabs: bool = button.get_parent() == _screen.tabs
		if button.is_visible_in_tree() and not in_tabs and not button.is_queued_for_deletion():
			out.append(button)
	return out


func _row_titles() -> Array[String]:
	var out: Array[String] = []
	for button: Button in _row_buttons():
		out.append(button.text)
	return out


func _list() -> PagedList:
	return _screen.column.find_children("*", "PagedList", false, false)[0] as PagedList


## What the row's title needs: its text in the real (scaled) font plus the style's side margins.
func _needed_px(button: Button) -> float:
	var font: Font = button.get_theme_font(&"font")
	var size: int = button.get_theme_font_size(&"font_size")
	var words: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return words + button.get_theme_stylebox(&"normal").get_minimum_size().x


## Every visible row is as wide as its title needs, inside the list sideways, clear of the others.
func _assert_rows_fit(label: String) -> void:
	var list: PagedList = _list()
	var cell: float = (
		(list.size.x - UiScale.dp(list.gap_dp) * float(list.columns() - 1)) / float(list.columns())
	)
	var rects: Array[Rect2] = []
	var box: Rect2 = list.get_global_rect().grow(0.5)
	for button: Button in _row_buttons():
		var need: float = _needed_px(button)
		(
			assert_float(need)
			. override_failure_message(
				"%s %s needs %.1f of a %.1f cell" % [label, button.text, need, cell]
			)
			. is_less_equal(cell + 0.5)
		)
		var rect: Rect2 = button.get_global_rect()
		(
			assert_bool(rect.position.x >= box.position.x and rect.end.x <= box.end.x)
			. override_failure_message(
				"%s %s leaves the list sideways: %s of %s" % [label, button.text, rect, box]
			)
			. is_true()
		)
		for other: Rect2 in rects:
			(
				assert_bool(rect.grow(-0.5).intersects(other.grow(-0.5)))
				. override_failure_message("%s %s overlaps a neighbour" % [label, button.text])
				. is_false()
			)
		rects.append(rect)


func _next() -> Button:
	return _screen.pager_next


func _select(tab: int) -> void:
	(_screen.tabs.get_child(tab) as BaseButton).pressed.emit()
	await Cases.frames(2)


## Turns the open tab to the page holding `entry` and presses its row.
func _open_entry(entry: LicenceEntry) -> void:
	var word: String = entry.title.to_upper()
	while _screen.pager_prev.is_visible_in_tree() and not _screen.pager_prev.disabled:
		_screen.pager_prev.pressed.emit()
		await Cases.frames(1)
	while true:
		for button: Button in _row_buttons():
			if button.text == word:
				button.pressed.emit()
				await Cases.frames(2)
				return
		if not _next().is_visible_in_tree() or _next().disabled:
			break
		_next().pressed.emit()
		await Cases.frames(1)
	fail("no row " + word)


## The labels of the open text, joined as the chunks were cut.
func _shown_text() -> String:
	var parts: PackedStringArray = []
	for node: Node in _screen.text_scroll.find_children("*", "Label", true, false):
		parts.append((node as Label).text)
	return "\n\n".join(parts)


func _open(profile: UiMetrics, catalog: LicenceCatalog) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	_stack = _menu.get_node("MenuStack") as MenuStack
	_stack.slide_ms = 0
	_stack.push(MenuScreen.new())
	await await_idle_frame()
	_screen = LicencesScreen.new()
	_screen.catalog = catalog
	_stack.push(_screen)
	await Cases.frames(3)


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null
	UiScale.clear_override()


## One finger: press at `from`, move to `to` in steps, release there.
func _swipe(from: Vector2, to: Vector2) -> void:
	_touch(from, true)
	await await_idle_frame()
	for i: int in range(1, SWIPE_STEPS + 1):
		_drag(from.lerp(to, float(i) / SWIPE_STEPS), (to - from) / SWIPE_STEPS)
		await await_idle_frame()
	_touch(to, false)
	await await_idle_frame()


func _touch(position: Vector2, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 0
	event.position = position
	event.pressed = pressed
	get_window().push_input(event)


func _drag(position: Vector2, relative: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = 0
	event.position = position
	event.relative = relative
	get_window().push_input(event)
