extends GdUnitTestSuite
## VISIT, PLANT, GROUP_SEEN and UNSEEN (plan row P723, ADR 0056 section 8). 16 x 16 open grass:
## player 1 (local) with a barracks (id 1) and rifles 2 and 3 in `force`, plus rifle 4 in no group;
## player 2 with a power plant (id 5, 2 x 2, 800 hp) in `target` and a light tank (id 6) in `watch`.
## Three one-tile areas on row 0 at columns 0, 4 and 8. Checks every 3 ticks; a long SURVIVE keeps
## the match going. Checks are called straight (`Mission.check`, `Mission.charge_step` on a check
## tick), or stepped through `Sim.step` where REMOVE and the fog matter.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const VISIT: int = MissionObjectiveDef.Kind.VISIT
const PLANT: int = MissionObjectiveDef.Kind.PLANT
const UNSEEN: int = MissionObjectiveDef.Kind.UNSEEN
const ACTIVE: int = MissionObjectiveDef.State.ACTIVE
const DONE: int = MissionObjectiveDef.State.DONE
const FAILED: int = MissionObjectiveDef.State.FAILED
const PLANT_ID: int = 5
const LOCKUP_ID: int = 7
const REACH: int = 500


func _scenario(goal: MissionObjectiveDef) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 12), &""),
		Rig.spawn(1, Rig.RIFLE, 2, Vector2i(2, 5), &"force"),
		Rig.spawn(1, Rig.RIFLE, 1, Vector2i(2, 8), &""),
		Rig.spawn(2, Rig.POWER, 1, Vector2i(10, 10), &"target"),
		Rig.spawn(2, Rig.TANK, 1, Vector2i(14, 2), &"watch"),
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.areas = [
		Rig.area(&"a", Vector2i(0, 0)),
		Rig.area(&"b", Vector2i(4, 0)),
		Rig.area(&"c", Vector2i(8, 0))
	]
	mission.groups = [
		Rig.group(&"force", 1, 0), Rig.group(&"target", 2, 0), Rig.group(&"watch", 2, 0)
	]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	mission.objectives = [survive, goal]
	scenario.mission = mission
	return scenario


func _world(scenario: ScenarioDef) -> World:
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


func _visit(group: StringName = &"", type: StringName = &"") -> MissionObjectiveDef:
	var goal: MissionObjectiveDef = Rig.objective(&"scout", VISIT)
	goal.areas = [&"c", &"a", &"b"]  # Bit k is the k-th listed area, not the area index.
	goal.group = group
	goal.unit_type = type
	return goal


func _plant(damage: int, ticks: int = 6) -> MissionObjectiveDef:
	var goal: MissionObjectiveDef = Rig.objective(&"charge", PLANT)
	goal.group = &"target"
	goal.unit_type = &"rifle_squad"
	goal.reach = REACH
	goal.ticks = ticks
	goal.amount = damage
	goal.count = 1
	return goal


func _place(world: World, id: int, x: int, y: int) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = x
	world.pos_y[row] = y


## Puts `id` in the one-tile area at column `col` of row 0.
func _into(world: World, id: int, col: int) -> void:
	_place(world, id, col * 1000 + 500, 500)


## Away from every area and the plant.
func _away(world: World, id: int) -> void:
	_place(world, id, 6500, 6500)


## The plant's footprint, left edge and middle line, in milli-tiles.
func _plant_edge(world: World) -> Vector2i:
	var origin: Vector2i = Buildings.footprint_origin(world, world.index_of(PLANT_ID))
	return Vector2i(origin.x * 1000, origin.y * 1000 + 1000)


## `Mission.charge_step` on the next check tick.
func _charge_step(world: World) -> void:
	world.tick += 3 - world.tick % 3 if world.tick % 3 != 0 else 0
	Mission.charge_step(world)
	world.tick += 1


## VISIT: the bits come in any order, each listed area's own bit, and stay set; DONE at all three.
func test_visit_sets_a_bit_per_area_in_any_order() -> void:
	var world: World = _world(_scenario(_visit()))
	for id: int in [2, 3, 4]:
		_away(world, id)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(0)
	_into(world, 2, 8)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(1)
	_into(world, 2, 0)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(3)
	assert_int(world.mission_obj_state[1]).is_equal(ACTIVE)
	_away(world, 2)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(3)
	_into(world, 3, 4)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(7)
	assert_int(world.mission_obj_state[1]).is_equal(DONE)


## VISIT with a group counts its members only; with a type, that type only; with neither, units
## only (the barracks never counts); an enemy's row never counts.
func test_visit_counts_the_qualifying_rows_only() -> void:
	var grouped: World = _world(_scenario(_visit(&"force")))
	_away(grouped, 2)
	_away(grouped, 3)
	_into(grouped, 4, 0)
	_into(grouped, 6, 4)
	Mission.check(grouped)
	assert_int(grouped.mission_obj_progress[1]).is_equal(0)
	_into(grouped, 3, 4)
	Mission.check(grouped)
	assert_int(grouped.mission_obj_progress[1]).is_equal(4)
	var typed: World = _world(_scenario(_visit(&"", &"light_tank")))
	_into(typed, 4, 0)
	Mission.check(typed)
	assert_int(typed.mission_obj_progress[1]).is_equal(0)
	var any: World = _world(_scenario(_visit()))
	for id: int in [2, 3, 4]:
		_away(any, id)
	_into(any, 1, 8)
	_into(any, 6, 0)  # The enemy's tank.
	Mission.check(any)
	assert_int(any.mission_obj_progress[1]).is_equal(0)


## PLANT counts up by the check period while a planter stands within reach of the footprint, and is
## set back to 0 when none does; the reach is exact, one milli-tile more is out.
func test_plant_counts_up_and_resets_when_the_planter_leaves() -> void:
	var world: World = _world(_scenario(_plant(100, 12)))
	for id: int in [2, 3, 4]:
		_away(world, id)
	var edge: Vector2i = _plant_edge(world)
	_place(world, 2, edge.x - REACH, edge.y)
	_charge_step(world)
	assert_int(world.mission_plant_progress[1 * Mission.PLANT_TARGETS]).is_equal(3)
	_charge_step(world)
	assert_int(world.mission_plant_progress[1 * Mission.PLANT_TARGETS]).is_equal(6)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(0)  # Part way is no charge.
	_place(world, 2, edge.x - REACH - 1, edge.y)
	_charge_step(world)
	assert_int(world.mission_plant_progress[1 * Mission.PLANT_TARGETS]).is_equal(0)
	assert_int(world.hp[world.index_of(PLANT_ID)]).is_equal(800)


## Between checks nothing counts; a row of another type or of the enemy plants nothing.
func test_plant_needs_a_check_tick_and_an_own_planter() -> void:
	var world: World = _world(_scenario(_plant(100)))
	var edge: Vector2i = _plant_edge(world)
	for id: int in [2, 3, 4]:
		_away(world, id)
	_place(world, 6, edge.x - 100, edge.y)  # The enemy's tank.
	world.owner[world.index_of(4)] = 2  # An enemy row of the planter type.
	_place(world, 4, edge.x - 100, edge.y)
	_charge_step(world)
	assert_int(world.mission_plant_progress[Mission.PLANT_TARGETS]).is_equal(0)
	_away(world, 4)
	_place(world, 2, edge.x - 100, edge.y)
	world.tick = 4
	Mission.charge_step(world)
	assert_int(world.mission_plant_progress[Mission.PLANT_TARGETS]).is_equal(0)


## At the plant ticks the charge goes off once in REMOVE: the target loses the damage, the objective
## counts one charge and is DONE at the next check; the count stops there.
func test_the_charge_goes_off_once_and_counts() -> void:
	var world: World = _world(_scenario(_plant(300)))
	for id: int in [2, 3, 4]:
		_away(world, id)
	var edge: Vector2i = _plant_edge(world)
	_place(world, 2, edge.x - 100, edge.y)
	_charge_step(world)
	assert_int(world.hp[world.index_of(PLANT_ID)]).is_equal(800)
	_charge_step(world)
	assert_int(world.hp[world.index_of(PLANT_ID)]).is_equal(500)
	_charge_step(world)
	assert_int(world.hp[world.index_of(PLANT_ID)]).is_equal(500)
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(1)
	assert_int(world.mission_obj_state[1]).is_equal(DONE)


## A charge that destroys the target kills it as an ordinary death in the same tick: DIED flag 0 and
## a lost building for its owner (counted, as for any death, once the owner had a producer).
func test_a_charge_that_destroys_the_target_is_an_ordinary_death() -> void:
	var world: World = _world(_scenario(_plant(5000, 3)))
	world.had_producer[2] = 1
	var edge: Vector2i = _plant_edge(world)
	var lost: int = world.stat_lost_buildings[2]
	var died: Array = []
	for _tick: int in 12:
		for id: int in [3, 4, 6]:
			_away(world, id)
		_place(world, 2, edge.x - 100, edge.y)
		var check: bool = world.tick % 3 == 0
		Sim.step(world, [])
		for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
			if world.events[at] == World.Event.DIED and world.events[at + 1] == PLANT_ID:
				died = [check, world.events[at + Removal.DIED_FLAG_AT]]
		if not died.is_empty():
			break
	assert_array(died).is_equal([true, 0])
	assert_int(world.index_of(PLANT_ID)).is_less(0)
	assert_int(world.stat_lost_buildings[2]).is_equal(lost + 1)


## PLANT counts charges, not deaths: a target part way to its charge that dies to fire counts
## nothing, and a dying target (hp 0 before REMOVE) takes no charge even with a planter in reach.
func test_a_target_destroyed_by_fire_counts_no_charge() -> void:
	var world: World = _world(_scenario(_plant(300, 6)))
	for id: int in [3, 4]:
		_away(world, id)
	var edge: Vector2i = _plant_edge(world)
	_place(world, 2, edge.x - 100, edge.y)
	_charge_step(world)
	assert_int(world.mission_plant_progress[Mission.PLANT_TARGETS]).is_equal(3)
	world.hp[world.index_of(PLANT_ID)] = 0  # Killed by fire this tick.
	_charge_step(world)
	assert_int(world.hp[world.index_of(PLANT_ID)]).is_equal(0)
	assert_int(world.mission_plant_progress[Mission.PLANT_TARGETS]).is_equal(3)
	world.remove_dead()
	Mission.check(world)
	assert_int(world.mission_obj_progress[1]).is_equal(0)
	assert_int(world.mission_obj_state[1]).is_equal(ACTIVE)


## A charge that destroys a carrier with passenger records ends as a kill by fire does: the
## records are ejected by `Carry.perish` in the same REMOVE, none is left aboard, and PLANT is DONE.
func test_a_charge_that_destroys_a_carrier_ejects_its_passengers() -> void:
	var charged: World = _world(_held(_plant(5000, 3)))
	var fired: World = _world(_held(_plant(5000, 3)))
	for world: World in [charged, fired]:
		assert_int(world.pass_count).is_equal(2)
		for id: int in [3, 4, 6]:
			_away(world, id)
		var origin: Vector2i = Buildings.footprint_origin(world, world.index_of(LOCKUP_ID))
		_place(world, 2, origin.x * 1000 - 100, origin.y * 1000 + 500)
	fired.hp[fired.index_of(LOCKUP_ID)] = 0
	fired.mission_plant_progress.fill(0)
	Sim.step(charged, [])
	Sim.step(fired, [])
	for world: World in [charged, fired]:
		assert_int(world.index_of(LOCKUP_ID)).is_less(0)
		assert_int(world.pass_count).is_equal(0)
	assert_array(_crew(charged)).is_equal(_crew(fired))
	assert_int(charged.mission_obj_state[1]).is_equal(DONE)


## The fixture with player 2's 2 x 2 lockup (id 7, group `hold`) holding two of player 1's rifle
## squads (site `cells`, group `crew`), and `goal` charged on the lockup.
func _held(goal: MissionObjectiveDef) -> ScenarioDef:
	var scenario: ScenarioDef = _scenario(goal)
	var lockup: BuildingDef = BuildingDef.new()
	lockup.type_id = &"test_lockup"
	lockup.max_hp = 1000
	lockup.armour = World.Armour.BUILDING
	lockup.footprint = Vector2i(2, 2)
	lockup.carry_slots = 2
	var hold: SpawnDef = Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(10, 4), &"hold")
	hold.unit = lockup
	scenario.spawns.append(hold)
	scenario.mission.groups.append_array([Rig.group(&"hold", 2, 0), Rig.group(&"crew", 1, 0)])
	var site: MissionCaptiveDef = MissionCaptiveDef.new()
	site.id = &"cells"
	site.unit_type = &"rifle_squad"
	site.count = 2
	site.holding_group = &"hold"
	site.release = 0
	site.muster_tile = Vector2i(8, 8)
	site.extraction = &"a"
	site.group = &"crew"
	scenario.mission.captives = [site]
	goal.group = &"hold"
	return scenario


## The crew's rows after the step: [id, x, y, hp] each, in id order.
func _crew(world: World) -> Array:
	var rows: Array = []
	for id: int in [8, 9]:
		var row: int = world.index_of(id)
		rows.append([id, world.pos_x[row], world.pos_y[row], world.hp[row]] if row >= 0 else [id])
	return rows


## `mission_plant_progress` is sized only by a mission with a PLANT: objectives x 4.
func test_the_plant_counts_exist_only_with_a_plant() -> void:
	assert_int(_world(_scenario(_visit())).mission_plant_progress.size()).is_equal(0)
	var world: World = _world(_scenario(_plant(100)))
	assert_int(world.mission_plant_progress.size()).is_equal(2 * Mission.PLANT_TARGETS)


## UNSEEN fails when the watcher's fog `visible` count at a living member's cell is above 0, and
## GROUP_SEEN holds then; a dead member, or another player's fog, sees nothing.
func test_unseen_and_group_seen_read_the_watchers_fog() -> void:
	var scenario: ScenarioDef = _scenario(_unseen())
	var seen: MissionTriggerDef = MissionTriggerDef.new()
	seen.id = &"alarm"
	seen.condition = MissionTriggerDef.Condition.GROUP_SEEN
	seen.group = &"force"
	seen.player = 2
	var flag: MissionActionDef = MissionActionDef.new()
	flag.kind = MissionActionDef.Kind.SET_FLAG
	flag.index = 1
	flag.value = 1
	seen.actions = [flag]
	scenario.mission.triggers = [seen]
	var world: World = _world(scenario)
	var fog: FogGrid = world.fog
	fog.visible.fill(0)
	var cell: int = 5 * fog.cols + 2  # Rifle 2's tile (2, 5).
	_place(world, 2, 2500, 5500)
	_place(world, 3, 6500, 6500)
	fog.visible[cell] = 1  # Player 1's own block: not the watcher's.
	Mission.check(world)
	assert_int(world.mission_obj_state[1]).is_equal(ACTIVE)
	assert_int(world.mission_flags[1]).is_equal(0)
	fog.visible[fog.cells + cell] = 1
	world.hp[world.index_of(2)] = 0
	Mission.check(world)
	assert_int(world.mission_obj_state[1]).is_equal(ACTIVE)
	world.hp[world.index_of(2)] = 100
	Mission.check(world)
	assert_int(world.mission_obj_state[1]).is_equal(FAILED)
	assert_int(world.mission_flags[1]).is_equal(1)


func _unseen() -> MissionObjectiveDef:
	var goal: MissionObjectiveDef = Rig.objective(&"quiet", UNSEEN)
	goal.role = MissionObjectiveDef.Role.BONUS
	goal.group = &"force"
	goal.watcher = 2
	return goal


## Stepped: a member walked into the tank's sight is seen within the fog cadence plus one check.
func test_unseen_lags_at_most_the_fog_cadence() -> void:
	var world: World = _world(_scenario(_unseen()))
	Sim.step(world, [])
	assert_int(world.mission_obj_state[1]).is_equal(ACTIVE)
	var steps: int = 0
	while world.mission_obj_state[1] == ACTIVE and steps < 20:
		_place(world, 3, 12500, 2500)
		Sim.step(world, [])
		steps += 1
	assert_int(world.mission_obj_state[1]).is_equal(FAILED)
	assert_int(steps).is_less_equal(world.fog_period_ticks + world.mission_period)


## The rules: PLANT's targets (at most 4, a count of 1 up to them), planter type, ticks and damage;
## UNSEEN's watcher; GROUP_SEEN's group and player.
func test_the_rules_of_plant_unseen_and_group_seen() -> void:
	var breaks: Dictionary = {
		"targets": func(s: ScenarioDef) -> void: s.spawns[3].count = 5,
		"count": func(s: ScenarioDef) -> void: s.mission.objectives[1].count = 2,
		"none": func(s: ScenarioDef) -> void: s.mission.objectives[1].count = 0,
		"type": func(s: ScenarioDef) -> void: s.mission.objectives[1].unit_type = &"",
		"ticks": func(s: ScenarioDef) -> void: s.mission.objectives[1].ticks = 0,
		"damage": func(s: ScenarioDef) -> void: s.mission.objectives[1].amount = 0,
		"reach": func(s: ScenarioDef) -> void: s.mission.objectives[1].reach = 0,
	}
	for name: String in breaks:
		var scenario: ScenarioDef = _scenario(_plant(100))
		(breaks[name] as Callable).call(scenario)
		(
			assert_bool(MissionRules.problems(scenario).is_empty())
			. override_failure_message(name)
			. is_false()
		)
	var blind: ScenarioDef = _scenario(_unseen())
	blind.mission.objectives[1].watcher = 3
	assert_array(MissionRules.problems(blind)).is_not_empty()
	var theirs: ScenarioDef = _scenario(_unseen())
	theirs.mission.objectives[1].group = &"watch"
	assert_array(MissionRules.problems(theirs)).is_not_empty()
	assert_array(MissionRules.problems(_scenario(_visit(&"watch")))).is_not_empty()
	assert_array(MissionRules.problems(_scenario(_visit(&"force", &"rifle_squad")))).is_not_empty()
	assert_array(MissionRules.problems(_scenario(_visit(&"force")))).is_empty()
	for player: int in [0, 3]:
		var scenario: ScenarioDef = _scenario(_visit())
		var seen: MissionTriggerDef = MissionTriggerDef.new()
		seen.id = &"alarm"
		seen.condition = MissionTriggerDef.Condition.GROUP_SEEN
		seen.group = &"force"
		seen.player = player
		scenario.mission.triggers = [seen]
		assert_array(MissionRules.problems(scenario)).is_not_empty()
		seen.player = 2
		assert_array(MissionRules.problems(scenario)).is_empty()
		seen.group = &""
		assert_array(MissionRules.problems(scenario)).is_not_empty()
