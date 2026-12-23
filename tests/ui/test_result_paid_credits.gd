extends GdUnitTestSuite
## "Credits harvested" on the result screen is what each side was paid (row 277): the cargo it
## unloaded at its level's `income_percent`, with the cents that the sim drops at each unload. The
## rest of the table is test_result_screen's.

const MatchRig: GDScript = preload("res://tests/ui/support/match_rig.gd")
const MenuRig: GDScript = preload("res://tests/support/menu_rig.gd")
const ScreenSizes: GDScript = preload("res://tests/support/screen_sizes.gd")
const UiStateGuard: GDScript = preload("res://tests/support/ui_state_guard.gd")
const EASY: AiDifficultyDef = preload("res://data/ai/difficulty/easy.tres")
const RENEW_AI: String = "res://data/ai/opponent_renew.tres"
## A tanker reaches the field, fills and unloads inside this many ticks.
const MATCH_TICKS: int = 3000

var _window_size_before: Vector2i
var _main: Node


func before() -> void:
	_window_size_before = get_window().size


func before_test() -> void:
	MenuRig.begin()
	get_window().size = ScreenSizes.LANDSCAPE[0]


func after_test() -> void:
	MenuRig.end()
	CommandQueue.clear()
	UiStateGuard.restore(get_window(), _window_size_before)


func test_the_paid_credits_drop_the_cents_of_every_unload() -> void:
	assert_int(ResultScreen.credits_paid(4500, 100, 25)).is_equal(4500)
	assert_int(ResultScreen.credits_paid(4510, 100, 25)).is_equal(4510)
	# 25 at 25 % pays 6 (6.25): 12150 is 486 unloads, 2916 and not 3037.
	assert_int(ResultScreen.credits_paid(12150, 25, 25)).is_equal(2916)
	assert_int(ResultScreen.credits_paid(60, 25, 25)).is_equal(6 + 6 + 2)  # The last one is 10.
	assert_int(ResultScreen.credits_paid(60, 120, 25)).is_equal(72)
	assert_int(ResultScreen.credits_paid(500, 0, 25)).is_equal(0)
	assert_int(ResultScreen.credits_paid(500, 25, 0)).is_equal(125)  # No rules: no step to count.


## The card against a real match on Easy: what the unloads added to the computer's credits, tick by
## tick, is the number shown. A tick on which it also spends hides the payment, so there the unload
## counts by the sim's rule, which every other tick proves.
func test_the_card_shows_what_the_sim_paid_an_easy_computer() -> void:
	_main = auto_free(await MatchRig.open(self, MatchRig.DERRICK, 1, _seat_easy))
	var runner: MatchRunner = _main.get_node("MatchRunner")
	assert_array(runner.world.income_percent).is_equal([100, 100, EASY.income_percent])
	var step: int = runner.scenario.rules.credits_per_ore
	var paid: int = 0
	var seen: int = 0
	var wrong: Array[String] = []
	for _tick: int in MATCH_TICKS:
		var cargo: PackedInt32Array = runner.world.cargo.duplicate()
		var ids: PackedInt32Array = runner.world.unit_id.duplicate()
		var credits: int = runner.world.credits[2]
		runner.run_ticks(1)
		var due: int = 0
		for row: int in ids.size():
			var now: int = runner.world.index_of(ids[row])
			if now >= 0 and runner.world.owner[now] == 2:
				var unloaded: int = maxi(cargo[row] - runner.world.cargo[now], 0)
				due += unloaded * EASY.income_percent / 100
		paid += due
		var gained: int = runner.world.credits[2] - credits
		if due > 0 and gained > 0:
			seen += 1
			if gained != due:
				wrong.append("tick %d: %d, not %d" % [runner.world.tick, gained, due])
	assert_array(wrong).is_empty()
	assert_int(seen).is_greater(20)
	var harvested: PackedInt32Array = runner.world.stat_harvested.duplicate()
	assert_int(paid).is_less(harvested[2] * EASY.income_percent / 100)  # The cents are gone.
	assert_int(step * EASY.income_percent % 100).is_not_equal(0)  # Else the test proves less.
	MatchRig.end(_main, [2])
	assert_array(_harvest_line()).is_equal(["Credits harvested", str(harvested[1]), str(paid)])


## Without an entry a side counts at 100: an empty array and one too short for player 2.
func test_a_side_without_a_percent_counts_at_100() -> void:
	for percents: PackedInt32Array in (
		[PackedInt32Array(), PackedInt32Array([100, 25])] as Array[PackedInt32Array]
	):
		_main = auto_free(await MatchRig.open(self))
		var runner: MatchRunner = _main.get_node("MatchRunner")
		var snap: MatchSnapshot = runner.snapshot
		snap.stat_harvested = PackedInt32Array([0, 1000, 1250])
		snap.income_percent = percents
		var own: String = "1000" if percents.is_empty() else "240"
		_screen()._on_match_ended(1)
		assert_array(_harvest_line()).is_equal(["Credits harvested", own, "1250"])
		_main.free()
		CommandQueue.clear()


func _seat_easy(main: Node) -> void:
	var runner: MatchRunner = main.get_node("MatchRunner")
	runner.opponents = [load(RENEW_AI) as AiDef]
	runner.opponent_levels = [EASY]


func _screen() -> ResultScreen:
	return _main.get_node("Hud/ResultScreen")


## The table's last row, in order.
func _harvest_line() -> Array[String]:
	var grid: GridContainer = _screen().find_children("*", "GridContainer", true, false)[0]
	var out: Array[String] = []
	for cell: Node in grid.get_children().slice(-grid.columns):
		out.append((cell as Label).text)
	return out
