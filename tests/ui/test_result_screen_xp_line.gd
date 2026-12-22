extends GdUnitTestSuite
## The XP line of the result screen counts inside the rank, as its bar does (row 271; Michael,
## 2026-12-22): on every step of the fill the line, the ranks' names and badges and the bar's range
## belong to the same rank, also after a Double XP bonus, on a rank's exact start and into the top
## rank; and the line under them names what a rank opens (row 273, his drawing B). The
## rest of the XP block is test_result_screen_menu's; the Rank screen's line is test_rank_screen's.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const FakeFlow: GDScript = preload("res://tests/ui/support/fake_menu_flow.gd")
const FakeProgression: GDScript = preload("res://tests/ui/support/fake_progression.gd")
const FakeAudio: GDScript = preload("res://tests/ui/support/fake_audio.gd")
const TABLE: PackedInt32Array = [0, 100, 250, 500]

var _main: Node
var _flow: FakeFlow
var _progression: FakeProgression
var _audio: FakeAudio


func before_test() -> void:
	MenuRig.begin()


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	_free_fakes()


func _free_fakes() -> void:
	for fake: Object in [_flow, _progression, _audio]:
		if is_instance_valid(fake):
			fake.free()
	_flow = null
	_progression = null
	_audio = null


## Michael's match, on the real table: the old rank's line and bar first, then the new rank's, and
## with them the badges, the names and the line on what a rank opens.
func test_the_line_counts_inside_the_rank_and_never_disagrees_with_the_bar() -> void:
	await _open(110, 110)  # 0 -> 110: rank 1 -> 2.
	var screen: ResultScreen = _screen()
	screen.rank_xp = PackedInt32Array()  # The table of data/meta/progression.tres.
	MatchRig.end(_main, [2])
	var before: Array[String] = ["0 / 100 XP", "RANK1", "RANK2", "100 XP to go: River Valley"]
	var after: Array[String] = ["10 / 150 XP", "RANK2", "RANK3", "New map open: River Valley"]
	assert_array(_texts()).is_equal(["+110 XP"] + before)
	var bar: ProgressBar = _rank().bar
	var lines: Array[String] = []
	for _step: int in 14:  # The whole fill, 1.2 s, in steps of 0.1 s.
		screen._fill.custom_step(0.1)
		var first: bool = bar.max_value == 100.0
		assert_array([bar.min_value, bar.max_value]).is_equal(
			[0.0, 100.0] if first else [100.0, 250.0]
		)
		assert_array(_texts().slice(1)).is_equal(before if first else after)
		assert_array(_badges()).is_equal([1, 2] if first else [2, 3])
		if lines.is_empty() or lines.back() != _texts()[1]:
			lines.append(_texts()[1])
	assert_array(lines).is_equal(["0 / 100 XP", "10 / 150 XP"])
	assert_float(bar.value).is_equal(110.0)
	screen.settle()
	assert_array(_texts()).is_equal(["+110 XP"] + after)


func test_the_line_starts_at_0_exactly_on_a_ranks_start() -> void:
	await _open(100, 30)
	MatchRig.end(_main, [2])
	assert_str(_texts()[1]).is_equal("70 / 100 XP")
	_screen().settle()
	assert_str(_texts()[1]).is_equal("0 / 150 XP")


func test_double_xp_across_a_rank_moves_the_badges_the_bar_and_the_line() -> void:
	await _open(90, 60)  # 30 -> 90, then doubled to 150: into rank 2.
	MatchRig.end(_main, [2])
	var bar: ProgressBar = _rank().bar
	assert_array(_texts()).is_equal(
		["+60 XP", "90 / 100 XP", "RANK1", "RANK2", "10 XP to go: River Valley"]
	)
	_assert_note(UnlockNote.LOCK_ART, &"RankNote")
	_progression.total = 150
	_progression.xp_changed.emit()
	assert_array(_texts()).is_equal(
		["+120 XP", "50 / 150 XP", "RANK2", "RANK3", "New map open: River Valley"]
	)
	_assert_note(UnlockNote.OPEN_ART, &"RankNoteOpen")
	assert_array(_badges()).is_equal([2, 3])
	assert_array([bar.min_value, bar.max_value, bar.value]).is_equal([100.0, 250.0, 150.0])
	assert_bool(_screen().find_child("RankUp", true, false).visible).is_true()


## The last rank: its own badge, a full bar, the plain total; no next badge, name or line. The
## card keeps its height as the fill enters it, so the buttons do not move under a finger.
func test_reaching_the_top_rank_ends_on_the_plain_total_without_a_next_rank() -> void:
	await _open(2010, 40)  # 1970 -> 2010: rank 6 -> 7, the last.
	_screen().rank_xp = PackedInt32Array()
	MatchRig.end(_main, [2])
	await await_idle_frame()
	assert_array(_texts().slice(1)).is_equal(
		["570 / 600 XP", "RANK6", "RANK7", "30 XP to go: Rank7"]
	)
	var high: float = _screen().panel.size.y
	_screen().settle()
	await await_idle_frame()
	assert_array(_texts().slice(1)).is_equal(["2010 XP", "RANK7", "", ""])
	assert_bool(_rank().next.visible).is_false()
	assert_bool(_rank().note.glyph.visible).is_false()
	assert_float(_rank().bar.value).is_equal(_rank().bar.max_value)
	assert_float(_screen().panel.size.y).is_equal(high)


## The top ranks' stripes in the small badge are thinner, with ground between them (once a block).
func test_the_stripes_of_the_top_ranks_stay_apart_in_the_badge() -> void:
	var badge: RankBadge = auto_free(RankBadge.new())
	add_child(badge)
	var stripes: RankInsignia = badge.get_child(0)
	for rank: int in range(1, 8):
		var step: float = stripes.size.y / float(maxi(rank + 1, 4))
		assert_float(stripes.stripe_px(step)).override_failure_message(str(rank)).is_less(
			step * 0.6
		)
		assert_float(stripes.stripe_px(step)).is_greater(1.0)


## Each line on what a rank opens: [XP after, XP paid, words, glyph shown, open].
func test_the_line_names_what_the_rank_opens() -> void:
	var cases: Array[Array] = [
		[220, 110, "30 XP to go: Hard opponent", true, false],
		[260, 110, "New opponent open: Hard", true, true],
		[500, 60, "New map open: High Ground", true, true],
		[500, 460, "New map open: High Ground", true, true],  # Several ranks: the highest unlock.
		[600, 60, "300 XP to go: Marshal", false, false],  # Marshal opens nothing: no padlock.
		[910, 60, "490 XP to go: Strategist", false, false],  # Nor does the rank just reached.
	]
	for case: Array in cases:
		await _open(case[0], case[1])
		_progression.titles = true
		_screen().rank_xp = PackedInt32Array()
		MatchRig.end(_main, [2])
		_screen().settle()
		assert_str(_texts()[4]).override_failure_message(str(case)).is_equal(case[2])
		assert_bool(_rank().note.glyph.visible).override_failure_message(str(case)).is_equal(
			case[3]
		)
		var open: bool = _rank().note.label.theme_type_variation == &"RankNoteOpen"
		assert_bool(open).override_failure_message(str(case)).is_equal(case[4])
		_main.free()
		CommandQueue.clear()


## Sideways the time heads the table's side; upright it stands under the title, and a turn moves it.
func test_the_match_time_moves_with_the_turn() -> void:
	await _open(110, 110)
	var screen: ResultScreen = _screen()
	var time: Control = screen.find_child("MatchTime", true, false)
	var title: Control = screen._title
	var before: Vector2i = get_window().size
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]] as Array[Vector2i]:
		get_window().size = size
		await await_idle_frame()
		MatchRig.end(_main, [2])
		await await_idle_frame()
		var upright: bool = size.y > size.x
		var beside: Control = screen._banner if upright else screen._grid
		assert_float(time.global_position.x).is_equal(beside.global_position.x)
		if upright:
			assert_float(time.global_position.y).is_greater(title.get_global_rect().end.y - 1.0)
			assert_float(time.get_global_rect().end.y).is_less(_rank().global_position.y)
		else:
			assert_float(time.get_global_rect().end.y).is_less(screen._grid.global_position.y)
	get_window().size = before


## A mission's card keeps the time under the outcome's word, both ways; upright its lines are tight.
func test_a_missions_time_stands_under_the_outcomes_word() -> void:
	var before: Vector2i = get_window().size
	for size: Vector2i in [ScreenSizes.LANDSCAPE[0], ScreenSizes.PORTRAIT[0]] as Array[Vector2i]:
		get_window().size = size
		await _open(110, 110)
		_flow.setup = MatchSetup.new()
		_flow.setup.mission_id = &"c1m1"
		MatchRig.end(_main, [2])
		await await_idle_frame()
		var time: Control = _screen().find_child("MatchTime", true, false)
		assert_object(time.get_parent()).is_same(_screen()._title.get_parent())
		assert_bool(_rank().tight).override_failure_message(str(size)).is_equal(size.y > size.x)
		_main.free()
		CommandQueue.clear()
	get_window().size = before


## A main scene whose screen takes the fakes: the player at `total` XP after `gained`, owned by the
## fake flow.
func _open(total: int, gained: int) -> void:
	_main = auto_free(await MatchRig.open(self))
	var screen: ResultScreen = _screen()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	_free_fakes()
	_flow = FakeFlow.new()
	_flow.runner = runner
	_flow.award = XpAward.new()
	_flow.award.base_xp = gained
	_progression = FakeProgression.new()
	_progression.total = total
	_audio = FakeAudio.new()
	screen.flow = _flow
	screen.progression = _progression
	screen.audio = _audio
	screen.rank_xp = TABLE


func _screen() -> ResultScreen:
	return _main.get_node("Hud/ResultScreen")


func _rank() -> ResultRank:
	return _screen().find_children("*", "ResultRank", true, false)[0] as ResultRank


## The two badges' ranks, with their states checked: the player's own lit, the next one dim.
func _badges() -> Array[int]:
	assert_int(_rank().current.state).is_equal(RankBadge.State.CURRENT)
	assert_int(_rank().next.state).is_equal(RankBadge.State.LOCKED)
	return [_rank().current.rank, _rank().next.rank]


func _assert_note(art: Texture2D, look: StringName) -> void:
	assert_object(_rank().note.glyph.texture).is_same(art)
	assert_str(String(_rank().note.label.theme_type_variation)).is_equal(String(look))


## The shown labels of the XP box in reading order, RANK UP left out: the gain, the numbers, the
## rank's name, the next rank's name and the line on what a rank opens.
func _texts() -> Array[String]:
	var out: Array[String] = []
	for child: Node in _screen().find_child("XpBox", true, false).find_children(
		"*", "Label", true, false
	):
		if (child as Label).is_visible_in_tree() and child.name != &"RankUp":
			out.append((child as Label).text)
	return out
