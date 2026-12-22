extends GdUnitTestSuite
## The RANK tab's layout (row 273): at the smallest phone's four profiles, the review phone and the
## notch, at every rank, the tab does not scroll, no two parts of the ladder touch, nothing leaves
## the ladder's width or the safe area, and the texts stay whole. The box under it reads its numbers
## from the tuning, and the ladder follows the length of the rank table.

const SaveServiceScript: GDScript = preload("res://game/meta/save_service.gd")
const ProgressionScript: GDScript = preload("res://game/meta/progression_service.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const UiProfiles: GDScript = preload("res://tests/support/ui_profiles.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const Cases: GDScript = preload("res://tests/ui/menu/support/menu_fit_cases.gd")
const MENU_SCENE: String = "res://scenes/menu/menu.tscn"
## The XP of each rank with a long line of numbers.
const TOTALS: Array[int] = [90, 240, 490, 890, 1390, 1990, 2140]
const TOLERANCE_PX: float = 0.5

var _window_size_before: Vector2i
var _dir: String = ""
var _menu: Control
var _screen: RankScreen
var _save: SaveServiceScript
var _progression: ProgressionScript


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()
	_dir = "user://test_rank_ladder_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(_dir)
	_save = SaveServiceScript.new()
	_save.set_path_override(_dir.path_join("save.cfg"))
	_progression = ProgressionScript.new()
	_progression.bind(_save, null)


func after_test() -> void:
	_close()
	MenuRig.end()
	UiStateGuard.restore(get_window(), _window_size_before)
	_save.free()
	_progression.free()
	for file_name: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(file_name))
	DirAccess.remove_absolute(_dir)


func test_every_rank_fits_every_phone_and_no_two_parts_touch() -> void:
	var profiles: Dictionary[StringName, UiMetrics] = UiProfiles.smallest_phone()
	profiles.merge(UiProfiles.review_phone())
	profiles.merge(UiProfiles.notch_design())
	var problems: Array[String] = []
	for profile_name: StringName in profiles:
		await _open(profiles[profile_name])
		for total: int in TOTALS:
			_save.set_section(&"progress", {"xp": total})
			_progression.xp_changed.emit()
			await Cases.frames(3)
			var label: String = "%s at %d XP: " % [profile_name, total]
			for line: String in Cases.find(_screen) + _touching():
				problems.append(label + line)
		_close()
	assert_array(problems).override_failure_message("\n".join(problems.slice(0, 12))).is_empty()


## The room rules: with the width the two texts stand on the stretch, over and under the bar; at the
## smallest phone sideways they end the title's line.
func test_the_stretchs_texts_stand_on_it_where_there_is_room() -> void:
	_save.set_section(&"progress", {"xp": 110})
	await _open(UiProfiles.review_phone()[&"review_phone"])
	var ladder: RankLadder = _screen.ladder
	var bar: Rect2 = ladder.bar.get_rect()
	assert_float(bar.position.x).is_equal_approx(ladder.badges[1].get_rect().end.x, 0.5)
	assert_float(bar.end.x).is_equal_approx(ladder.badges[2].position.x, 0.5)
	assert_float(ladder.numbers.get_rect().end.y).is_less_equal(bar.position.y)
	assert_float(ladder.to_next.position.y).is_greater_equal(bar.end.y)
	_close()
	await _open(UiProfiles.smallest_phone()[&"smallest_cut"])
	ladder = _screen.ladder
	assert_float(ladder.numbers.get_rect().end.y).is_less_equal(ladder.title.get_rect().end.y)
	assert_float(ladder.to_next.get_rect().end.y).is_less_equal(ladder.title.get_rect().end.y)


func test_the_box_reads_the_tuning() -> void:
	var def: ProgressionDef = ProgressionDef.new()
	def.outcome_xp = {&"win": 11, &"loss": 12, &"draw": 13}
	def.level_percent = {&"easy": 50, &"normal": 100, &"hard": 150}
	def.xp_per_minute = 5
	def.minute_cap = 35
	def.lesson_xp = 14
	def.mission_xp = 15
	def.star_xp = 16
	var box: EarnXpBox = auto_free(EarnXpBox.new())
	add_child(box)
	box.show_def(def)
	var cells: Array[String] = []
	for cell: Node in box.grid.get_children():
		cells.append((cell.get_child(0) as Label).text + " " + (cell.get_child(1) as Label).text)
	assert_array(cells).is_equal(
		[
			"Win 11",
			"Draw 13",
			"Defeat 12",
			"Each minute +5",
			"Mission won 15",
			"Each new star 16",
			"Lesson 14"
		]
	)
	assert_str(box.note.text).is_equal(
		"Time counts for 7 minutes. Easy pays 50 % for the result, Hard 150 %."
	)


## `bind` refuses an unusable tuning and the service answers without one: the tab still opens whole.
func test_the_screen_opens_on_a_service_without_a_usable_tuning() -> void:
	_progression.free()
	_progression = ProgressionScript.new()
	var errors: Array[String] = []
	_progression.error_sink = func(text: String) -> void: errors.append(text)
	var broken: ProgressionDef = ProgressionDef.new()
	broken.rank_titles = PackedStringArray(["One"])  # Not as many as the ranks.
	assert_bool(_progression.bind(_save, broken)).is_false()
	assert_array(errors).has_size(1)
	await _open(UiProfiles.review_phone()[&"review_phone"])
	assert_int(_screen.ladder.badges.size()).is_equal(1)
	assert_str(_screen.ladder.numbers.text).is_equal("0 XP")
	assert_int(_screen.earn.grid.get_child_count()).is_equal(7)
	assert_array(Cases.find(_screen)).is_empty()


## A note filled before it is in the tree has its padlock's colour once it is there.
func test_a_note_filled_outside_the_tree_takes_the_themes_colour() -> void:
	var note: UnlockNote = auto_free(UnlockNote.new())
	note.show_note("River Valley", UnlockNote.Look.OPEN)
	var holder: Control = auto_free(Control.new())
	holder.theme = load("res://game/ui/theme.tres")
	add_child(holder)
	holder.add_child(note)
	assert_that(note.glyph.modulate).is_equal(holder.get_theme_color(&"ok", &"HudTokens"))
	note.show_note("Hard opponent", UnlockNote.Look.LOCKED)
	assert_that(note.glyph.modulate).is_equal(holder.get_theme_color(&"text_dim", &"HudTokens"))


func test_the_ladder_is_as_long_as_the_rank_table() -> void:
	var def: ProgressionDef = ProgressionDef.new()
	def.rank_xp = PackedInt32Array([0, 50, 80])
	def.rank_titles = PackedStringArray(["One", "Two", "Three"])
	assert_bool(_progression.bind(_save, def)).is_true()
	await _open(UiProfiles.review_phone()[&"review_phone_portrait"])
	assert_int(_screen.ladder.badges.size()).is_equal(3)
	assert_str(_screen.ladder.to_next.text).is_equal("50 XP to Two")


## The ladder's shown parts that overlap, or leave its width.
func _touching() -> Array[String]:
	var ladder: RankLadder = _screen.ladder
	var parts: Array[Control] = [ladder.title, ladder.numbers, ladder.to_next]
	parts.append_array(ladder.badges)
	parts.append_array(ladder.names)
	parts.append_array(ladder.notes)
	var shown: Array[Control] = []
	for part: Control in parts:
		var words: String = "x"
		if part is Label:
			words = (part as Label).text
		elif part is UnlockNote:
			words = (part as UnlockNote).label.text
		if words != "":
			shown.append(part)
	var out: Array[String] = []
	for index: int in shown.size():
		var rect: Rect2 = shown[index].get_rect().grow(-TOLERANCE_PX)
		if rect.position.x < 0.0 or rect.end.x > ladder.size.x:
			out.append("%s leaves the ladder" % _named(shown[index]))
		for other: Control in shown.slice(index + 1):
			if rect.intersects(other.get_rect().grow(-TOLERANCE_PX)):
				out.append("%s touches %s" % [_named(shown[index]), _named(other)])
	return out


func _named(part: Control) -> String:
	var note: UnlockNote = part as UnlockNote
	return "%s %s" % [part.name, note.label.text if note != null else str(part.get(&"text"))]


func _open(profile: UiMetrics) -> void:
	UiScale.set_override(profile)
	get_window().size = profile.window_size
	await await_idle_frame()
	_menu = (load(MENU_SCENE) as PackedScene).instantiate()
	add_child(_menu)
	var stack: MenuStack = _menu.get_node("MenuStack") as MenuStack
	stack.slide_ms = 0
	stack.push(MenuScreen.new())
	_screen = RankScreen.new()
	_screen.progression = _progression
	stack.push(_screen)
	await Cases.frames(5)


func _close() -> void:
	if is_instance_valid(_menu):
		remove_child(_menu)
		_menu.free()
	_menu = null
	UiScale.clear_override()
