extends GdUnitTestSuite
## The XP line of the result screen counts inside the rank, as its bar does (row 271; Michael,
## 2026-12-22): on every step of the fill the line, the rank's name and the bar's range belong to
## the same rank, also after a Double XP bonus, on a rank's exact start and into the top rank. The
## rest of the XP block is test_result_screen_menu's; the Rank screen's line is test_rank_screen's.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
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


## Michael's match, on the real table: the old rank's line and bar first, then the new rank's.
func test_the_line_counts_inside_the_rank_and_never_disagrees_with_the_bar() -> void:
	await _open(110, 110)  # 0 -> 110: rank 1 -> 2.
	var screen: ResultScreen = _screen()
	screen.rank_xp = PackedInt32Array()  # The table of data/meta/progression.tres.
	MatchRig.end(_main, [2])
	var bar: ProgressBar = screen.find_child("XpBar", true, false)
	var box: Control = screen.find_child("XpBox", true, false)
	assert_array(_texts(box)).is_equal(["+110 XP", "RANK 1  RANK1", "0 / 100 XP"])
	var lines: Array[String] = []
	for _step: int in 14:  # The whole fill, 1.2 s, in steps of 0.1 s.
		screen._fill.custom_step(0.1)
		var first: bool = bar.max_value == 100.0
		assert_array([bar.min_value, bar.max_value]).is_equal(
			[0.0, 100.0] if first else [100.0, 250.0]
		)
		assert_array(_texts(box).slice(1)).is_equal(
			["RANK 1  RANK1", "0 / 100 XP"] if first else ["RANK 2  RANK2", "10 / 150 XP"]
		)
		if lines.is_empty() or lines.back() != _texts(box)[2]:
			lines.append(_texts(box)[2])
	assert_array(lines).is_equal(["0 / 100 XP", "10 / 150 XP"])
	assert_float(bar.value).is_equal(110.0)
	screen.settle()
	assert_array(_texts(box)).is_equal(["+110 XP", "RANK 2  RANK2", "10 / 150 XP"])


func test_the_line_starts_at_0_exactly_on_a_ranks_start() -> void:
	await _open(100, 30)
	MatchRig.end(_main, [2])
	var box: Control = _screen().find_child("XpBox", true, false)
	assert_str(_texts(box)[2]).is_equal("70 / 100 XP")
	_screen().settle()
	assert_str(_texts(box)[2]).is_equal("0 / 150 XP")


func test_double_xp_across_a_rank_ends_on_the_new_ranks_line() -> void:
	await _open(90, 60)  # 30 -> 90, then doubled to 150: into rank 2.
	MatchRig.end(_main, [2])
	var screen: ResultScreen = _screen()
	var bar: ProgressBar = screen.find_child("XpBar", true, false)
	var box: Control = screen.find_child("XpBox", true, false)
	assert_str(_texts(box)[2]).is_equal("90 / 100 XP")
	_progression.total = 150
	_progression.xp_changed.emit()
	assert_array(_texts(box)).is_equal(["+120 XP", "RANK 2  RANK2", "50 / 150 XP"])
	assert_array([bar.min_value, bar.max_value, bar.value]).is_equal([100.0, 250.0, 150.0])
	assert_bool(screen.find_child("RankUp", true, false).visible).is_true()


func test_reaching_the_top_rank_ends_on_the_plain_total() -> void:
	await _open(510, 40)  # 470 -> 510: rank 3 -> 4, the last.
	MatchRig.end(_main, [2])
	var box: Control = _screen().find_child("XpBox", true, false)
	assert_str(_texts(box)[2]).is_equal("220 / 250 XP")
	_screen().settle()
	assert_str(_texts(box)[2]).is_equal("510 XP")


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


## The shown labels of the XP box in reading order (NS21: the gain and the rank share their rows
## with RANK UP and the numbers), RANK UP left out: gain, rank, numbers.
func _texts(box: Node) -> Array[String]:
	var out: Array[String] = []
	for child: Node in box.find_children("*", "Label", true, false):
		if (child as Label).is_visible_in_tree() and child.name != &"RankUp":
			out.append((child as Label).text)
	return out
