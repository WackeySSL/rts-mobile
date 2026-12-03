extends GdUnitTestSuite
## The pass rules of the AI on generated maps (plan row P697, `support/generated_ai_rules.gd`) on
## crafted match records, with no match played: a match where both players expanded to two
## refineries, harvested, sent a wave and killed something passes; each rule broken alone is one
## problem naming the player; a refused map is no problem; whether a match ended never matters.
## And the refinery count on a real World: complete docked buildings of the player only.

const Rules: GDScript = preload("res://tests/ai/support/generated_ai_rules.gd")
const BASES: String = "res://data/scenarios/mission_c2m6.tres"


func test_a_match_where_both_expanded_and_met_passes_ended_or_not() -> void:
	for end: String in ["timeout", "victory"]:
		var record: Dictionary = _record()
		record["end"] = end
		assert_array(Array(Rules.problems(record))).is_empty()


func test_each_rule_broken_alone_is_one_problem() -> void:
	var cases: Array = [
		["refineries", 1, "player 2 (renew) has 1 of 2 refineries"],
		["harvested", 0, "player 2 (renew) harvested nothing"],
		["waves", 0, "player 2 (renew) sent no wave"],
		["kills", {}, "player 2 (renew) killed nothing"],
	]
	for case: Array in cases:
		var record: Dictionary = _record()
		record["players"][1][case[0]] = case[1]
		assert_array(Array(Rules.problems(record))).is_equal([case[2]])


func test_a_refused_map_is_no_problem() -> void:
	var record: Dictionary = _record()
	record["refused"] = true
	for player: Dictionary in record["players"]:
		player["refineries"] = 0
		player["waves"] = 0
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
					"refineries": 2,
					"harvested": 400,
					"waves": 1,
					"kills": {"rifle_squad": 2},
				}
			)
		)
	return {"refused": false, "end": "timeout", "players": players}
