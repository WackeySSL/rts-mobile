extends GdUnitTestSuite
## A refinery whose dock tile a harvester cannot enter (plan row P697e): RETURN aims at the first
## passable tile of the footprint's ring walked from the dock (`ProductionSpawn.tile_from`, the walk
## the free harvester's spawn takes), and UNLOAD starts within `dock_reach_milli` of that tile, so
## the load is paid. An open dock is aimed at as before and walks nothing. On the generated maps a
## corner base's dock faced water, scrub or one of its own buildings, and its tanker stalled beside
## it with a full load for the rest of the match.
##
## The map is 20 x 22 grass. The refinery (player 1, id 1) has the tiles 2..4 x 2..4 and faces south
## (ADR 0033): its dock tile is (3, 5). The ring walks clockwise on the screen, so from (3, 5) along
## the bottom row it comes to (2, 5), then the corner (1, 5).

const Worlds: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")

const RETURN: int = World.HarvestMode.RETURN
const UNLOAD: int = World.HarvestMode.UNLOAD
const FULL: int = 500
const START: int = 2000  ## The rules' start credits.


func _rows(water: Array[Vector2i]) -> Array[String]:
	var rows: Array[String] = Worlds.grass(20, 22)
	for tile: Vector2i in water:
		rows[tile.y] = rows[tile.y].left(tile.x) + "~" + rows[tile.y].substr(tile.x + 1)
	return rows


func _point(tile: Vector2i) -> Vector2i:
	return tile * World.MILLI_PER_TILE + Vector2i(World.TILE_CENTRE, World.TILE_CENTRE)


func _goal(world: World, id: int) -> Vector2i:
	var row: int = world.index_of(id)
	return Vector2i(world.goal_x[row], world.goal_y[row])


## Steps until player 1's credits pass the start, at most `limit` ticks; the ticks taken.
func _until_paid(world: World, limit: int = 1500) -> int:
	var ticks: int = 0
	while world.credits[1] <= START and ticks < limit:
		Worlds.step(world)
		ticks += 1
	return ticks


func test_an_open_dock_is_aimed_at_and_walks_no_ring() -> void:
	var world: World = Worlds.world(_rows([]))
	Worlds.add_refinery(world, 1, 2, 2)
	var id: int = Worlds.add_harvester(world, 1, 3500, 12500, RETURN, -1, 1, FULL)
	var scanned: int = world.stats[World.Stat.EXIT_SCANNED]
	Worlds.step(world)
	assert_that(_goal(world, id)).is_equal(_point(Vector2i(3, 5)))
	assert_int(world.stats[World.Stat.EXIT_SCANNED]).is_equal(scanned)


func test_a_dock_on_water_falls_back_to_the_next_ring_tile_and_the_load_is_paid() -> void:
	var world: World = Worlds.world(_rows([Vector2i(3, 5)]))
	Worlds.add_refinery(world, 1, 2, 2)
	var id: int = Worlds.add_harvester(world, 1, 3500, 12500, RETURN, -1, 1, FULL)
	Worlds.step(world)
	assert_that(_goal(world, id)).is_equal(_point(Vector2i(2, 5)))
	assert_int(_until_paid(world)).is_less(1500)
	Worlds.step(world, 200)
	assert_int(world.credits[1]).is_equal(START + FULL)
	assert_int(Worlds.cargo_of(world, id)).is_equal(0)


## The two other ways to the dock read the same point: a full load in SEEK (`_go_home`) and a
## harvester with no refinery yet, which takes the nearest on its turn (`_choose`).
func test_a_full_load_and_a_new_refinery_choice_aim_at_the_ring_tile_too() -> void:
	var world: World = Worlds.world(_rows([Vector2i(3, 5)]))
	Worlds.add_refinery(world, 1, 2, 2)
	var full: int = Worlds.add_harvester(world, 1, 3500, 12500, World.HarvestMode.SEEK, -1, 1, FULL)
	var homeless: int = Worlds.add_harvester(world, 1, 5500, 12500, RETURN, -1, 0, FULL)
	Worlds.step(world)
	assert_that(_goal(world, full)).is_equal(_point(Vector2i(2, 5)))
	Worlds.step(world, Worlds.turn(world, world.tick, homeless, world.harvest_retry_ticks) + 1)
	assert_int(world.home[world.index_of(homeless)]).is_equal(1)
	assert_that(_goal(world, homeless)).is_equal(_point(Vector2i(2, 5)))


## The corner of the ring touches the footprint only at a corner: the harvester must still come
## within `dock_reach_milli` of the point RETURN measures, which is that same corner tile.
func test_a_corner_ring_tile_is_reached_and_unloads() -> void:
	var world: World = Worlds.world(_rows([Vector2i(3, 5), Vector2i(2, 5)]))
	Worlds.add_refinery(world, 1, 2, 2)
	var id: int = Worlds.add_harvester(world, 1, 1500, 12500, RETURN, -1, 1, FULL)
	Worlds.step(world)
	assert_that(_goal(world, id)).is_equal(_point(Vector2i(1, 5)))
	var ticks: int = 0
	while Worlds.mode_of(world, id) == RETURN and ticks < 1500:
		Worlds.step(world)
		ticks += 1
	assert_int(Worlds.mode_of(world, id)).is_equal(UNLOAD)
	var row: int = world.index_of(id)
	var dx: int = world.pos_x[row] - _point(Vector2i(1, 5)).x
	var dy: int = world.pos_y[row] - _point(Vector2i(1, 5)).y
	assert_int(dx * dx + dy * dy).is_less_equal(world.dock_reach_milli * world.dock_reach_milli)
	_until_paid(world)
	Worlds.step(world, 200)
	assert_int(world.credits[1]).is_equal(START + FULL)


## Placement keeps a new building off an old dock (ADR 0060 section 5), but a refinery placed with
## its dock on an older building's footprint had no way in.
func test_a_dock_under_another_building_falls_back_to_the_ring() -> void:
	var world: World = Worlds.world(_rows([]))
	Worlds.add_refinery(world, 1, 2, 2)
	world.add_building(1, Worlds.type_of(world, "power_plant"), 3, 5)  # Covers (3, 5).
	var id: int = Worlds.add_harvester(world, 1, 1500, 12500, RETURN, -1, 1, FULL)
	Worlds.step(world)
	assert_that(_goal(world, id)).is_equal(_point(Vector2i(2, 5)))
	_until_paid(world)
	Worlds.step(world, 200)
	assert_int(world.credits[1]).is_equal(START + FULL)


## No passable ring tile: the dock itself is kept, as before the fallback.
func test_a_refinery_ringed_by_water_keeps_its_dock() -> void:
	var water: Array[Vector2i] = []
	for at: int in ProductionSpawn.ring_length(Vector2i(3, 3)):
		water.append(ProductionSpawn.ring_tile(Vector2i(2, 2), Vector2i(3, 3), at))
	var world: World = Worlds.world(_rows(water))
	Worlds.add_refinery(world, 1, 2, 2)
	var id: int = Worlds.add_harvester(world, 1, 3500, 12500, RETURN, -1, 1, FULL)
	Worlds.step(world)
	assert_that(_goal(world, id)).is_equal(_point(Vector2i(3, 5)))


## On a transpose map the partner refinery faces east and walks its ring the other way round
## (`Buildings.walks_back`), so with the mirrored water the two harvesters aim at mirrored tiles.
## The refineries stand off the diagonal: player 1's at 6..8 x 2..4 (south, dock (7, 5)), player
## 2's at 2..4 x 6..8 (east, dock (5, 7)).
func test_on_a_transpose_map_the_two_seats_fall_back_to_mirrored_tiles() -> void:
	var rows: Array[String] = []
	for _line: int in 24:
		rows.append(".".repeat(24))
	for tile: Vector2i in [Vector2i(7, 5), Vector2i(5, 7)]:
		rows[tile.y] = rows[tile.y].left(tile.x) + "~" + rows[tile.y].substr(tile.x + 1)
	var world: World = Worlds.world(rows)
	world.map_symmetry = MapRelief.SYM_TRANSPOSE
	Worlds.add_refinery(world, 1, 6, 2)
	Worlds.add_refinery(world, 2, 2, 6)
	var first: int = Worlds.add_harvester(world, 1, 7500, 14500, RETURN, -1, 1, FULL)
	var second: int = Worlds.add_harvester(world, 2, 14500, 7500, RETURN, -1, 2, FULL)
	Worlds.step(world)
	var mine: Vector2i = _goal(world, first)
	var theirs: Vector2i = _goal(world, second)
	assert_that(mine).is_equal(_point(Vector2i(6, 5)))
	assert_that(theirs).is_equal(Vector2i(mine.y, mine.x))
