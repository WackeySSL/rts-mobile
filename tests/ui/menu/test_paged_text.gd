extends GdUnitTestSuite
## Plan row NS7 (ADR 0066 section 6): `PagedText`. Every block is on the pages in order with
## nothing lost or doubled; no page is taller than its room at both floor phones (with their
## cutout twins) and on a tablet; a block taller than a page goes on over the next; a turn keeps the
## text in view; the footer pager reads right; turning pages allocates no object. One case uses
## the real text of `data/help/how_to_play.tres`, so the measuring is real.

const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
const HELP_PATH: String = "res://data/help/how_to_play.tres"
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const PrefsRig: GDScript = preload("res://tests/support/prefs_rig.gd")
const Stage: GDScript = preload("res://tests/ui/menu/support/paged_text_stage_screen.gd")
const NamedRoot: GDScript = preload("res://tests/ui/menu/support/named_root_screen.gd")
const TOLERANCE_PX: float = 1.0
const WORDS: String = "tap the lone tank at the left edge and it should select on the first tap "

var _window_size_before: Vector2i
var _menu: Control
var _stack: MenuStack
var _stage: MenuScreen
var _text: PagedText


func before() -> void:
	_window_size_before = get_window().size


func after() -> void:
	get_window().size = _window_size_before


func before_test() -> void:
	PrefsRig.begin()


func after_test() -> void:
	UiScale.clear_override()
	_close()
	PrefsRig.end()


func _keys() -> Array[StringName]:
	return [
		&"smallest",
		&"smallest_portrait",
		&"smallest_cut",
		&"smallest_cut_portrait",
		&"tablet",
		&"tablet_portrait"
	]


func _profile(key: StringName) -> UiMetrics:
	match key:
		&"tablet":
			return UiProfiles.all()[&"web_tablet"]
		&"tablet_portrait":
			return UiProfiles.portrait()[&"web_tablet_portrait"]
	return UiProfiles.smallest_phone()[key]


## `count` paragraphs of `repeat` sentences each, titled "Entry n".
func _blocks(count: int, repeat: int) -> Array[PagedText.Block]:
	var out: Array[PagedText.Block] = []
	for i: int in count:
		out.append(PagedText.Block.new("Entry %d" % (i + 1), (WORDS.repeat(repeat)).strip_edges()))
	return out


func _help_blocks() -> Array[PagedText.Block]:
	var help: HelpDef = load(HELP_PATH) as HelpDef
	var out: Array[PagedText.Block] = []
	var section: HelpSectionDef = help.sections[1]
	for entry: HelpEntryDef in section.entries:
		out.append(PagedText.Block.new(entry.title, entry.body))
	return out


func _open(key: StringName, blocks: Array[PagedText.Block], heading: String = "") -> void:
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
	_stage.set("blocks", blocks)
	_stack.push(_stage)
	await _settle()
	_text = _stage.get("text") as PagedText
	if not heading.is_empty():
		_text.heading = heading
		await _settle()


func _settle() -> void:
	for _frame: int in 4:
		await await_idle_frame()


func _close() -> void:
	if _menu != null:
		remove_child(_menu)
		_menu.free()
		_menu = null


## Every page's shown text, bodies joined per block (a cut block's pieces rejoin with a space).
func _read_all() -> Array[String]:
	var seen: Array[String] = []
	_text.go(-1000)
	for page: int in _text.pages():
		var titles: Array[String] = []
		for child: Node in _text.get_children():
			var label: Label = child as Label
			if (
				label != null
				and label.visible
				and label.theme_type_variation == _text.title_variation
			):
				titles.append(label.text)
		seen.append_array(titles)
		for label: Label in _text.body_labels():
			seen.append(label.text)
		_text.go(1)
	_text.go(-1000)
	return seen


func test_every_block_is_shown_once_in_order() -> void:
	var blocks: Array[PagedText.Block] = _blocks(14, 3)
	for key: StringName in _keys():
		await _open(key, blocks)
		var titles: Array[String] = []
		var bodies: String = ""
		for item: String in _read_all():
			if item.begins_with("ENTRY "):
				titles.append(item)
			else:
				bodies += item + " "
		var want: Array[String] = []
		for i: int in blocks.size():
			want.append("ENTRY %d" % (i + 1))
		assert_array(titles).override_failure_message(key).is_equal(want)
		var all_words: PackedStringArray = bodies.split(" ", false)
		assert_int(all_words.size()).override_failure_message(key).is_equal(
			blocks.size() * WORDS.strip_edges().split(" ").size() * 3
		)
		_close()


func test_no_page_is_taller_than_its_room() -> void:
	for key: StringName in _keys():
		for blocks: Array[PagedText.Block] in [_blocks(14, 3), _help_blocks()]:
			await _open(key, blocks, "Heading")
			var room_y: float = _stage.page_room_px().y - _text.reserved_px
			_text.go(-1000)
			for page: int in _text.pages():
				await await_idle_frame()
				(
					assert_float(_text.get_combined_minimum_size().y)
					. override_failure_message("%s page %d" % [key, page])
					. is_less_equal(room_y + TOLERANCE_PX)
				)
				for label: Label in _text.body_labels():
					# The real label wraps to the lines that were planned.
					assert_float(label.get_combined_minimum_size().y).is_less_equal(
						label.size.y + TOLERANCE_PX
					)
				_text.go(1)
			_close()


func test_a_block_taller_than_a_page_goes_on_to_the_next() -> void:
	var blocks: Array[PagedText.Block] = _blocks(1, 80)
	await _open(&"smallest", blocks)
	assert_int(_text.pages()).is_greater(1)
	var joined: String = ""
	for item: String in _read_all():
		if not item.begins_with("ENTRY"):
			joined += item + " "
	assert_array(joined.split(" ", false)).is_equal(WORDS.repeat(80).split(" ", false))


func test_a_replan_keeps_the_continuation_page_of_a_cut_block() -> void:
	# A cut block's first piece ends where its continuation starts; the anchor (block, X) sits on
	# the continuation page, and a replan that keeps the same cut must not step back a page.
	await _open(&"smallest", _blocks(1, 80))
	assert_int(_text.pages()).is_greater(2)
	_text.go(1)
	var page: int = _text.page()
	var first_text: String = _text.body_labels()[0].text
	_text.notification(Control.NOTIFICATION_THEME_CHANGED)  # Same room, same cut.
	await _settle()
	assert_int(_text.page()).is_equal(page)
	assert_str(_text.body_labels()[0].text).is_equal(first_text)


func test_a_turn_keeps_the_text_in_view() -> void:
	var blocks: Array[PagedText.Block] = _blocks(14, 3)
	await _open(&"smallest", blocks)
	_text.go(1)
	_text.go(1)
	var first: int = _text.first_block()
	assert_int(first).is_greater(0)
	var profile: UiMetrics = UiProfiles.smallest_phone()[&"smallest_portrait"]
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await _settle()
	var titles: Array[String] = []
	for child: Node in _text.get_children():
		var label: Label = child as Label
		if label != null and label.visible and label.theme_type_variation == _text.title_variation:
			titles.append(label.text)
	# Block 4 (ENTRY 5) opened the page before the turn; the new page still holds it.
	assert_bool(titles.has("ENTRY %d" % (first + 1))).is_true()


func test_the_pager_reads_right_and_stops_at_the_ends() -> void:
	await _open(&"smallest", _blocks(14, 3))
	var pages: int = _text.pages()
	assert_int(pages).is_greater(1)
	assert_str(_stage.pager_label.text.strip_edges()).is_equal("1 / %d" % pages)
	assert_bool(_stage.pager_prev.disabled).is_true()
	assert_bool(_stage.pager_next.disabled).is_false()
	_stage.page_turn.emit(1000)
	assert_str(_stage.pager_label.text.strip_edges()).is_equal("%d / %d" % [pages, pages])
	assert_bool(_stage.pager_next.disabled).is_true()
	assert_bool(_stage.pager_prev.disabled).is_false()


func test_a_title_never_ends_a_page() -> void:
	await _open(&"smallest", _blocks(14, 3))
	_text.go(-1000)
	for page: int in _text.pages():
		var bodies: int = _text.body_labels().size()
		assert_int(bodies).is_greater(0)
		for child: Node in _text.get_children():
			var label: Label = child as Label
			if (
				label != null
				and label.visible
				and label.theme_type_variation == _text.title_variation
			):
				assert_bool(label.position.y < _text.body_labels()[bodies - 1].position.y).is_true()
		_text.go(1)


func test_turning_pages_allocates_no_object() -> void:
	await _open(&"smallest", _help_blocks())
	for _warm: int in 3:
		_text.go(1)
		await await_idle_frame()
	_text.go(-1000)
	await _settle()
	var objects: float = Performance.get_monitor(Performance.OBJECT_COUNT)
	for _turn: int in 40:
		_text.go(1 if _text.has_next() else -1000)
		await await_idle_frame()
	for _frame: int in 30:
		_text.queue_sort()
		await await_idle_frame()
	assert_float(Performance.get_monitor(Performance.OBJECT_COUNT)).is_less_equal(objects)


func test_the_look_comes_from_theme_variations() -> void:
	await _open(&"smallest", _blocks(14, 3), "Heading")
	assert_str(_text.heading_variation).is_equal("CapsTitle")  # What How to play shows today.
	assert_str(_text.title_variation).is_equal("CapsTitle")
	assert_str(_text.body_variation).is_equal("")
	var before: int = _text.pages()
	_text.body_variation = &"MenuFooterHint"  # A smaller body: the plan is made again.
	await _settle()
	assert_str(_text.body_labels()[0].theme_type_variation).is_equal("MenuFooterHint")
	assert_int(_text.pages()).is_less_equal(before)
	assert_float(_text.get_combined_minimum_size().y).is_less_equal(
		_stage.page_room_px().y - _text.reserved_px + TOLERANCE_PX
	)


func test_titles_are_measured_with_their_own_font() -> void:
	# Long titles in the default big CapsTitle under a small heading: titles measured with the
	# heading's font would come out too short and push the page past its room.
	var blocks: Array[PagedText.Block] = []
	for i: int in 8:
		blocks.append(PagedText.Block.new(WORDS.repeat(2).strip_edges(), "Short body %d." % i))
	await _open(&"smallest_portrait", blocks, "Heading")
	_text.heading_variation = &"MenuFooterHint"
	await _settle()
	_text.go(-1000)
	var room_y: float = _stage.page_room_px().y - _text.reserved_px
	for page: int in _text.pages():
		await _settle()
		var bottom: float = 0.0  # Labels are laid out in order: none may overlap the one above.
		for child: Node in _text.get_children():
			var label: Label = child as Label
			if label == null or not label.visible:
				continue
			var note: String = "page %d: %s" % [page, label.text.left(20)]
			assert_float(label.position.y).override_failure_message(note).is_greater_equal(
				bottom - TOLERANCE_PX
			)
			bottom = label.position.y + label.size.y
			assert_float(bottom).override_failure_message(note).is_less_equal(room_y + TOLERANCE_PX)
		_text.go(1)


## Row 285: a page cut that lands on a line break leaves the label one empty line taller than its
## slot. It must still start at the slot's top, not move up over its title.
func test_a_cut_at_a_line_break_keeps_the_text_under_its_title() -> void:
	var lines: String = "One short line.\n\n".repeat(60).strip_edges()
	await _open(&"smallest", [PagedText.Block.new("A title", lines)])
	assert_int(_text.pages()).is_greater(1)
	var title: Label = null
	for child: Node in _text.get_children():
		var label: Label = child as Label
		if label.visible and label.theme_type_variation == _text.title_variation:
			title = label
	assert_object(title).is_not_null()
	for page: int in _text.pages():
		var top: float = 0.0
		if page == 0:
			top = title.position.y + title.size.y + UiScale.dp(_text.title_gap_dp)
		(
			assert_float(_text.body_labels()[0].position.y)
			. override_failure_message("page %d" % (page + 1))
			. is_equal_approx(top, 1.0)
		)
		_text.go(1)
		await _settle()


## Row 285: a list item's wrapped lines stand under its text, and no word is lost over the pages.
func test_a_list_item_hangs_its_wrapped_lines_and_loses_no_word() -> void:
	var item: String = "alpha beta gamma delta epsilon zeta eta theta iota kappa ".repeat(4)
	var body: String = "Intro:"
	for n: int in 12:
		body += "\n" + PagedText.BULLET + "%d " % n + item.strip_edges()
	await _open(&"smallest_portrait", [PagedText.Block.new("List", body)])
	assert_int(_text.pages()).is_greater(1)
	var words: PackedStringArray = []
	for page: int in _text.pages():
		var label: Label = _text.body_labels()[0]
		var lines: PackedStringArray = label.text.split("\n")
		assert_int(label.get_line_count()).is_equal(lines.size())  # The label wraps nothing more.
		for line: String in lines:
			(
				assert_bool(line == "Intro:" or line.contains("\t"))
				. override_failure_message(line)
				. is_true()
			)
			words.append_array(line.replace("\t", " ").split(" ", false))
		_text.go(1)
		await _settle()
	assert_array(Array(words)).is_equal(Array(body.replace("\n", " ").split(" ", false)))
