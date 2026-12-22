extends GdUnitTestSuite
## MEND and REPAIR orders of a scenario (P296's performance part, ADR 0007 section 9's note of
## 2026-12-22): `OrderDef.unit` names a building type, and the order takes the player's first row
## of that type in ascending id when it fires, as a SUPERWEAPON order does. Part 3 of the
## ScenarioOrders tests (part 2, QUEUE and SUPERWEAPON, is test_scenario_orders_unit). The world
## has, in id order, two sheds (2 x 2, they serve vehicles) and a Headquarters of player 1, a
## Headquarters of player 2, then a tank and a squad of player 1 and a tank of player 2: ids 1 to 7.

const Rig: GDScript = preload("res://tests/sim/support/targeting_rig.gd")
const Worlds: GDScript = preload("res://tests/sim/support/air_worlds.gd")
const SHED_A: int = 1
const SHED_B: int = 2
const HQ: int = 3
const TANK: int = 5
const SQUAD: int = 6
const TILE: Vector2i = Vector2i(9, 9)


func test_a_mend_order_switches_the_first_building_of_its_type_on() -> void:
	var world: World = _world()
	var out: Array[Command] = _collect(world, [_order(0, 1, Command.Type.MEND, "shed")])
	assert_int(out.size()).is_equal(1)
	# No unit rows and no target point (the order's tile is not read); [1] is "on".
	assert_array(_fields(out[0])).is_equal([1, Command.Type.MEND, 0, 0, [], SHED_A, [1]])
	Worlds.step(world, out)
	assert_int(world.dropped_commands).is_equal(0)
	assert_int(world.cargo[world.index_of(SHED_A)]).is_equal(1)
	assert_int(world.cargo[world.index_of(SHED_B)]).is_equal(0)


## The order names every mobile unit of the player; the sim sends the tank, which the shed serves,
## and leaves the squad and the other player's tank alone.
func test_a_repair_order_sends_the_units_the_first_building_serves() -> void:
	var world: World = _world()
	var out: Array[Command] = _collect(world, [_order(0, 1, Command.Type.REPAIR, "shed")])
	assert_array(_fields(out[0])).is_equal(
		[1, Command.Type.REPAIR, 0, 0, [TANK, SQUAD], SHED_A, []]
	)
	Worlds.step(world, out)
	assert_int(world.dropped_commands).is_equal(0)
	assert_int(world.order[world.index_of(TANK)]).is_equal(World.Order.MOVE)
	for id: int in [SQUAD, 7]:
		assert_int(world.order[world.index_of(id)]).is_equal(World.Order.IDLE)


## A player without a building of the type (it stands with the other player, the World has no such
## type, or the order names none) gives building id 0, which the sim drops and counts.
func test_no_building_of_the_type_is_dropped_and_counted() -> void:
	for type: int in [Command.Type.MEND, Command.Type.REPAIR]:
		var world: World = _world()
		var out: Array[Command] = _collect(
			world, [_order(0, 2, type, "shed"), _order(0, 1, type, "ghost"), _order(0, 1, type, "")]
		)
		for command: Command in out:
			assert_int(command.target_id).is_equal(0)
		Worlds.step(world, out)
		assert_int(world.dropped_commands).is_equal(3)


## The first building is still a site when the order fires: it stays the pick, the sim drops the
## order, and the finished second one is not touched.
func test_an_unfinished_first_building_drops_the_order_and_the_second_is_not_tried() -> void:
	for type: int in [Command.Type.MEND, Command.Type.REPAIR]:
		var world: World = _world()
		world.build_left[world.index_of(SHED_A)] = 50
		var out: Array[Command] = _collect(world, [_order(0, 1, type, "shed")])
		assert_int(out[0].target_id).is_equal(SHED_A)
		Worlds.step(world, out)
		assert_int(world.dropped_commands).is_equal(1)
		assert_int(world.cargo[world.index_of(SHED_B)]).is_equal(0)
		assert_int(world.order[world.index_of(TANK)]).is_equal(World.Order.IDLE)


## A destroyed building leaves the rows in the REMOVE of its last tick, so an order of a later tick
## takes the second one; with both gone it is dropped.
func test_after_the_first_building_is_destroyed_the_order_takes_the_second() -> void:
	for type: int in [Command.Type.MEND, Command.Type.REPAIR]:
		var world: World = _world()
		var none: Array[Command] = []
		world.hp[world.index_of(SHED_A)] = 0
		Worlds.step(world, none)
		assert_int(world.index_of(SHED_A)).is_equal(-1)
		var out: Array[Command] = _collect(world, [_order(world.tick, 1, type, "shed")])
		assert_int(out[0].target_id).is_equal(SHED_B)
		Worlds.step(world, out)
		assert_int(world.dropped_commands).is_equal(0)
		world.hp[world.index_of(SHED_B)] = 0
		Worlds.step(world, none)
		out = _collect(world, [_order(world.tick, 1, type, "shed")])
		assert_int(out[0].target_id).is_equal(0)


## Two runs of one scenario, and the replay of the first, end on the same hash; the orders change
## it, so the runs did something.
func test_the_orders_replay_to_the_same_hash() -> void:
	var orders: Array[OrderDef] = [
		_order(2, 1, Command.Type.MEND, "hq"), _order(3, 1, Command.Type.REPAIR, "shed")
	]
	var hashes: Array[int] = []
	var replay: Replay = null
	for _run: int in 2:
		var world: World = _world()
		var loop: MatchLoop = MatchLoop.create(_scenario(orders), "", 1, world)
		_steps(loop, world)
		assert_int(world.dropped_commands).is_equal(0)
		hashes.append(world.state_hash())
		replay = loop.replay
	assert_int(hashes[1]).is_equal(hashes[0])
	var again: World = _world()
	assert_int(Replay.play(replay, again, 30)).is_equal(Replay.PLAY_MATCHED)
	assert_int(again.state_hash()).is_equal(hashes[0])
	var plain: World = _world()
	_steps(MatchLoop.create(null, "", 1, plain), plain)
	assert_int(plain.state_hash()).is_not_equal(hashes[0])


func _steps(loop: MatchLoop, world: World) -> void:
	var none: Array[Command] = []
	for _step: int in 30:
		loop.step(world, none)


func _collect(world: World, orders: Array[OrderDef]) -> Array[Command]:
	var out: Array[Command] = []
	ScenarioOrders.create(_scenario(orders)).collect(world, out)
	return out


func _scenario(orders: Array[OrderDef]) -> ScenarioDef:
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.orders = orders
	return scenario


func _order(tick: int, player: int, type: int, unit: String) -> OrderDef:
	var order: OrderDef = OrderDef.new()
	order.tick = tick
	order.player = player
	order.type = type
	order.target_tile = TILE
	if not unit.is_empty():
		order.unit = UnitDef.new()
		order.unit.type_id = StringName(unit)
	return order


func _world() -> World:
	var units: Array[UnitDef] = [
		_building("shed", Vector2i(2, 2)),
		_building("hq", Vector2i(3, 3)),
		_unit("tank", World.MoveClass.TRACKED),
		_unit("squad", World.MoveClass.FOOT)
	]
	units[0].repair_classes = 6
	units[0].repair_hp = 30
	units[0].repair_period_ticks = 15
	units[0].repair_reach_milli = 2700
	units[0].repair_slots = 2
	var world: World = Rig.world_of(units, 24, 16, true, 2)
	world.mend_hp = 10
	world.mend_period_ticks = 15
	for tile: Vector2i in [Vector2i(2, 2), Vector2i(2, 7)]:
		world.add_building(1, Worlds.type_of(world, "shed"), tile.x, tile.y)
	world.add_building(1, Worlds.type_of(world, "hq"), 7, 2)
	world.add_building(2, Worlds.type_of(world, "hq"), 20, 12)
	Worlds.add(world, 1, "tank", 9500, 7500)
	Worlds.add(world, 1, "squad", 9500, 9500)
	Worlds.add(world, 2, "tank", 21500, 3500)
	for id: int in [SHED_A, SHED_B, HQ, TANK]:
		world.hp[world.index_of(id)] -= 50
	return world


func _building(id: String, footprint: Vector2i) -> BuildingDef:
	var def: BuildingDef = BuildingDef.new()
	def.type_id = StringName(id)
	def.max_hp = 1000
	def.armour = World.Armour.BUILDING
	def.footprint = footprint
	def.sight_range = 4000
	return def


func _unit(id: String, move_class: int) -> UnitDef:
	var def: UnitDef = Rig.unit(StringName(id), 6000, 5000, 0, 0, [])
	def.move_class = move_class
	def.speed = 67
	return def


## player, type, target x and y, the ids, target_id and the payload.
func _fields(command: Command) -> Array:
	var all: Array = [command.player_id, command.type, command.target_x, command.target_y]
	all.append_array([Array(command.unit_ids), command.target_id, Array(command.payload)])
	return all
