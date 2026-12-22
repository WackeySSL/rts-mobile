class_name ScenarioOrders
extends RefCounted
## The orders a scenario gives itself (ScenarioDef.orders), turned into ordinary Commands (ADR 0007
## section 9): MatchLoop stamps and records them like any order, so a replay and the state hash
## see them the same way. The orders are copied into ints once, so nothing here keeps a def (ADR
## 0012 section 2) and a later change of the Resource does not reach a running match.

## One entry per order, in the order of ScenarioDef.orders. Int64, so no value is truncated.
var _ticks: PackedInt64Array = PackedInt64Array()
var _players: PackedInt64Array = PackedInt64Array()
var _types: PackedInt64Array = PackedInt64Array()
## The centre of the order's target tile, in milli-tiles.
var _target_x: PackedInt64Array = PackedInt64Array()
var _target_y: PackedInt64Array = PackedInt64Array()
## The `type_id` of the order's unit (QUEUE, SUPERWEAPON, MEND, REPAIR), &"" for none: the World's
## type table gives the index when the order fires, so no def is kept.
var _units: Array[StringName] = []


## The orders of `scenario`, copied. A null scenario, and a null entry in its orders, give none.
static func create(scenario: ScenarioDef) -> ScenarioOrders:
	var orders: ScenarioOrders = ScenarioOrders.new()
	if scenario == null:
		return orders
	for order: OrderDef in scenario.orders:
		if order == null:
			continue
		orders._ticks.append(order.tick)
		orders._players.append(order.player)
		orders._types.append(order.type)
		orders._target_x.append(order.target_tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE)
		orders._target_y.append(order.target_tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE)
		orders._units.append(order.unit.type_id if order.unit != null else &"")
	return orders


## How many orders there are.
func order_count() -> int:
	return _ticks.size()


## Appends one Command to `out` for each order whose tick is `world.tick`, in the order of the
## scenario. It holds the ids of every row of the order's player whose type has a speed above 0, in
## ascending id (row) order, and the centre of the order's target tile as its target. An order
## whose player has no such row still gives a Command, with no ids, which Sim.step drops and
## counts. `tick` and `sequence` are left as Command.new() has them: MatchLoop stamps them. A
## player with more than Command.MAX_UNITS such rows (data keeps `max_rows` within it) gives a
## Command that Sim.step drops. A QUEUE, SUPERWEAPON (plan P80) or MEND order names no unit rows,
## and MEND and REPAIR name a building, see `_command_for`. Allocates only on a tick that has an
## order.
func collect(world: World, out: Array[Command]) -> void:
	var tick: int = world.tick
	var ticks: PackedInt64Array = _ticks
	for index: int in ticks.size():
		if ticks[index] == tick:
			out.append(_command_for(world, index))


## The Command of order `index` for the rows of `world` as they are now. QUEUE and SUPERWEAPON are
## the factories' commands (`Command.queue`, `Command.superweapon`): QUEUE with the index of the
## order's unit in the World's type table (-1 when it has none, which Sim.step drops and counts) and
## no target, SUPERWEAPON at the centre of the target tile with the id of `_first_of`. So are MEND
## (`Command.mend`, always on) and REPAIR (`Command.repair`, the player's movers: the sim takes
## those the building serves), both for the building of `_first_of`; their target tile is not read.
func _command_for(world: World, index: int) -> Command:
	world.prepare()
	var player: int = _players[index]
	var type: int = _types[index]
	if type == Command.Type.QUEUE:
		return Command.queue(player, world.type_ids.find(_units[index]))
	if type == Command.Type.SUPERWEAPON:
		var building: int = _first_of(world, player, _units[index])
		return Command.superweapon(player, building, _target_x[index], _target_y[index])
	if type == Command.Type.MEND:
		return Command.mend(player, _first_of(world, player, _units[index]), true)
	if type == Command.Type.REPAIR:
		return Command.repair(
			player, _movers(world, player), _first_of(world, player, _units[index])
		)
	var command: Command = Command.new()
	command.type = type
	command.player_id = player
	command.target_x = _target_x[index]
	command.target_y = _target_y[index]
	command.unit_ids = _movers(world, player)
	return command


## The id of the first row of `player` whose type is `unit`, in ascending id; 0 when it has none, or
## the World does not know the type: Sim.step then drops the Command and counts it. The row is taken
## as it stands: an unfinished building is still the first, and the sim's own rule for the Command
## drops it (the next building of the type is not tried). A destroyed one has left the rows in the
## REMOVE of the tick it died in, so the next in id is then the first.
static func _first_of(world: World, player: int, unit: StringName) -> int:
	var unit_type: int = world.type_ids.find(unit)
	var ids: PackedInt32Array = world.unit_id
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	for row: int in ids.size():
		if owners[row] == player and types[row] == unit_type:
			return ids[row]
	return 0


## The ids of every row of `player` whose type has a speed above 0, ascending.
static func _movers(world: World, player: int) -> PackedInt32Array:
	var ids: PackedInt32Array = world.unit_id
	var owners: PackedInt32Array = world.owner
	var types: PackedInt32Array = world.type_index
	var speeds: PackedInt32Array = world.type_speed
	var movers: PackedInt32Array = PackedInt32Array()
	for row: int in ids.size():
		if owners[row] == player and speeds[types[row]] > 0:
			movers.append(ids[row])
	return movers
