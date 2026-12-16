extends GdUnitTestSuite
## The AI's fairness for ground support (plan row P296, ADR 0037 section 10, sheet row 235): two
## Worlds equal but for one fact the computer cannot see give byte-equal Commands from a Hard
## `OpponentAi` over the same thinks. The facts are an enemy mine it has no record of, the squads
## inside a loaded enemy carrier, an enemy building's mend switch and an enemy unit's hold stance.
## `PlayerView` exposes no enemy mine, passenger or switch (ADR 0037 section 10); these cases prove
## that nothing the AI reads leaks them.
##
## The shipped fossil roster and rules on the arena map (player 1 at (6, 6), player 2 at (26, 26)).
## Player 2 has no controller: its setup is sent as Commands before the AI starts, so the two Worlds
## differ only by the fact. Then player 1 gets the whole map in sight through the sweep's own state
## (`reveal_site` on its Headquarters, `reveal` ON, kept by `Reveal.run`), so every enemy row is
## seen and only the fact itself stays hidden, and its AI thinks for `THINK_TICKS`. Each fact is
## placed where nothing of player 1 reaches it in that time, so the sim plays both Worlds alike.

const Rig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")
const OpponentRig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")

## The ticks player 2's setup runs (the boarding walk, the lay, the switch) before the AI starts.
const SETUP_TICKS: int = 300
## The ticks the AI thinks after the setup.
const THINK_TICKS: int = 900
## Player 2's corner, far from player 1's base and from its first scouting in THINK_TICKS.
const FAR: Vector2i = Vector2i(33, 33)


## A World of the case `kind` with the fact (`hidden` true) or without it, the setup run and the
## reveal on; returns {"world", "loop"}.
func _world(kind: String, hidden: bool) -> Dictionary:
	var built: ScenarioDef = FactionRig.scenario("fossil", "fossil")
	var listed: Array[FactionDef] = [null]
	for _at: int in 2:
		listed.append(load("res://data/factions/fossil.tres") as FactionDef)
	built.factions = listed
	built.rules = load("res://data/rules.tres") as RulesDef
	var world: World = World.from_scenario(built)
	var loop: MatchLoop = Rig.loop_of(world)
	var setup: Array[Command] = []
	match kind:
		"mine":
			var truck: int = _unit(world, "fossil_shot_truck", FAR)
			if hidden:
				setup.append(
					Command.lay_mine(2, PackedInt32Array([truck]), _milli(FAR.x), _milli(FAR.y))
				)
		"carrier":
			var wagon: int = _unit(world, "fossil_bunk_wagon", FAR)
			var squads: PackedInt32Array = PackedInt32Array(
				[
					_unit(world, "rifle_squad", FAR + Vector2i(1, 0)),
					_unit(world, "rifle_squad", FAR + Vector2i(0, 1)),
				]
			)
			if hidden:
				setup.append(Command.board(2, squads, wagon))
			else:
				for id: int in squads:
					world.hp[world.index_of(id)] = 0  # Gone, as the boarded ones are from the map.
		"mend":
			var plant: int = Rig.give(world, 2, "power_plant", FAR.x, FAR.y)
			# Half its hit points and no credits: an on switch stays on and mends nothing, so the
			# building's health is the same in both Worlds (at full health it would drop back).
			var row: int = world.index_of(plant)
			world.hp[row] = world.type_max_hp[world.type_index[row]] / 2
			world.credits[2] = 0
			if hidden:
				setup.append(Command.mend(2, plant, true))
		"stance":
			var squad: int = _unit(world, "rifle_squad", FAR)
			if hidden:
				setup.append(Command.stance(2, PackedInt32Array([squad]), true))
	Rig.step(world, loop, setup)
	for _tick: int in SETUP_TICKS:
		Rig.step(world, loop)
	world.reveal_site[1] = world.unit_id[Rig.row_of(world, 1, "headquarters")]
	world.reveal[1] = Reveal.State.ON
	return {"world": world, "loop": loop}


func _unit(world: World, id: String, tile: Vector2i) -> int:
	return Rig.add_unit_of(world, 2, id, _milli(tile.x), _milli(tile.y))


func _milli(tile: int) -> int:
	return tile * PlayerView.MILLI_PER_TILE + PlayerView.TILE_CENTRE


## Every Command a fresh Hard fossil AI on player 1 sends over THINK_TICKS of `case`, one line each.
func _commands(case: Dictionary) -> PackedStringArray:
	var ai: OpponentAi = OpponentRig.opponent("fossil", "hard", 1)
	var lines: PackedStringArray = PackedStringArray()
	for command: Command in Rig.run(case["world"], case["loop"], [ai], THINK_TICKS):
		(
			lines
			. append(
				(
					"%d %d %d %s %d %d %d %s"
					% [
						command.tick,
						command.player_id,
						command.type,
						str(command.unit_ids),
						command.target_x,
						command.target_y,
						command.target_id,
						str(command.payload),
					]
				)
			)
		)
	return lines


## The two Worlds of `kind` hold the fact only when `hidden`, and the AI sends the same Commands.
func _assert_blind(kind: String, holds: Callable) -> void:
	var plain: Dictionary = _world(kind, false)
	var with_fact: Dictionary = _world(kind, true)
	assert_bool(holds.call(plain["world"])).override_failure_message(kind + " plain").is_false()
	assert_bool(holds.call(with_fact["world"])).override_failure_message(kind + " fact").is_true()
	var seen: PlayerView = PlayerView.of(with_fact["world"], 1)
	assert_int(seen.reveal_state[1]).is_equal(Reveal.State.ON)
	var first: PackedStringArray = _commands(plain)
	var second: PackedStringArray = _commands(with_fact)
	assert_int(first.size()).override_failure_message(kind + ": the AI sent nothing").is_greater(0)
	assert_array(second).override_failure_message(kind).is_equal(first)


func test_an_enemy_mine_without_a_record_changes_no_command() -> void:
	_assert_blind("mine", func(world: World) -> bool: return world.mine_count > 0)
	var case: Dictionary = _world("mine", true)
	assert_int(PlayerView.of(case["world"], 1).known_mines.size()).is_equal(0)


func test_the_squads_in_a_loaded_enemy_carrier_change_no_command() -> void:
	_assert_blind(
		"carrier",
		func(world: World) -> bool:
			var wagon: int = world.unit_id[Rig.row_of(world, 2, "fossil_bunk_wagon")]
			return Carry.aboard(world, wagon) > 0
	)


func test_an_enemy_buildings_mend_switch_changes_no_command() -> void:
	_assert_blind(
		"mend",
		func(world: World) -> bool: return world.cargo[Rig.row_of(world, 2, "power_plant")] != 0
	)


## The scenario's own two squads of player 2 stand too; only the one at FAR holds in the second
## World.
func test_an_enemy_units_hold_stance_changes_no_command() -> void:
	_assert_blind(
		"stance",
		func(world: World) -> bool:
			for row: int in world.unit_count():
				if world.owner[row] == 2 and world.stance[row] != 0:
					return true
			return false
	)
