extends GdUnitTestSuite
## Items (plan row P722, ADR 0056 section 7). 16 x 16 open grass: player 1 (local) with a barracks
## at (1, 1) (id 1), rifle squads 2 and 3 in `force` at (2, 5) and (3, 5), and a light tank (id 4)
## at (2, 8); player 2 with a light tank (id 5) at (13, 13). Item `box` lies on (8, 8), centre
## (8500, 8500): found at 1500 milli, picked up at 500, carried by FOOT only, taken by player 1,
## delivered in `home` (tiles 0..1 x 14..15). A long SURVIVE keeps the match going. Rows are placed
## by hand and the rules run through `Mission.check`, or through `Sim.step` for the runs.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const SimImpls: GDScript = preload("res://tests/sim/support/sim_impls.gd")
const LYING: int = MissionItemDef.State.LYING
const CARRIED: int = MissionItemDef.State.CARRIED
const DELIVERED: int = MissionItemDef.State.DELIVERED
const FOOT: int = 1 << World.MoveClass.FOOT
const FAR: Vector2i = Vector2i(15500, 500)


func _both() -> Array[Array]:
	return SimImpls.CASES.duplicate(true)


func _item(id: StringName, cell: Vector2i) -> MissionItemDef:
	var item: MissionItemDef = MissionItemDef.new()
	item.id = id
	item.cell = cell
	item.find_reach = 1500
	item.pick_reach = 500
	item.carrier_classes = FOOT
	item.delivery = &"home"
	return item


func _scenario() -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	var rifles: SpawnDef = Rig.spawn(1, Rig.RIFLE, 2, Vector2i(2, 5), &"force")
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 1), &""),
		rifles,
		Rig.spawn(1, Rig.TANK, 1, Vector2i(2, 8), &""),
		Rig.spawn(2, Rig.TANK, 1, Vector2i(13, 13), &""),
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.areas = [Rig.area(&"home", Vector2i(0, 14), Vector2i(2, 2))]
	mission.groups = [Rig.group(&"force", 1, 0)]
	mission.items = [_item(&"box", Vector2i(8, 8))]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	mission.objectives = [survive]
	scenario.mission = mission
	return scenario


func _world(scenario: ScenarioDef = _scenario()) -> World:
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	for id: int in [2, 3, 4, 5]:
		_place(world, id, FAR)
	return world


func _place(world: World, id: int, at: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = at.x
	world.pos_y[row] = at.y


## The ITEM events of this tick, as [item, x, y, state, holder, found] each.
func _events(world: World) -> Array[Array]:
	var found: Array[Array] = []
	for at: int in range(0, world.events.size(), World.EVENT_STRIDE):
		if world.events[at] == World.Event.ITEM:
			found.append(Array(world.events.slice(at + 1, at + 7)))
	return found


func _state(world: World, item: int = 0) -> Array[int]:
	return [
		world.mission_item_state[item],
		world.mission_item_holder[item],
		world.mission_item_x[item],
		world.mission_item_y[item],
	]


func test_an_item_loads_lying_on_its_cell_unfound_or_found_by_its_takers() -> void:
	var world: World = _world()
	assert_array(_state(world)).is_equal([LYING, 0, 8500, 8500])
	assert_int(world.mission_item_found[0]).is_equal(0)
	var scenario: ScenarioDef = _scenario()
	scenario.mission.items[0].starts_found = true
	assert_int(_world(scenario).mission_item_found[0]).is_equal(2)


## Found at 1500 milli and not one beyond; an enemy finds it for itself; nobody picks up at 1500.
func test_found_at_find_reach_and_not_one_milli_beyond() -> void:
	var world: World = _world()
	_place(world, 2, Vector2i(10001, 8500))
	Mission.check(world)
	assert_int(world.mission_item_found[0]).is_equal(0)
	assert_array(_events(world)).is_empty()
	_place(world, 2, Vector2i(10000, 8500))
	_place(world, 5, Vector2i(8500, 7000))
	Mission.check(world)
	assert_int(world.mission_item_found[0]).is_equal(2 | 4)
	assert_array(_state(world)).is_equal([LYING, 0, 8500, 8500])
	assert_array(_events(world).back()).is_equal([0, 8500, 8500, LYING, 0, 6])


## The lowest id among the eligible rows picks up, even when its row was re-inserted mid-tick (an
## unloaded squad keeps its old, lower id).
func test_the_lowest_id_eligible_row_picks_it_up() -> void:
	var world: World = _world()
	world.mission_item_found[0] = 2
	_place(world, 3, Vector2i(8500, 8400))
	var row: int = world.index_of(2)
	world.hp[row] = 0
	world.remove_dead()
	world.events.clear()
	var rifle: int = world.type_index[world.index_of(3)]
	var made: int = world.insert_row(2, 1, rifle, 300, 8600, 8500)
	assert_int(made).is_equal(world.index_of(3) - 1)  # Inserted below rifle 3, mid-tick.
	Mission.check(world)
	assert_array(_state(world)).is_equal([CARRIED, 2, 8600, 8500])
	assert_array(_events(world)).is_equal([[0, 8600, 8500, CARRIED, 2, 2]])


## A holder takes no second item; another rifle takes the second one.
func test_a_holder_takes_no_second_item() -> void:
	var scenario: ScenarioDef = _scenario()
	scenario.mission.items.append(_item(&"crate", Vector2i(8, 8)))
	var world: World = _world(scenario)
	world.mission_item_found[0] = 2
	world.mission_item_found[1] = 2
	_place(world, 2, Vector2i(8500, 8500))
	Mission.check(world)
	assert_array([world.mission_item_holder[0], world.mission_item_state[1]]).is_equal([2, LYING])
	world.tick = 3
	Mission.check(world)
	assert_int(world.mission_item_state[1]).is_equal(LYING)
	_place(world, 3, Vector2i(8500, 8500))
	world.tick = 6
	Mission.check(world)
	assert_array([world.mission_item_holder[0], world.mission_item_holder[1]]).is_equal([2, 3])


## FOOT only: the tank on the item never picks it up; an enemy, the barracks or nobody found it
## leaves it lying too.
func test_only_a_found_item_and_a_taker_of_its_classes_picks_it_up() -> void:
	var world: World = _world()
	_place(world, 4, Vector2i(8500, 8500))
	_place(world, 5, Vector2i(8500, 8500))
	Mission.check(world)
	assert_int(world.mission_item_found[0]).is_equal(2 | 4)
	assert_array(_state(world)).is_equal([LYING, 0, 8500, 8500])
	var enemy: World = _world()  # Any ground class, but the enemy is no taker.
	enemy.mission_items[MissionLoad.Item.CLASSES] = MissionItemDef.GROUND_CLASSES
	enemy.mission_item_found[0] = 2  # Player 1 has found it too.
	_place(enemy, 5, Vector2i(8500, 8500))
	Mission.check(enemy)
	assert_array(_state(enemy)).is_equal([LYING, 0, 8500, 8500])
	var unfound: World = _world()
	unfound.mission_item_found[0] = 4  # Only the enemy has found it.
	unfound.mission_items[MissionLoad.Item.FIND] = 0
	_place(unfound, 2, Vector2i(8500, 8600))
	Mission.check(unfound)
	assert_array(_state(unfound)).is_equal([LYING, 0, 8500, 8500])


## Carried along at each check; dropped at the last copied spot when the holder dies, or boards a
## carrier; picked up again there.
func test_dropped_at_the_last_copied_spot_and_picked_up_again() -> void:
	for mark: int in [0, Carry.BOARDED]:
		var world: World = _world()
		world.mission_item_found[0] = 2
		_place(world, 2, Vector2i(8500, 8500))
		Mission.check(world)
		_place(world, 2, Vector2i(9500, 9000))
		world.tick = 3
		Mission.check(world)
		assert_array(_state(world)).is_equal([CARRIED, 2, 9500, 9000])
		_place(world, 2, Vector2i(9900, 9900))
		var row: int = world.index_of(2)
		world.hp[row] = 0
		world.build_left[row] = mark
		world.remove_dead()
		world.events.clear()
		world.tick = 6
		Mission.check(world)
		assert_array(_state(world)).is_equal([LYING, 0, 9500, 9000])
		assert_array(_events(world)).is_equal([[0, 9500, 9000, LYING, 0, 2]])
		_place(world, 3, Vector2i(9500, 9300))
		world.tick = 9
		Mission.check(world)
		assert_array(_state(world)).is_equal([CARRIED, 3, 9500, 9300])


## Only the holder in the area delivers it; then it leaves the map.
func test_delivered_only_by_its_holder_in_the_area() -> void:
	var world: World = _world()
	world.mission_item_found[0] = 2
	_place(world, 2, Vector2i(8500, 8500))
	_place(world, 3, Vector2i(500, 14500))
	Mission.check(world)
	assert_int(world.mission_item_state[0]).is_equal(CARRIED)
	_place(world, 2, Vector2i(1999, 15999))
	world.tick = 3
	Mission.check(world)
	assert_array(_state(world)).is_equal([DELIVERED, 0, 1999, 15999])
	assert_array(_events(world).back()).is_equal([0, 1999, 15999, DELIVERED, 0, 2])
	_place(world, 3, Vector2i(1999, 15999))
	world.tick = 6
	Mission.check(world)
	assert_array(_state(world)).is_equal([DELIVERED, 0, 1999, 15999])


## The ITEM condition on FOUND, CARRIED and DELIVERED (flags 1 to 3), and DELIVER (a PRIMARY with
## count 1) wins the mission once the item is home.
func test_the_item_condition_and_deliver() -> void:
	var scenario: ScenarioDef = _scenario()
	var triggers: Array[MissionTriggerDef] = []
	for state: int in [MissionItemDef.FOUND, CARRIED, DELIVERED]:
		var trigger: MissionTriggerDef = MissionTriggerDef.new()
		trigger.id = StringName("t%d" % state)
		trigger.condition = MissionTriggerDef.Condition.ITEM
		trigger.item = &"box"
		trigger.item_state = state
		var flag: MissionActionDef = MissionActionDef.new()
		flag.kind = MissionActionDef.Kind.SET_FLAG
		flag.index = state
		flag.value = 1
		trigger.actions = [flag]
		triggers.append(trigger)
	scenario.mission.triggers = triggers
	var deliver: MissionObjectiveDef = Rig.objective(&"bring", MissionObjectiveDef.Kind.DELIVER)
	deliver.items = [&"box"]
	deliver.count = 1
	scenario.mission.objectives = [deliver]
	var world: World = _world(scenario)
	_place(world, 5, Vector2i(8500, 8500))
	Mission.check(world)  # The enemy's find is not the local player's.
	assert_array(Array(world.mission_flags.slice(1, 4))).is_equal([0, 0, 0])
	_place(world, 5, FAR)
	_place(world, 2, Vector2i(10000, 8500))
	Mission.check(world)
	assert_array(Array(world.mission_flags.slice(1, 4))).is_equal([0, 0, 1])
	_place(world, 2, Vector2i(8500, 8500))
	world.tick = 3
	Mission.check(world)
	assert_array(Array(world.mission_flags.slice(1, 4))).is_equal([1, 0, 1])
	assert_int(world.mission_obj_progress[0]).is_equal(0)
	_place(world, 2, Vector2i(500, 14500))
	world.tick = 6
	Mission.check(world)
	assert_array(Array(world.mission_flags.slice(1, 4))).is_equal([1, 1, 1])
	assert_int(world.mission_obj_state[0]).is_equal(MissionObjectiveDef.State.DONE)
	assert_int(world.winner).is_equal(1)


func test_the_data_rules_of_an_item() -> void:
	var breaks: Dictionary = {
		"cell": func(s: ScenarioDef) -> void: s.mission.items[0].cell = Vector2i(0, 16),
		"reach": func(s: ScenarioDef) -> void: s.mission.items[0].pick_reach = -1,
		"air": func(s: ScenarioDef) -> void: s.mission.items[0].carrier_classes = 8 | FOOT,
		"none": func(s: ScenarioDef) -> void: s.mission.items[0].carrier_classes = 0,
		"takers": func(s: ScenarioDef) -> void: s.mission.items[0].takers = 2 | 4,
		"area": func(s: ScenarioDef) -> void: s.mission.items[0].delivery = &"",
		"nine": func(s: ScenarioDef) -> void: _nine(s),
		"deliver": func(s: ScenarioDef) -> void: _deliver(s, [&"box"], 2),
		"unknown": func(s: ScenarioDef) -> void: _deliver(s, [&"lid"], 1),
		"watch": func(s: ScenarioDef) -> void: _watch(s, &"lid", CARRIED),
		"lying": func(s: ScenarioDef) -> void: _watch(s, &"box", LYING),
	}
	var fine: ScenarioDef = _scenario()
	_deliver(fine, [&"box"], 1)
	_watch(fine, &"box", MissionItemDef.FOUND)
	assert_array(MissionRules.problems(fine)).is_empty()
	for name: String in breaks:
		var scenario: ScenarioDef = _scenario()
		(breaks[name] as Callable).call(scenario)
		(
			assert_bool(MissionRules.problems(scenario).is_empty())
			. override_failure_message(name)
			. is_false()
		)


func _nine(scenario: ScenarioDef) -> void:
	for at: int in 8:
		scenario.mission.items.append(_item(StringName("i%d" % at), Vector2i(at, 0)))


func _deliver(scenario: ScenarioDef, items: Array[StringName], count: int) -> void:
	var deliver: MissionObjectiveDef = Rig.objective(&"bring", MissionObjectiveDef.Kind.DELIVER)
	deliver.items = items
	deliver.count = count
	scenario.mission.objectives.append(deliver)


func _watch(scenario: ScenarioDef, item: StringName, state: int) -> void:
	var trigger: MissionTriggerDef = MissionTriggerDef.new()
	trigger.id = &"watch"
	trigger.condition = MissionTriggerDef.Condition.ITEM
	trigger.item = item
	trigger.item_state = state
	scenario.mission.triggers = [trigger]


## Rifle 2 walks to the item and home with it: the same hash under both implementations.
func test_both_implementations_carry_the_item_home_to_the_same_hash(
	impl: int, _test_parameters := _both()
) -> void:
	var hashes: Array[int] = []
	for run: int in [SimImpls.Impl.GDSCRIPT, impl]:
		var world: World = World.from_scenario(
			_scenario(), DetRandom.create(9, DetRandom.STREAM_SIM)
		)
		assert_array(SimImpls.use(world, run)).is_empty()
		_walk(world, func(commands: Array[Command]) -> void: Sim.step(world, commands))
		assert_int(world.mission_item_state[0]).is_equal(DELIVERED)
		hashes.append(world.state_hash())
	assert_int(hashes[1]).is_equal(hashes[0])


func test_a_carry_home_replays_to_the_same_hash() -> void:
	var scenario: ScenarioDef = _scenario()
	var world: World = World.from_scenario(scenario, DetRandom.create(5, DetRandom.STREAM_SIM))
	var loop: MatchLoop = MatchLoop.create(scenario, "res://items", 5, world)
	_walk(world, func(commands: Array[Command]) -> void: loop.step(world, commands))
	loop.replay.finish(world)
	assert_int(world.mission_item_state[0]).is_equal(DELIVERED)
	var fresh: World = World.from_scenario(_scenario(), DetRandom.create(5, DetRandom.STREAM_SIM))
	assert_int(Replay.play(loop.replay, fresh, world.tick)).is_equal(Replay.PLAY_MATCHED)
	assert_int(fresh.state_hash()).is_equal(loop.replay.final_hash)


## 300 ticks: rifle 2 is sent to the item at tick 0 and home at tick 150, through `step`.
func _walk(world: World, step: Callable) -> void:
	for tick: int in 300:
		var commands: Array[Command] = []
		if tick == 0:
			commands.append(Command.move(1, PackedInt32Array([2]), 8500, 8500))
		elif tick == 150:
			commands.append(Command.move(1, PackedInt32Array([2]), 1000, 15000))
		for command: Command in commands:
			command.tick = world.tick
		step.call(commands)
