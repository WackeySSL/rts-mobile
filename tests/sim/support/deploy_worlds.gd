extends RefCounted
## Worlds and helpers for the deploy suites (`test_deploy.gd`, `test_deploy_setup.gd`; plan row
## P854): P853's 24 x 24 grass world with the light tank as the deployer (`deploy_ticks` SETUP) and
## the Headquarters (3x3) as what it deploys to. Not a test suite.

const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const SIZE: int = 24
const ROSTER: Array[String] = [
	"headquarters",
	"power_plant",
	"defence_turret",
	"vehicle_factory",
	"refinery",
	"light_tank",
	"rifle_squad"
]
const T: int = World.MILLI_PER_TILE
const C: int = World.TILE_CENTRE
const SETUP: int = 45
## The spot of most cases: the footprint's top-left tile (4, 4), its centre (5500, 5500).
const SPOT: Vector2i = Vector2i(4, 4)


static func world(rock: Array = []) -> World:
	var world: World = Worlds.world(GridWorld.grass(SIZE, SIZE, rock), ROSTER, true)
	world.build_reach_tiles = 4
	world.building_cap = 40
	var tank: int = type_of(world, "light_tank")
	world.type_deploys_to[tank] = type_of(world, "headquarters")
	world.type_deploy_ticks[tank] = SETUP
	world.tick = 30
	return world


static func type_of(world: World, id: String) -> int:
	return Worlds.type_of(world, id)


## A unit of `owner` on the centre of tile (col, line); returns its row.
static func unit(world: World, owner: int, id: String, col: int, line: int) -> int:
	return world.index_of(world.add_unit(owner, type_of(world, id), col * T + C, line * T + C))


## A DEPLOY of `ids` for `player` to the tile (col, line), stamped for the world's tick.
static func deploy(world: World, player: int, ids: Array, col: int, line: int) -> Command:
	var command: Command = Command.deploy(player, PackedInt32Array(ids), col * T + C, line * T + C)
	command.tick = world.tick
	return command


## A tank of player 1 standing on the spot's centre in mode DEPLOYING, order IDLE: as if it had
## driven there. Returns its row.
static func arrived(world: World, col: int = SPOT.x, line: int = SPOT.y) -> int:
	var row: int = world.index_of(
		world.add_unit(1, type_of(world, "light_tank"), col * T + 3 * C, line * T + 3 * C)
	)
	world.carry_mode[row] = Deploy.DEPLOYING
	world.deploy_cell[row] = line * world.map_cols + col + 1
	world.order[row] = World.Order.IDLE
	return row


## The costs of the 3x3 at (col, line), class by class, as one flat array.
static func costs(world: World, col: int, line: int) -> Array[int]:
	var all: Array[int] = []
	for y: int in range(line, line + 3):
		for x: int in range(col, col + 3):
			all.append_array(Worlds.costs_at(world, y * world.map_cols + x))
	return all


## The DEPLOY_REFUSED records of the last tick, each as an array of its 8 ints.
static func refusals(world: World) -> Array[Array]:
	var found: Array[Array] = []
	var events: PackedInt32Array = world.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.DEPLOY_REFUSED:
			found.append(Array(events.slice(at, at + World.EVENT_STRIDE)))
	return found
