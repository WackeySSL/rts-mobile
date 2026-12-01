extends GdUnitTestSuite
## The AI in missions (plan row P706, ADR 0056 section 11). A 20 x 20 mission world: player 1
## (local) has a barracks (id 1) and a rifle squad (id 2) in `force`; player 2 has heavy tanks 3 and
## 4 in `keep` (AI_KEEP), 5 and 6 in `squad`, 7 and 8 in no group, and a Headquarters (id 9). A TICK
## 0 trigger spawns heavy tanks 10 and 11 into `squad` with a MOVE across the map. Objective 0 is a
## long SURVIVE. Player 2's view and controllers are tested here; the opponent's economy runs on the
## fossil mirror of Kestrel Flats with a mission that forbids it the barracks, the light tank and
## the tanker.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const Mission: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const MIRROR: String = "res://data/scenarios/skirmish_kestrel_flats_fossil_mirror.tres"
const HQ: String = "res://data/units/headquarters.tres"
const KEEP_BITS: int = PlayerView.MISSION_MEMBER | PlayerView.MISSION_KEEP


func _scenario() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(20, 20)
	scenario.rules = load(Mission.RULES) as RulesDef
	scenario.player_count = 2
	scenario.spawns = [
		Mission.spawn(1, Mission.BARRACKS, 1, Vector2i(1, 1), &""),
		Mission.spawn(1, Mission.RIFLE, 1, Vector2i(2, 5), &"force"),
		Mission.spawn(2, Mission.HEAVY, 2, Vector2i(10, 2), &"keep"),
		Mission.spawn(2, Mission.HEAVY, 2, Vector2i(10, 6), &"squad"),
		Mission.spawn(2, Mission.HEAVY, 2, Vector2i(10, 10), &""),
		Mission.spawn(2, HQ, 1, Vector2i(15, 15), &""),
	]
	var rules: MissionRulesDef = MissionRulesDef.new()
	rules.check_period_ticks = 3
	rules.groups = [
		Mission.group(&"force", 1, 0),
		Mission.group(&"keep", 2, MissionGroupDef.Flag.AI_KEEP),
		Mission.group(&"squad", 2, 0),
	]
	var wave: MissionTriggerDef = MissionTriggerDef.new()
	wave.id = &"wave"
	var spawn: MissionActionDef = MissionActionDef.new()
	spawn.kind = MissionActionDef.Kind.SPAWN
	spawn.group = &"squad"
	spawn.tile = Vector2i(18, 2)
	spawn.target_tile = Vector2i(2, 17)
	spawn.order = World.Order.MOVE
	spawn.spawns = [Mission.spawn(0, Mission.HEAVY, 2, Vector2i.ZERO, &"")]
	wave.actions = [spawn]
	rules.triggers = [wave]
	var survive: MissionObjectiveDef = Mission.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	rules.objectives = [survive]
	scenario.mission = rules
	return scenario


func _world() -> World:
	var scenario: ScenarioDef = _scenario()
	assert_array(MissionRules.problems(scenario)).is_empty()
	return World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))


func _units(intel: AiIntel, world: World) -> Array[int]:
	var memory: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	intel.refresh(PlayerView.of(world, 2), memory)
	var ids: Array[int] = []
	ids.assign(Array(memory.unit_id))
	return ids


## The squads take the free tanks and a group's resting ones, never the AI_KEEP guards, and a moving
## scripted wave only once it has come to rest; then for good.
func test_the_squads_leave_keep_rows_and_a_scripted_wave_until_it_rests() -> void:
	var world: World = _world()
	var intel: AiIntel = AiIntel.create(Rig.def_of("fossil"), Rig.level_of("normal"), 2)
	assert_array(_units(intel, world)).is_equal([5, 6, 7, 8])
	Sim.step(world, [])  # The wave (10, 11) arrives with its MOVE.
	assert_int(world.order[world.index_of(10)]).is_equal(World.Order.MOVE)
	assert_array(_units(intel, world)).is_equal([5, 6, 7, 8])
	world.order[world.index_of(10)] = World.Order.IDLE
	assert_array(_units(intel, world)).is_equal([5, 6, 7, 8, 10])
	world.order[world.index_of(10)] = World.Order.ATTACK_MOVE  # The AI's own order later.
	world.order[world.index_of(3)] = World.Order.IDLE
	assert_array(_units(intel, world)).is_equal([5, 6, 7, 8, 10])


## The view's mission facts are public or the viewer's own: another player's groups never show.
func test_the_view_shows_the_public_mission_state_and_only_its_own_groups() -> void:
	var world: World = _world()
	world.mission_flags[4] = 1
	var own: PlayerView = PlayerView.of(world, 2)
	var other: PlayerView = PlayerView.of(world, 1)
	assert_int(own.own_mission(3)).is_equal(KEEP_BITS)
	assert_int(own.own_mission(5)).is_equal(PlayerView.MISSION_MEMBER)
	assert_int(own.own_mission(7)).is_equal(0)
	assert_int(own.own_mission(2)).is_equal(0)  # Player 1's force.
	assert_int(other.own_mission(2)).is_equal(PlayerView.MISSION_MEMBER)
	for id: int in [3, 4, 5, 6]:
		assert_int(other.own_mission(id)).override_failure_message(str(id)).is_equal(0)
	assert_int(own.mission_flags[4]).is_equal(1)
	assert_array(Array(own.mission_obj_state)).is_equal(Array(world.mission_obj_state))
	world.mission_flags[4] = 0  # A copy: the World's write after `of` changes no answer.
	assert_int(own.mission_flags[4]).is_equal(1)
	var skirmish: World = World.from_scenario(load(MIRROR) as ScenarioDef, DetRandom.create(1, 1))
	var plain: PlayerView = PlayerView.of(skirmish, 2)
	assert_array(Array(plain.mission_flags)).is_empty()
	assert_int(plain.own_mission(plain.row_id(plain.own_rows[0]))).is_equal(0)


## The opponent queues nothing the mission forbids it (no QUEUE is sent, none dropped) and goes on
## past the forbidden step of its build order.
func test_the_opponent_never_queues_a_forbidden_type_and_builds_past_it() -> void:
	var scenario: ScenarioDef = (load(MIRROR) as ScenarioDef).duplicate() as ScenarioDef
	var rules: MissionRulesDef = MissionRulesDef.new()
	var survive: MissionObjectiveDef = Mission.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 99999
	rules.objectives = [survive]
	rules.forbidden_players = PackedInt32Array([2, 2, 2])
	rules.forbidden_types = [&"barracks", &"light_tank", &"harvester"]
	scenario.mission = rules
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
	var forbidden: Array[int] = [
		world.type_ids.find(&"barracks"),
		world.type_ids.find(&"light_tank"),
		world.type_ids.find(&"harvester"),
	]
	var controllers: Array[AiController] = [Rig.opponent("fossil", "normal", 2, 5)]
	var commands: Array[Command] = []
	var batch: AiBatch = AiBatch.new()
	var queued: Array[int] = []
	for _tick: int in 3000:  # Long enough for a second tanker and the vehicle factory.
		AiDriver.lagged_tick(world, controllers, commands, batch)
		for command: Command in commands:
			if command.type == Command.Type.QUEUE:
				queued.append(command.payload[0])
			command.tick = world.tick
		Sim.step(world, commands)
		commands.clear()
	for type: int in forbidden:
		assert_bool(queued.has(type)).override_failure_message(str(type)).is_false()
	assert_bool(queued.has(world.type_ids.find(&"vehicle_factory"))).is_true()
	assert_int(world.dropped_commands).is_equal(0)


## TutorialAi's FLAG and OBJECTIVE triggers hold at their edge only; its orders leave the AI_KEEP
## guards; PLACE puts the ready head down on a slot the view accepts.
func test_tutorial_ai_flag_objective_and_place_steps() -> void:
	var world: World = _world()
	var script: TutorialScriptDef = TutorialScriptDef.new()
	script.think_period = 1
	script.steps = [
		_step(&"go", TutorialStepDef.Trigger.FLAG, 3, TutorialStepDef.Action.MOVE),
		_step(&"halt", TutorialStepDef.Trigger.OBJECTIVE, 0, TutorialStepDef.Action.STOP),
	]
	script.steps[1].trigger_state = MissionObjectiveDef.State.DONE
	var ai: TutorialAi = TutorialAi.create(script, 2, DetRandom.create(1, 102))
	var out: Array[Command] = []
	ai.think(PlayerView.of(world, 2), out)
	assert_array(out).is_empty()
	world.mission_flags[3] = 1
	ai.think(PlayerView.of(world, 2), out)
	assert_int(out.size()).is_equal(1)
	assert_array(Array(out[0].unit_ids)).is_equal([5, 6, 7, 8])  # Not the guards 3 and 4.
	out.clear()
	world.mission_obj_state[0] = MissionObjectiveDef.State.FAILED
	ai.think(PlayerView.of(world, 2), out)
	assert_array(out).is_empty()
	world.mission_obj_state[0] = MissionObjectiveDef.State.DONE
	ai.think(PlayerView.of(world, 2), out)
	assert_int(out.size()).is_equal(1)
	assert_int(out[0].type).is_equal(Command.Type.STOP)


func test_tutorial_ai_places_the_ready_head() -> void:
	var scenario: ScenarioDef = _scenario()
	scenario.roster = [load("res://data/units/power_plant.tres") as UnitDef]
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	var plant: int = world.type_ids.find(&"power_plant")
	var queue: int = 2 * World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = plant
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[plant] * Production.PROGRESS_PER_TICK
	var script: TutorialScriptDef = TutorialScriptDef.new()
	script.think_period = 1
	var step: TutorialStepDef = _step(&"put", TutorialStepDef.Trigger.TICK, 0, 4)
	step.action_type = &"power_plant"
	step.target_tile = Vector2i(-4, 0)
	script.steps = [step]
	var ai: TutorialAi = TutorialAi.create(script, 2, DetRandom.create(1, 102))
	var out: Array[Command] = []
	ai.think(PlayerView.of(world, 2), out)
	assert_int(out.size()).is_equal(1)
	assert_int(out[0].type).is_equal(Command.Type.PLACE)
	out[0].tick = world.tick
	Sim.step(world, out)
	var plants: int = 0
	for row: int in world.unit_count():
		plants += int(world.owner[row] == 2 and world.type_index[row] == plant)
	assert_int(plants).is_equal(1)
	out.clear()
	ai.think(PlayerView.of(world, 2), out)
	assert_array(out).is_empty()  # Fired once.


func _step(id: StringName, trigger: int, threshold: int, action: int) -> TutorialStepDef:
	var step: TutorialStepDef = TutorialStepDef.new()
	step.id = id
	step.trigger = trigger
	step.threshold = threshold
	step.action = action
	step.action_type = &"heavy_tank"
	step.target = TutorialStepDef.Target.HOME
	return step


## P706b: player 2 holds two of player 1's rifle squads in a lockup (a site of P720). The view marks
## the lockup MISSION_HOLDING to its owner only, and the opponent mends its damaged Headquarters but
## never the damaged lockup.
func test_a_building_that_holds_captives_is_never_mended() -> void:
	var scenario: ScenarioDef = _scenario()
	var lockup: BuildingDef = BuildingDef.new()
	lockup.type_id = &"test_lockup"
	lockup.cost = 500
	lockup.max_hp = 1000
	lockup.armour = World.Armour.BUILDING
	lockup.sight_range = 3000
	lockup.footprint = Vector2i(2, 2)
	lockup.carry_slots = 2
	var hold: SpawnDef = Mission.spawn(2, Mission.BARRACKS, 1, Vector2i(14, 10), &"hold")
	hold.unit = lockup
	scenario.spawns.append(hold)
	scenario.mission.groups.append(Mission.group(&"hold", 2, 0))
	scenario.mission.groups.append(Mission.group(&"crew", 1, 0))
	var site: MissionCaptiveDef = MissionCaptiveDef.new()
	site.id = &"cells"
	site.unit_type = &"rifle_squad"
	site.count = 2
	site.holding_group = &"hold"
	site.release = 0
	site.muster_tile = Vector2i(5, 5)
	site.extraction = &"home"
	site.group = &"crew"
	scenario.mission.areas = [Mission.area(&"home", Vector2i.ZERO)]
	scenario.mission.captives = [site]
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	var lockup_id: int = _holding(world)
	var hq_id: int = 9
	(
		assert_int(PlayerView.of(world, 2).own_mission(lockup_id) & PlayerView.MISSION_HOLDING)
		. is_not_equal(0)
	)
	assert_int(PlayerView.of(world, 1).own_mission(lockup_id)).is_equal(0)
	assert_int(PlayerView.of(world, 2).own_mission(hq_id)).is_equal(0)
	world.hp[world.index_of(lockup_id)] = 200
	world.hp[world.index_of(hq_id)] = world.type_max_hp[world.type_index[world.index_of(hq_id)]] / 5
	world.credits[2] = 5000
	var controllers: Array[AiController] = [Rig.opponent("fossil", "normal", 2, 5)]
	var commands: Array[Command] = []
	var batch: AiBatch = AiBatch.new()
	var mended: Array[int] = []
	for _tick: int in 120:
		AiDriver.lagged_tick(world, controllers, commands, batch)
		for command: Command in commands:
			if command.type == Command.Type.MEND:
				mended.append(command.target_id)
			command.tick = world.tick
		Sim.step(world, commands)
		commands.clear()
	assert_bool(mended.has(hq_id)).is_true()
	assert_bool(mended.has(lockup_id)).is_false()


## The id of player 2's lockup: its only `test_lockup` row.
func _holding(world: World) -> int:
	var type: int = world.type_ids.find(&"test_lockup")
	for row: int in world.unit_count():
		if world.type_index[row] == type:
			return world.unit_id[row]
	return 0
