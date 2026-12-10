extends GdUnitTestSuite
## CLAIM (plan row P724, ADR 0056 section 8). 16 x 16 open grass: player 1 with a barracks (id 1)
## and rifles 2 and 3 in `force`; player 2 with a barracks (id 4) and a light tank (id 5); a
## neutral harvester (id 6, unarmed, 800 hp) in the neutral group `rig` at tile (8, 8). Checks
## every 3 ticks; a long SURVIVE keeps the match going. The marks are checked through
## `Mission.remove_step` on a check tick, the removal and the re-insert through `Sim.step`.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const CLAIM: int = MissionObjectiveDef.Kind.CLAIM
const RIG_ID: int = 6
const HARVESTER: String = "res://data/units/harvester.tres"
const REACH: int = 1500
const CENTRE: Vector2i = Vector2i(8500, 8500)


func _scenario(ticks: int = 9, local: int = 1) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	scenario.local_player = local
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 12), &""),
		Rig.spawn(1, Rig.RIFLE, 2, Vector2i(2, 5), &"force"),
		Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(12, 12), &""),
		Rig.spawn(2, Rig.TANK, 1, Vector2i(14, 2), &""),
		Rig.spawn(0, HARVESTER, 1, Vector2i(8, 8), &"rig"),
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.groups = [Rig.group(&"force", 1, 0), Rig.group(&"rig", 0, 0)]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	var take: MissionObjectiveDef = Rig.objective(&"take", CLAIM)
	take.group = &"rig"
	take.reach = REACH
	take.ticks = ticks
	take.count = 1
	mission.objectives = [survive, take]
	scenario.mission = mission
	return scenario


func _world(scenario: ScenarioDef = _scenario()) -> World:
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	for id: int in [2, 3, 5]:
		_place(world, id, Vector2i(500, 500 + id * 1000))
	return world


func _place(world: World, id: int, at: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = at.x
	world.pos_y[row] = at.y


## `Mission.remove_step` on the next check tick.
func _mark(world: World) -> void:
	world.tick += 3 - world.tick % 3 if world.tick % 3 != 0 else 0
	Mission.remove_step(world)
	world.tick += 1


func _count(world: World) -> int:
	return world.mission_claim_progress[1 * Mission.CLAIM_TARGETS]


## Counts up by the check period while an own row is in reach (exactly at `reach`, not one milli
## more), pauses when nobody is, and goes back to 0 when another player's row is in reach, with or
## without an own row beside it.
func test_the_count_rises_pauses_and_resets_when_contested() -> void:
	var world: World = _world(_scenario(30))
	_place(world, 2, CENTRE + Vector2i(REACH, 0))
	_mark(world)
	assert_int(_count(world)).is_equal(3)
	_place(world, 2, CENTRE + Vector2i(REACH + 1, 0))
	_mark(world)
	assert_int(_count(world)).is_equal(3)  # Nobody in reach: paused.
	_place(world, 2, CENTRE + Vector2i(0, REACH))
	_mark(world)
	assert_int(_count(world)).is_equal(6)
	_place(world, 5, CENTRE - Vector2i(REACH, 0))
	_mark(world)
	assert_int(_count(world)).is_equal(0)  # Contested.
	_place(world, 2, Vector2i(500, 500))
	_mark(world)
	assert_int(_count(world)).is_equal(0)  # The enemy alone.
	_place(world, 5, Vector2i(500, 4500))
	_place(world, 2, CENTRE)
	_mark(world)
	assert_int(_count(world)).is_equal(3)


## Buildings neither claim nor contest: the mission's player's barracks in reach counts nothing, and
## the enemy's barracks in reach does not reset a count an own unit is raising.
func test_buildings_neither_claim_nor_contest() -> void:
	var world: World = _world(_scenario(30))
	_place(world, 1, CENTRE + Vector2i(1000, 0))
	_mark(world)
	assert_int(_count(world)).is_equal(0)
	_place(world, 2, CENTRE + Vector2i(0, 1000))
	_place(world, 4, CENTRE - Vector2i(1000, 0))
	_mark(world)
	_mark(world)
	assert_int(_count(world)).is_equal(6)


## An aircraft neither claims: a rifle whose type is made AIR stands in reach and counts nothing.
func test_aircraft_do_not_claim() -> void:
	var world: World = _world(_scenario(30))
	world.type_move_class[world.type_index[world.index_of(2)]] = World.MoveClass.AIR
	_place(world, 2, CENTRE + Vector2i(1000, 0))
	_mark(world)
	assert_int(_count(world)).is_equal(0)


## Between checks nothing counts; the claim lands on the check that reaches `ticks`, not before.
func test_the_claim_lands_at_the_claim_ticks_exactly() -> void:
	var world: World = _world(_scenario(6))
	_place(world, 2, CENTRE)
	world.tick = 1
	Mission.remove_step(world)
	assert_int(_count(world)).is_equal(0)
	_mark(world)
	var row: int = world.index_of(RIG_ID)
	assert_array([_count(world), world.hp[row], world.mission_claim_id.size()]).is_equal(
		[3, 800, 0]
	)
	_mark(world)
	assert_int(_count(world)).is_equal(6)
	assert_array([world.hp[row], world.build_left[row]]).is_equal([0, Mission.CLAIMED])
	assert_array(Array(world.mission_claim_id)).is_equal([RIG_ID])
	var last: int = world.mission_member_state.size() - 1
	assert_int(world.mission_member_state[last]).is_equal(MissionGroupDef.MemberState.CLAIMED)


## Stepped: the claimed row leaves in REMOVE with DIED flag 5 and no loss, and is back in the same
## tick with the same id, hp and place as a row of the local player, with a CLAIMED event; the
## scratch arrays are empty at the tick's end; CLAIM is DONE; the derived lists hold it.
func test_a_claimed_row_comes_back_with_its_id_for_the_claimer() -> void:
	var world: World = _world(_scenario(3))
	world.had_producer.fill(1)
	_place(world, 2, CENTRE + Vector2i(1000, 0))
	var hp: int = world.hp[world.index_of(RIG_ID)]
	var lost: Array = [Array(world.stat_lost_units), Array(world.stat_lost_buildings)]
	var rows: int = world.unit_count()
	Sim.step(world, [])  # Tick 0, a check tick.
	var row: int = world.index_of(RIG_ID)
	assert_int(row).is_greater_equal(0)
	assert_array([world.owner[row], world.hp[row], world.build_left[row]]).is_equal([1, hp, 0])
	assert_array([world.pos_x[row], world.pos_y[row]]).is_equal([CENTRE.x, CENTRE.y])
	assert_int(world.order[row]).is_equal(World.Order.IDLE)
	assert_int(world.unit_count()).is_equal(rows)
	assert_array(_events(world, RIG_ID)).is_equal([[World.Event.DIED, 5], [World.Event.CLAIMED, 1]])
	assert_array([Array(world.stat_lost_units), Array(world.stat_lost_buildings)]).is_equal(lost)
	for name: StringName in Mission.CLAIM_SCRATCH:
		(
			assert_int((world.get(name) as PackedInt32Array).size())
			. override_failure_message(name)
			. is_equal(0)
		)
	assert_int(world.mission_obj_state[1]).is_equal(MissionObjectiveDef.State.DONE)
	assert_int(world.mission_obj_progress[1]).is_equal(1)
	for _tick: int in 6:
		Sim.step(world, [])
	assert_int(world.owner[world.index_of(RIG_ID)]).is_equal(1)


## A claimed tanker joins the claimer's harvesters: the derived lists rebuilt in the same step's
## ECONOMY (on `rows_version`) hold its new row.
func test_a_claimed_tanker_joins_the_harvester_list() -> void:
	var world: World = _world(_scenario(3))
	# The loaded World already holds the derived lists (prepare sums power, which builds them, row
	# 140), so start from empty ones: the step must rebuild them, whichever phase built them first.
	world.harvester_rows.clear()
	world._lists_version = -1
	assert_bool(world.harvester_rows.has(world.index_of(RIG_ID))).is_false()
	_place(world, 2, CENTRE + Vector2i(1000, 0))
	Sim.step(world, [])
	var row: int = world.index_of(RIG_ID)
	assert_int(world.owner[row]).is_equal(1)
	assert_bool(world.harvester_rows.has(row)).is_true()


## The claimer is the mission's player, whoever that is: with player 2 local, player 2's tank claims
## the rig and player 1's rifles in reach contest it.
func test_player_2_claims_when_it_is_the_missions_player() -> void:
	var world: World = _world(_scenario(3, 2))
	_place(world, 5, CENTRE + Vector2i(0, 1000))
	_place(world, 2, CENTRE - Vector2i(0, 1000))
	_mark(world)
	assert_int(_count(world)).is_equal(0)
	_place(world, 2, Vector2i(500, 500))
	world.tick = 3
	Sim.step(world, [])
	var row: int = world.index_of(RIG_ID)
	assert_int(world.owner[row]).is_equal(2)


## Two runs of the same claim give the same state hash after every tick, and the claim is in both.
func test_a_claim_replays_to_the_same_hashes() -> void:
	var first: World = _world(_scenario(6))
	var second: World = _world(_scenario(6))
	for world: World in [first, second]:
		_place(world, 2, CENTRE + Vector2i(800, 0))
	for _tick: int in 15:
		Sim.step(first, [])
		Sim.step(second, [])
		assert_int(first.state_hash()).is_equal(second.state_hash())
	assert_int(first.owner[first.index_of(RIG_ID)]).is_equal(1)


## The data rules: a neutral group of 1 to 8 mobile ground units, a count of 1 up to them, a reach
## and claim ticks above 0.
func test_the_rules_of_claim() -> void:
	var breaks: Dictionary = {
		"owner": func(s: ScenarioDef) -> void: s.mission.groups[1].owner = 2,
		"targets": func(s: ScenarioDef) -> void: s.spawns[4].count = 9,
		"count": func(s: ScenarioDef) -> void: s.mission.objectives[1].count = 2,
		"none": func(s: ScenarioDef) -> void: s.mission.objectives[1].count = 0,
		"reach": func(s: ScenarioDef) -> void: s.mission.objectives[1].reach = 0,
		"ticks": func(s: ScenarioDef) -> void: s.mission.objectives[1].ticks = 0,
		"building": func(s: ScenarioDef) -> void: s.spawns[4].unit = load(Rig.POWER) as UnitDef,
		"armed": func(s: ScenarioDef) -> void: s.spawns[4].unit = load(Rig.TANK) as UnitDef,
	}
	for name: String in breaks:
		var scenario: ScenarioDef = _scenario()
		(breaks[name] as Callable).call(scenario)
		(
			assert_bool(MissionRules.problems(scenario).is_empty())
			. override_failure_message(name)
			. is_false()
		)
	var eight: ScenarioDef = _scenario()
	eight.spawns[4].count = 8
	eight.mission.objectives[1].count = 8
	assert_array(MissionRules.problems(eight)).is_empty()


## The claim progress exists only with a CLAIM: objectives x 8.
func test_the_claim_counts_exist_only_with_a_claim() -> void:
	assert_int(_world().mission_claim_progress.size()).is_equal(2 * Mission.CLAIM_TARGETS)
	var plain: ScenarioDef = _scenario()
	plain.mission.objectives = [plain.mission.objectives[0]]
	assert_int(_world(plain).mission_claim_progress.size()).is_equal(0)


## The [kind, flag or owner] of the DIED, SPAWNED and CLAIMED records of `id` in the last step.
func _events(world: World, id: int) -> Array:
	var found: Array = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at + 1] != id:
			continue
		if world.events[at] == World.Event.DIED:
			found.append([World.Event.DIED, world.events[at + Removal.DIED_FLAG_AT]])
		elif world.events[at] == World.Event.SPAWNED or world.events[at] == World.Event.CLAIMED:
			found.append([world.events[at], world.events[at + 5]])
	return found
