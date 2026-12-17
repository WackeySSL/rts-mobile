extends RefCounted
## Worlds and Commands for the refinery rescue suites (plan row 238, `Rescue`). Not a test suite.
## A 24 x 16 open map with the shipped rules and buildings (`production_worlds.gd`'s roster), two
## players, every cell explored. Player 1 owns a headquarters (3x3 at tile (2, 5), its STRUCTURES
## producer) and a power plant (2x2 at (2, 1), the refinery's requirement), no refinery and no
## harvester; player 2 owns a headquarters at (18, 11). A 3x3 refinery fits player 1's `SPOT`
## (6, 5). Player 1 holds `CREDITS`, below a refinery's cost. The refund rules are the shipped
## file's 50 (sale) and 75 (cancel) percent, set here (the test world's rules default to 0).

const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const Worlds: GDScript = preload("res://tests/sim/support/building_worlds.gd")
const GridWorld: GDScript = preload("res://tests/sim/support/grid_world.gd")
const SPOT: Vector2i = Vector2i(6, 5)
const CREDITS: int = 900


## The world, prepared, with the rescue seat `seat` (0 = none) and player 1 at CREDITS.
static func world(seat: int) -> World:
	var made: World = Worlds.world(GridWorld.grass(Rig.COLS, Rig.ROWS), Rig.IDS)
	made.add_building(1, Worlds.type_of(made, "headquarters"), 2, 5)
	made.add_building(1, Worlds.type_of(made, "power_plant"), 2, 1)  # The refinery's requirement.
	made.add_building(2, Worlds.type_of(made, "headquarters"), 18, 11)
	Rescue.set_seat(made, seat)
	made.prepare()
	made.credits[1] = CREDITS
	made.sell_refund_percent = 50
	made.construct_refund_percent = 75
	return made


## The refinery's type index and cost.
static func refinery(world: World) -> int:
	return Worlds.type_of(world, "refinery")


static func cost(world: World) -> int:
	return world.type_cost[refinery(world)]


## A QUEUE of a refinery for `player`.
static func queue(world: World, player: int = 1) -> Command:
	return Command.queue(player, refinery(world))


## A PLACE of the ready head at SPOT, and a PLACE with the refinery's type (a site) there.
static func place() -> Command:
	return Command.place(
		1, SPOT.x * World.MILLI_PER_TILE + 500, SPOT.y * World.MILLI_PER_TILE + 500
	)


static func place_site(world: World) -> Command:
	var at: Vector2i = SPOT * World.MILLI_PER_TILE + Vector2i(500, 500)
	return Command.place(1, at.x, at.y, refinery(world))


## QUEUEs a refinery for player 1 and runs until it is ready at the head of the queue.
static func ready(world: World) -> void:
	Rig.step(world, [queue(world)])
	var goal: int = world.type_build_ticks[refinery(world)] * Production.PROGRESS_PER_TICK
	var queue_index: int = Rig.queue_of(1, World.Tab.STRUCTURES)
	var guard: int = 0
	while world.queue_progress[queue_index] < goal and guard < 5000:
		Rig.step(world)
		guard += 1


## Player 1's refinery rows.
static func refineries(world: World) -> Array[int]:
	return Rig.rows_of(world, 1, "refinery")
