extends GdUnitTestSuite
## No computer gives its harvesters an order (row 255, ADR 0070's note): a harvester runs infantry
## over only on its owner's MOVE, so the computer's never do. Two whole matches of two computers,
## Normal and Hard, one side of each faction: every id of every unit Command is looked up at the
## tick it is sent, and no CRUSHED names a harvester. The shipped data, where tread contact is on:
## the tanks of the two matches do run squads over.

const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const SCENARIO: String = "res://data/scenarios/skirmish_highland_showcase.tres"
const SEED: int = 1
const TICKS: int = 9000


func test_no_command_of_a_computer_names_a_harvester_and_none_of_them_crushes() -> void:
	var crushed: int = 0
	for level: String in ["normal", "hard"]:
		var world: World = World.from_scenario(
			load(SCENARIO) as ScenarioDef, DetRandom.create(SEED, DetRandom.STREAM_SIM)
		)
		var loop: MatchLoop = AiRig.loop_of(world, SEED)
		var ais: Array[OpponentAi] = [
			Rig.opponent("fossil", level, 1, SEED), Rig.opponent("renew", level, 2, SEED)
		]
		var named: int = 0
		var harvesters: Array[String] = []
		var crushed_by: Array[String] = []
		for _tick: int in TICKS:
			if world.match_end_tick > 0:
				break
			var sent: Array[Command] = []
			for player: int in [1, 2]:
				var ai: OpponentAi = ais[player - 1]
				if (world.tick + ai.think_offset) % ai.think_period == 0:
					ai.think(PlayerView.of(world, player), sent)
			for command: Command in sent:
				for id: int in command.unit_ids:
					var row: int = world.index_of(id)
					named += 1
					if row >= 0 and world.type_harvest[world.type_index[row]] > 0:
						harvesters.append("%d %d" % [world.tick, command.type])
			AiRig.step(world, loop, sent)
			for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
				if world.events[at] == World.Event.CRUSHED:
					crushed += 1
					var by: int = world.index_of(world.events[at + 6])
					if by >= 0 and world.type_harvest[world.type_index[by]] > 0:
						crushed_by.append(str(world.tick))
		assert_int(named).override_failure_message(level).is_greater(100)
		assert_array(harvesters).override_failure_message(level).is_empty()
		assert_array(crushed_by).override_failure_message(level).is_empty()
	assert_int(crushed).is_greater(0)
