extends GdUnitTestSuite
## The pass rules of the AI on generated maps (plan row P697, `support/generated_ai_rules.gd`) on
## crafted match records, with no match played: a match where both players reached two refineries,
## a wave and a kill by the bar (tick 7500; on a generated map the first wave by the all-in, t8115,
## and the first kill by the match end, row 93) and harvested passes; each rule broken alone (never,
## or after the bar) is one problem naming the player; a refused map is no problem; whether a match
## ended never matters; the pass tick is the latest first tick, -1 when one never came. And the
## refinery count on a real World: complete docked buildings of the player only.

const Rules: GDScript = preload("res://tests/ai/support/generated_ai_rules.gd")
const BASES: String = "res://data/scenarios/mission_c2m6.tres"


func test_a_match_where_both_expanded_and_met_passes_ended_or_not() -> void:
	for end: String in ["timeout", "victory"]:
		var record: Dictionary = _record()
		record["end"] = end
		assert_array(Array(Rules.problems(record))).is_empty()


func test_each_rule_broken_alone_is_one_problem() -> void:
	var cases: Array = [
		["first_refineries_tick", -1, "player 2 (renew) had fewer than 2 refineries by tick 7500"],
		[
			"first_refineries_tick",
			7515,
			"player 2 (renew) had fewer than 2 refineries by tick 7500"
		],
		["first_wave_tick", -1, "player 2 (renew) sent no wave by tick 7500"],
		["first_wave_tick", 7800, "player 2 (renew) sent no wave by tick 7500"],
		["first_kill_tick", -1, "player 2 (renew) killed nothing by tick 7500"],
		["harvested", 0, "player 2 (renew) harvested nothing"],
	]
	for case: Array in cases:
		var record: Dictionary = _record()
		record["players"][1][case[0]] = case[1]
		assert_array(Array(Rules.problems(record))).is_equal([case[2]])


## Row 93 (Michael, option 1): on a generated map the first wave is judged at the all-in, t8115;
## the authored control keeps t7500, and the other rules keep t7500 on every map.
func test_a_generated_maps_first_wave_is_judged_at_the_all_in() -> void:
	var record: Dictionary = _record()
	record["type"] = "map_3"
	record["ticks"] = 9000
	record["players"][1]["first_wave_tick"] = 8115
	assert_array(Array(Rules.problems(record))).is_empty()
	record["players"][1]["first_wave_tick"] = 8130
	assert_array(Array(Rules.problems(record))).is_equal(
		["player 2 (renew) sent no wave by tick 8115"]
	)
	record["players"][1]["first_wave_tick"] = 4050
	record["players"][1]["first_refineries_tick"] = 7515
	assert_array(Array(Rules.problems(record))).is_equal(
		["player 2 (renew) had fewer than 2 refineries by tick 7500"]
	)
	var control: Dictionary = _record()
	control["type"] = Rules.CONTROL
	control["players"][1]["first_wave_tick"] = 7515
	assert_array(Array(Rules.problems(control))).is_equal(
		["player 2 (renew) sent no wave by tick 7500"]
	)


## Row 93 (lead, 2026-12-09): on a generated map the first kill is judged at the match end (the
## record's `ticks`); "never" still fails, and the authored control keeps t7500.
func test_a_generated_maps_first_kill_is_judged_at_the_match_end() -> void:
	var record: Dictionary = _record()
	record["type"] = "map_3"
	record["ticks"] = 9000
	record["players"][1]["first_wave_tick"] = 8115
	record["players"][1]["first_kill_tick"] = 8655
	assert_array(Array(Rules.problems(record))).is_empty()
	record["players"][1]["first_kill_tick"] = -1
	assert_array(Array(Rules.problems(record))).is_equal(
		["player 2 (renew) killed nothing by tick 9000"]
	)
	var control: Dictionary = _record()
	control["type"] = Rules.CONTROL
	control["ticks"] = 13500
	control["players"][1]["first_kill_tick"] = 7515
	assert_array(Array(Rules.problems(control))).is_equal(
		["player 2 (renew) killed nothing by tick 7500"]
	)


## The wave bar is Normal's all-in as the runner's watch (once a second) records it.
func test_the_wave_bar_is_normals_all_in_tick_at_the_watchs_second() -> void:
	# Row 206 data A/B: Normal's all_in_tick is 10500 on this branch; the ai-maps bar stays at the
	# shipped all-in, 8100, until Michael picks a value.
	assert_int(Rules.WAVE_BAR_GENERATED).is_equal(8100 + Sim.TICK_RATE)


func test_the_pass_tick_is_the_latest_first_tick_or_never() -> void:
	var record: Dictionary = _record()
	assert_int(Rules.pass_tick(record)).is_equal(4500)
	record["players"][0]["first_kill_tick"] = 8100
	assert_int(Rules.pass_tick(record)).is_equal(8100)
	record["players"][1]["first_wave_tick"] = -1
	assert_int(Rules.pass_tick(record)).is_equal(-1)


func test_a_refused_map_is_no_problem() -> void:
	var record: Dictionary = _record()
	record["refused"] = true
	for player: Dictionary in record["players"]:
		player["first_refineries_tick"] = -1
		player["first_wave_tick"] = -1
	assert_array(Array(Rules.problems(record))).is_empty()


func test_refineries_counts_the_players_complete_docked_buildings() -> void:
	# Still Air starts each side with one complete refinery (a Salt Hall, an Oil Works).
	var world: World = World.from_scenario(
		load(BASES) as ScenarioDef, DetRandom.create(1, DetRandom.STREAM_SIM)
	)
	assert_int(Rules.refineries(world, 1)).is_equal(1)
	assert_int(Rules.refineries(world, 2)).is_equal(1)
	assert_int(Rules.refineries(world, 3)).is_equal(0)
	for row: int in world.unit_count():
		var type: int = world.type_index[row]
		if world.owner[row] == 1 and (world.type_dock_x[type] != 0 or world.type_dock_y[type] != 0):
			world.build_left[row] = 5  # A site under construction is no refinery yet.
	assert_int(Rules.refineries(world, 1)).is_equal(0)


func _record() -> Dictionary:
	var players: Array = []
	for player: int in [1, 2]:
		(
			players
			. append(
				{
					"player": player,
					"faction": "fossil" if player == 1 else "renew",
					"harvested": 400,
					"first_refineries_tick": 3000,
					"first_wave_tick": 4050,
					"first_kill_tick": 4500 if player == 1 else 4200,
				}
			)
		)
	return {"refused": false, "end": "timeout", "players": players}
