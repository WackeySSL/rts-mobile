extends GdUnitTestSuite
## The convoy (plan row P725, ADR 0056 section 8): ROUTE, the waypoints, halt and go on, and the
## LOCKED rows left out of Commands. 16 x 16 open grass: player 1 (local) with a barracks (id 1),
## the LOCKED rifles 2 and 3 in `convoy` and rifle 4 in the free group `escort`; player 2 with a
## barracks (id 5) and a light tank (id 6). Route `road` drives `convoy` through tiles (5, 1),
## (9, 1) and (13, 4); a trigger at tick 0 starts it. Checks every 3 ticks. Rows are placed by
## hand and the checks called straight (`Mission.check`), or stepped through `Sim.step`.

const Rig: GDScript = preload("res://tests/sim/mission/mission_rig.gd")
const WAYPOINTS: Array[Vector2i] = [Vector2i(5, 1), Vector2i(9, 1), Vector2i(13, 4)]
const REACH: int = 600
const HALT: int = 2000
## A `group_cell` no order writes: a check that leaves it gave no order.
const UNTOUCHED: int = -77


func _scenario(halt: int = HALT) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map_size_tiles = Vector2i(16, 16)
	scenario.rules = load(Rig.RULES) as RulesDef
	scenario.player_count = 2
	scenario.spawns = [
		Rig.spawn(1, Rig.BARRACKS, 1, Vector2i(1, 12), &""),
		Rig.spawn(1, Rig.RIFLE, 2, Vector2i(1, 1), &"convoy"),
		Rig.spawn(1, Rig.RIFLE, 1, Vector2i(1, 5), &"escort"),
		Rig.spawn(2, Rig.BARRACKS, 1, Vector2i(12, 12), &""),
		Rig.spawn(2, Rig.TANK, 1, Vector2i(14, 8), &""),
	]
	var mission: MissionRulesDef = MissionRulesDef.new()
	mission.check_period_ticks = 3
	mission.groups = [
		Rig.group(&"convoy", 1, MissionGroupDef.Flag.LOCKED), Rig.group(&"escort", 1, 0)
	]
	var road: MissionRouteDef = MissionRouteDef.new()
	road.id = &"road"
	road.group = &"convoy"
	road.tiles = WAYPOINTS.duplicate()
	road.waypoint_reach = REACH
	road.halt_reach = halt
	mission.routes = [road]
	var go: MissionTriggerDef = MissionTriggerDef.new()
	go.id = &"go"
	var drive: MissionActionDef = MissionActionDef.new()
	drive.kind = MissionActionDef.Kind.ROUTE
	drive.route = &"road"
	go.actions = [drive]
	mission.triggers = [go]
	var survive: MissionObjectiveDef = Rig.objective(&"last", MissionObjectiveDef.Kind.SURVIVE)
	survive.ticks = 9999
	mission.objectives = [survive]
	scenario.mission = mission
	return scenario


## A loaded world with the enemy tank parked far off and the route not started yet.
func _world(scenario: ScenarioDef = _scenario()) -> World:
	assert_array(MissionRules.problems(scenario)).is_empty()
	var world: World = World.from_scenario(scenario, DetRandom.create(7, DetRandom.STREAM_SIM))
	_place(world, 6, Vector2i(14500, 14500))
	return world


func _place(world: World, id: int, at: Vector2i) -> void:
	var row: int = world.index_of(id)
	world.pos_x[row] = at.x
	world.pos_y[row] = at.y


func _at(tile: Vector2i, dx: int = 0) -> Vector2i:
	return tile * 1000 + Vector2i(500 + dx, 500)


## One check at the next check tick; returns whether it gave the convoy an order.
func _check(world: World) -> bool:
	world.tick += 3 - world.tick % 3 if world.tick % 3 != 0 else 0
	for id: int in [2, 3]:
		var row: int = world.index_of(id)
		if row >= 0:
			world.group_cell[row] = UNTOUCHED
	Mission.check(world)
	world.tick += 1
	for id: int in [2, 3]:
		var row: int = world.index_of(id)
		if row >= 0 and world.group_cell[row] != UNTOUCHED:
			return true
	return false


func _index(world: World) -> int:
	return world.mission_route_index[0]


## The ROUTE action starts the route at waypoint 0 with one MOVE there; before it, -1.
func test_the_route_action_starts_the_convoy() -> void:
	var world: World = _world()
	assert_int(_index(world)).is_equal(-1)
	assert_bool(_check(world)).is_true()
	assert_int(_index(world)).is_equal(0)
	var row: int = world.index_of(2)
	assert_int(world.order[row]).is_equal(World.Order.MOVE)
	var goal: Vector2i = Vector2i(world.goal_x[row], world.goal_y[row])
	assert_int((goal - _at(WAYPOINTS[0])).length_squared()).is_less_equal(1000 * 1000)


## The waypoints come in order: the lead at a later waypoint does not skip one; within the reach
## (exactly, not one milli-tile beyond) the index steps on with one MOVE to the next; done at the
## end, with no more orders.
func test_the_waypoints_come_in_order() -> void:
	var world: World = _world()
	_check(world)
	_place(world, 2, _at(WAYPOINTS[1]))
	assert_bool(_check(world)).is_false()
	assert_int(_index(world)).is_equal(0)
	_place(world, 2, _at(WAYPOINTS[0], REACH + 1))
	assert_bool(_check(world)).is_false()
	_place(world, 2, _at(WAYPOINTS[0], REACH))
	assert_bool(_check(world)).is_true()
	assert_int(_index(world)).is_equal(1)
	_place(world, 2, _at(WAYPOINTS[1]))
	_check(world)
	_place(world, 2, _at(WAYPOINTS[2]))
	assert_bool(_check(world)).is_false()  # The last waypoint: done, nothing to drive to.
	assert_int(_index(world)).is_equal(3)
	_place(world, 6, _at(WAYPOINTS[2]))
	assert_bool(_check(world)).is_false()
	assert_int(_index(world)).is_equal(3)


## An enemy row within the halt reach of the lead stops the convoy once; it stays halted with no
## order while the enemy stays; when the enemy goes, one MOVE to the same waypoint.
func test_the_convoy_halts_and_goes_on() -> void:
	var world: World = _world()
	_check(world)
	_place(world, 2, _at(Vector2i(3, 1)))
	_place(world, 6, _at(Vector2i(4, 2)))  # Within the halt reach of (3, 1) and of (5, 1).
	assert_bool(_check(world)).is_true()
	assert_int(_index(world)).is_equal(MissionRoutes.ROUTE_HALTED)
	assert_int(world.order[world.index_of(2)]).is_equal(World.Order.IDLE)
	_place(world, 2, _at(WAYPOINTS[0]))  # At the waypoint, but halted.
	assert_bool(_check(world)).is_false()
	assert_int(_index(world)).is_equal(MissionRoutes.ROUTE_HALTED)
	_place(world, 6, _at(Vector2i(4, 2 + 3)))
	assert_bool(_check(world)).is_true()
	assert_int(_index(world)).is_equal(0)
	assert_int(world.order[world.index_of(2)]).is_equal(World.Order.MOVE)
	assert_bool(_check(world)).is_true()  # Then the waypoint it stands at.
	assert_int(_index(world)).is_equal(1)


## Orders go out on transitions only: over 60 ticks of a hold one order (the STOP), over 60 ticks
## of a walk one order per waypoint passed.
func test_orders_only_on_transitions() -> void:
	var held: World = _world()
	_check(held)
	_place(held, 2, _at(Vector2i(3, 1)))
	_place(held, 6, _at(Vector2i(3, 2)))
	var orders: int = 0
	for _check_tick: int in 20:
		orders += int(_check(held))
	assert_int(orders).is_equal(1)
	var walk: World = _world(_scenario(0))
	_check(walk)
	orders = 0
	for step: int in 20:
		var x: int = 1500 + step * 600
		_place(walk, 2, Vector2i(x, 1500))
		orders += int(_check(walk))
	assert_int(_index(walk)).is_equal(2)  # (5, 1) and (9, 1) passed; (13, 4) not reached.
	assert_int(orders).is_equal(2)


## The lead dies: the next lowest-id living member leads at the same index, with no new order until
## it steps on; with the whole group dead the route stays where it is.
func test_a_dead_lead_hands_over_and_a_dead_convoy_stays() -> void:
	var world: World = _world()
	_check(world)
	_place(world, 3, _at(Vector2i(2, 3)))
	world.hp[world.index_of(2)] = 0
	world.remove_dead()
	assert_bool(_check(world)).is_false()
	assert_int(_index(world)).is_equal(0)
	_place(world, 3, _at(WAYPOINTS[0]))
	assert_bool(_check(world)).is_true()
	assert_int(_index(world)).is_equal(1)
	world.hp[world.index_of(3)] = 0
	world.remove_dead()
	assert_bool(_check(world)).is_false()
	assert_int(_index(world)).is_equal(1)


## Every Command type with unit ids leaves the LOCKED rows out: a Command naming only them is
## dropped, one naming others too keeps the others; the recorded Command is not changed.
func test_locked_rows_are_left_out_of_every_command() -> void:
	var world: World = _world()
	var types: Array[int] = [
		Command.Type.ATTACK_MOVE,
		Command.Type.MOVE,
		Command.Type.ATTACK,
		Command.Type.STOP,
		Command.Type.LOAD,
		Command.Type.UNLOAD,
		Command.Type.HARVEST,
		Command.Type.REPAIR,
		Command.Type.LAY_MINE,
		Command.Type.STANCE,
		Command.Type.DEPLOY,
	]
	for type: int in types:
		var only: Command = _command(type, [2, 3])
		(
			assert_object(MissionRoutes.unlocked(world, only))
			. override_failure_message(str(type))
			. is_null()
		)
		var mixed: Command = _command(type, [2, 4])
		var kept: Command = MissionRoutes.unlocked(world, mixed)
		assert_array(Array(kept.unit_ids)).is_equal([4])
		assert_array([kept.type, kept.target_x, kept.target_id]).is_equal([type, 7000, 6])
		assert_array(Array(mixed.unit_ids)).is_equal([2, 4])
	var free: Command = _command(Command.Type.MOVE, [4])
	assert_object(MissionRoutes.unlocked(world, free)).is_same(free)
	var queue: Command = Command.queue(1, 0)
	assert_object(MissionRoutes.unlocked(world, queue)).is_same(queue)


## Stepped: a MOVE for the convoy alone is dropped and counted, the convoy keeps its route order;
## a MOVE for the convoy and rifle 4 moves rifle 4 only.
func test_sim_drops_a_command_for_the_convoy() -> void:
	var world: World = _world()
	Sim.step(world, [])  # Tick 0: the ROUTE.
	var dropped: int = world.dropped_commands
	var only: Command = Command.move(1, PackedInt32Array([2, 3]), 14500, 14500)
	only.tick = world.tick
	Sim.step(world, [only])
	assert_int(world.dropped_commands).is_equal(dropped + 1)
	var row: int = world.index_of(2)
	var goal: Vector2i = Vector2i(world.goal_x[row], world.goal_y[row])
	assert_int((goal - _at(WAYPOINTS[0])).length_squared()).is_less_equal(1000 * 1000)
	var mixed: Command = Command.move(1, PackedInt32Array([2, 4]), 14500, 14500)
	mixed.tick = world.tick
	Sim.step(world, [mixed])
	assert_int(world.dropped_commands).is_equal(dropped + 1)
	assert_int(world.goal_x[world.index_of(4)]).is_greater(10000)
	assert_int(world.goal_x[world.index_of(2)]).is_less(10000)


## Two stepped runs of the convoy give equal hashes every tick; the snapshot lists the living
## locked ids, ascending, and the routes.
func test_the_convoy_replays_and_is_in_the_snapshot() -> void:
	var first: World = _world()
	var second: World = _world()
	for _tick: int in 60:
		Sim.step(first, [])
		Sim.step(second, [])
		assert_int(first.state_hash()).is_equal(second.state_hash())
	assert_int(_index(first) & (MissionRoutes.ROUTE_HALTED - 1)).is_greater_equal(1)
	var snap: MatchSnapshot = MatchSnapshot.new()
	snap.capture(first, null)
	assert_array(Array(snap.mission_locked_ids)).is_equal([2, 3])
	assert_array(Array(snap.mission_route_index)).is_equal(Array(first.mission_route_index))
	assert_array(Array(snap.mission_route_tiles)).is_equal([5, 1, 9, 1, 13, 4])
	first.hp[first.index_of(2)] = 0
	snap.capture(first, null)
	assert_array(Array(snap.mission_locked_ids)).is_equal([3])


## The data rules of routes and LOCKED groups; no route, no route state.
func test_the_rules_of_routes() -> void:
	var breaks: Dictionary = {
		"group": func(s: ScenarioDef) -> void: s.mission.routes[0].group = &"none",
		"free": func(s: ScenarioDef) -> void: s.mission.groups[0].flags = 0,
		"empty": func(s: ScenarioDef) -> void: s.mission.routes[0].tiles = [],
		"long": func(s: ScenarioDef) -> void: _long(s.mission.routes[0]),
		"off": func(s: ScenarioDef) -> void: s.mission.routes[0].tiles[1] = Vector2i(16, 1),
		"reach": func(s: ScenarioDef) -> void: s.mission.routes[0].waypoint_reach = 0,
		"halt": func(s: ScenarioDef) -> void: s.mission.routes[0].halt_reach = -1,
		"action": func(s: ScenarioDef) -> void: s.mission.triggers[0].actions[0].route = &"x",
		"enemy": func(s: ScenarioDef) -> void: _enemy_locked(s),
	}
	for name: String in breaks:
		var scenario: ScenarioDef = _scenario()
		(breaks[name] as Callable).call(scenario)
		(
			assert_bool(MissionRules.problems(scenario).is_empty())
			. override_failure_message(name)
			. is_false()
		)
	var plain: ScenarioDef = _scenario()
	plain.mission.routes = []
	plain.mission.triggers = []
	var world: World = _world(plain)
	assert_int(world.mission_route_index.size()).is_equal(0)


func _long(route: MissionRouteDef) -> void:
	var tiles: Array[Vector2i] = []
	for at: int in 9:
		tiles.append(Vector2i(at, 2))
	route.tiles = tiles


func _enemy_locked(scenario: ScenarioDef) -> void:
	var group: MissionGroupDef = Rig.group(&"guards", 2, MissionGroupDef.Flag.LOCKED)
	scenario.mission.groups.append(group)
	scenario.spawns[4].group = &"guards"


func _command(type: int, ids: Array) -> Command:
	var command: Command = Command.new()
	command.type = type
	command.player_id = 1
	command.tick = 0
	command.unit_ids = PackedInt32Array(ids)
	command.target_x = 7000
	command.target_id = 6
	command.payload = PackedInt32Array([1])
	return command
