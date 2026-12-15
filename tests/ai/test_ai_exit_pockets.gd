extends GdUnitTestSuite
## The producers' exits (P1215-2, `AiExitGuard.producers`, `AiDifficultyDef.exit_guard_producers`):
## the exit guard also keeps every own barracks' and factory's exit walkable to the enemy base
## estimate and refuses a new producer whose exit has no walk there. A smoke probe found barracks
## squads born into corner pockets the base's own footprints had closed: they never left. The rig
## is a 24 x 24 half-turn map of open ground with a rock-walled 4 x 4 pocket in each seat's corner
## and a two-tile gap in its wall; the Headquarters stand near the middle, so the Headquarters'
## walk (row 150) never passes the pockets. Every check runs from both seats, on mirrored tiles,
## and must answer alike (the mirror seat).

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")

const SIZE: int = 24
const HQ: int = 3
## Seat 1's tiles (seat 2 takes their mirror, `_at`): the Headquarters, the barracks in the corner
## pocket, the plant that fills the gap, a plant beside the gap that leaves it open, a barracks
## out in the open.
const HQ_1: Vector2i = Vector2i(8, 8)
const CORNER: Vector2i = Vector2i(0, 0)
const GAP_PLANT: Vector2i = Vector2i(4, 1)
const NEAR_PLANT: Vector2i = Vector2i(6, 1)
const OPEN_BARRACKS: Vector2i = Vector2i(12, 2)
## A barracks whose footprint fills the gap (its exit on the wall's rock: its squads take the ring
## tile inside the pocket), and one just outside the gap.
const GAP_BARRACKS: Vector2i = Vector2i(3, 1)
const BY_GAP_BARRACKS: Vector2i = Vector2i(6, 1)


## The exit cell and the spawn cell the guard reads are the ones `ProductionSpawn` uses, on a
## half-turn and a transpose map, for barracks facing every side (the corners and the edges'
## middles; (22, 0) is the tie that faces WEST on a half turn and SOUTH on a transpose), with the
## exit open and closed by a plant (then the ring walk, counter-clockwise on a transpose map for an
## EAST or NORTH building).
func test_the_exit_and_spawn_cells_are_production_spawns() -> void:
	var origins: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(22, 22),
		Vector2i(0, 11),
		Vector2i(22, 11),
		Vector2i(0, 22),
		Vector2i(22, 0)
	]
	var sides: Dictionary[int, bool] = {}
	for symmetry: int in [MapRelief.SYM_HALF_TURN, MapRelief.SYM_TRANSPOSE]:
		for origin: Vector2i in origins:
			for closed: bool in [false, true]:
				var world: World = _open_world(symmetry)
				var barracks: int = AiRig.type_of(world, "barracks")
				AiRig.give(world, 1, "barracks", origin.x, origin.y)
				var row: int = AiRig.row_of(world, 1, "barracks")
				sides[Buildings.facing_of(world, row) * 2 + symmetry] = true
				var exit: Vector2i = Vector2i(
					world.type_exit_x[barracks], world.type_exit_y[barracks]
				)
				var tile: Vector2i = origin + Buildings.turned_at(world, row, exit)
				if closed:
					_close_with_plant(world, tile, origin)
				var view: PlayerView = PlayerView.of(world, 1)
				assert_int(AiSiteMath.exit_cell(view, barracks, origin)).is_equal(
					tile.y * SIZE + tile.x
				)
				var foot: int = World.MoveClass.FOOT
				var costs: PackedByteArray = KnownGround.costs_of(view, foot)
				var spawn: Vector2i = ProductionSpawn.exit_tile(world, row, foot)
				assert_int(AiSiteMath.spawn_cell(view, barracks, origin, costs, foot)).is_equal(
					spawn.y * SIZE + spawn.x
				)
				assert_bool(closed and spawn == tile).is_false()
	assert_int(sides.size()).is_greater_equal(7)
	var plain: World = _open_world(MapRelief.SYM_HALF_TURN)
	var plant: int = AiRig.type_of(plain, "power_plant")
	assert_int(AiSiteMath.exit_cell(PlayerView.of(plain, 1), plant, CORNER)).is_equal(-1)


## With a barracks in the pocket, the plant that fills the gap is refused, though the
## Headquarters' walk keeps its way; a plant beside the gap is not. With `exit_guard_producers` 0
## (row 150 alone) the gap plant passes: the case this row exists for. Both seats alike.
func test_a_plant_that_seals_a_barracks_pocket_is_refused() -> void:
	assert_int(Rig.level_of("easy").exit_guard_producers).is_equal(1)
	assert_int(Rig.level_of("normal").exit_guard_producers).is_equal(1)
	assert_int(Rig.level_of("hard").exit_guard_producers).is_equal(1)
	for seat: int in [1, 2]:
		var world: World = _world()
		var corner: Vector2i = _at(seat, CORNER, Vector2i(2, 2))
		AiRig.give(world, seat, "barracks", corner.x, corner.y)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, seat)
		var gap: Vector2i = _at(seat, GAP_PLANT, Vector2i(2, 2))
		var near: Vector2i = _at(seat, NEAR_PLANT, Vector2i(2, 2))
		var economy: AiEconomy = _ready_economy(world, seat)
		assert_bool(economy._cuts_exit(view, plant, near)).is_false()
		assert_int(economy._exit.skips).is_equal(0)
		assert_bool(economy._cuts_exit(view, plant, gap)).is_true()
		assert_int(economy._exit.skips).is_equal(1)
		var off: AiEconomy = _ready_economy(world, seat, 0)
		assert_bool(off._cuts_exit(view, plant, gap)).is_false()
		assert_bool(off._cuts_exit(view, plant, near)).is_false()


## A barracks is refused in a pocket whose gap a plant already fills (its squads would never
## leave), and allowed in the same corner while the gap is open and out in the open. A plant is
## never refused by its own exit (it makes no ground unit). Both seats alike.
func test_a_barracks_into_a_sealed_pocket_is_refused() -> void:
	for seat: int in [1, 2]:
		var world: World = _world()
		var barracks: int = AiRig.type_of(world, "barracks")
		var plant: int = AiRig.type_of(world, "power_plant")
		var corner: Vector2i = _at(seat, CORNER, Vector2i(2, 2))
		var open: Vector2i = _at(seat, OPEN_BARRACKS, Vector2i(2, 2))
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = _ready_economy(world, seat)
		assert_bool(economy._cuts_exit(view, barracks, corner)).is_false()
		assert_bool(economy._cuts_exit(view, barracks, open)).is_false()
		var gap: Vector2i = _at(seat, GAP_PLANT, Vector2i(2, 2))
		AiRig.give(world, seat, "power_plant", gap.x, gap.y)
		view = PlayerView.of(world, seat)
		economy = _ready_economy(world, seat)
		assert_bool(economy._cuts_exit(view, plant, corner)).is_false()
		assert_bool(economy._cuts_exit(view, barracks, open)).is_false()
		assert_int(economy._exit.skips).is_equal(0)
		assert_bool(economy._cuts_exit(view, barracks, corner)).is_true()
		assert_int(economy._exit.skips).is_equal(1)
		var off: AiEconomy = _ready_economy(world, seat, 0)
		assert_bool(off._cuts_exit(view, barracks, corner)).is_false()


## A barracks out in the open whose exit tile an own plant closes is allowed: a unit then takes
## another ring tile (`ProductionSpawn`), which walks. Both seats alike.
func test_a_closed_exit_with_an_open_ring_is_allowed() -> void:
	for seat: int in [1, 2]:
		var world: World = _world()
		var barracks: int = AiRig.type_of(world, "barracks")
		var open: Vector2i = _at(seat, OPEN_BARRACKS, Vector2i(2, 2))
		var exit: int = AiSiteMath.exit_cell(PlayerView.of(world, seat), barracks, open)
		var plant: Vector2i = Vector2i(exit % SIZE, exit / SIZE)
		if seat == 2:
			plant -= Vector2i(1, 1)  # The plant's far corner on the exit, as seat 1's near one.
		AiRig.give(world, seat, "power_plant", plant.x, plant.y)
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = _ready_economy(world, seat)
		assert_bool(economy._cuts_exit(view, barracks, open)).is_false()
		assert_int(economy._exit.skips).is_equal(0)


## A barracks whose own footprint fills the pocket's gap is refused: its exit tile is on the wall's
## rock, so its squads take the first open ring tile, inside the pocket, which the footprint has
## closed off (lens 1 of #1214: the base's walk alone, made before the footprint, still reached).
## One beside the gap is allowed. With `exit_guard_producers` 0 the gap barracks passes.
func test_a_barracks_that_closes_its_own_way_out_is_refused() -> void:
	for seat: int in [1, 2]:
		var world: World = _world()
		var barracks: int = AiRig.type_of(world, "barracks")
		var gap: Vector2i = _at(seat, GAP_BARRACKS, Vector2i(2, 2))
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = _ready_economy(world, seat)
		(
			assert_bool(
				economy._cuts_exit(view, barracks, _at(seat, BY_GAP_BARRACKS, Vector2i(2, 2)))
			)
			. is_false()
		)
		assert_int(economy._exit.floods).is_equal(0)
		assert_bool(economy._cuts_exit(view, barracks, gap)).is_true()
		assert_int(economy._exit.floods).is_equal(1)  # FOOT only: a barracks makes no vehicle.
		for at: int in economy._exit._classes.size():  # The footprint is opened again.
			var move_class: int = economy._exit._classes[at]
			assert_array(economy._exit._costs[at]).is_equal(KnownGround.costs_of(view, move_class))
		assert_bool(_ready_economy(world, seat, 0)._cuts_exit(view, barracks, gap)).is_false()


## Lens 2 of #1214, probe A: a barracks at (12, 2) facing SOUTH whose exit (13, 4) is rock, so its
## squads take the next ring tile clockwise, (12, 4), walled in but for the footprint itself:
## refused. Probe B: one at (16, 2) whose exit (17, 4) is open but walled in below and beside, so
## the footprint closes its only way out: refused. Both seats alike, and both pass with
## `exit_guard_producers` 0.
func test_lens_two_probes_are_refused() -> void:
	var probes: Array[Array] = [
		[
			Vector2i(12, 2),
			[
				Vector2i(13, 4),
				Vector2i(11, 3),
				Vector2i(11, 4),
				Vector2i(11, 5),
				Vector2i(12, 5),
				Vector2i(13, 5)
			]
		],
		[
			Vector2i(16, 2),
			[Vector2i(16, 4), Vector2i(18, 4), Vector2i(16, 5), Vector2i(17, 5), Vector2i(18, 5)]
		],
	]
	for probe: Array in probes:
		var rocks: Array[Vector2i] = []
		rocks.assign(probe[1])
		for seat: int in [1, 2]:
			var world: World = _world(rocks)
			var barracks: int = AiRig.type_of(world, "barracks")
			var origin: Vector2i = _at(seat, probe[0], Vector2i(2, 2))
			var view: PlayerView = PlayerView.of(world, seat)
			assert_bool(_ready_economy(world, seat)._cuts_exit(view, barracks, origin)).is_true()
			(
				assert_bool(_ready_economy(world, seat, 0)._cuts_exit(view, barracks, origin))
				. is_false()
			)


## A producer is judged by the classes it makes (lens 2 of #1214): above a band of scrub (FOOT
## walks it, vehicles do not) a vehicle factory is refused, though FOOT would walk from its exit,
## and a barracks is allowed, though no vehicle would. Both seats alike.
func test_a_producer_is_judged_by_the_classes_it_makes() -> void:
	for seat: int in [1, 2]:
		var world: World = _world([], 7)
		var view: PlayerView = PlayerView.of(world, seat)
		var economy: AiEconomy = _ready_economy(world, seat)
		assert_int(economy._exit._classes.size()).is_equal(0)  # Not made before the first check.
		var factory: int = AiRig.type_of(world, "vehicle_factory")
		var barracks: int = AiRig.type_of(world, "barracks")
		var site: Vector2i = _at(seat, OPEN_BARRACKS, Vector2i(3, 3))
		assert_bool(economy._cuts_exit(view, factory, site)).is_true()
		assert_int(economy._exit._classes.size()).is_greater(1)
		(
			assert_bool(
				economy._cuts_exit(view, barracks, _at(seat, OPEN_BARRACKS, Vector2i(2, 2)))
			)
			. is_false()
		)


## The base is made again when the producers' layout changes though the building count holds: a
## barracks moved from the corner to the open (lens 1 of #1214).
func test_a_producer_swap_that_keeps_the_count_makes_the_base_again() -> void:
	var corner: World = _world()
	AiRig.give(corner, 1, "barracks", CORNER.x, CORNER.y)
	var open: World = _world()
	AiRig.give(open, 1, "barracks", OPEN_BARRACKS.x, OPEN_BARRACKS.y)
	var plant: int = AiRig.type_of(corner, "power_plant")
	var economy: AiEconomy = _ready_economy(corner, 1)
	economy._cuts_exit(PlayerView.of(corner, 1), plant, Vector2i(20, 2))
	economy._cuts_exit(PlayerView.of(corner, 1), plant, Vector2i(20, 2))
	assert_int(economy._exit.bases_made).is_equal(1)
	economy._cuts_exit(PlayerView.of(open, 1), plant, Vector2i(20, 2))
	assert_int(economy._exit.bases_made).is_equal(2)


## The spawn cells' corridors, made in one walk per class, are the cells on some spawn cell's own
## shortest walk to the estimate (one walk per spawn cell), with the Headquarters' corridor: two
## barracks far apart, and two side by side in the corner pocket, whose corridors overlap.
func test_one_walk_marks_every_spawn_cells_corridor() -> void:
	var apart: Array[Vector2i] = [CORNER, OPEN_BARRACKS]
	var beside: Array[Vector2i] = [CORNER, CORNER + Vector2i(2, 0)]  # Both walks pass the gap.
	assert_int(_corridor_overlap(apart)).is_greater_equal(0)
	assert_int(_corridor_overlap(beside)).is_greater(0)


## Checks the guard's corridor against one walk per spawn cell for barracks at `origins` (seat 1)
## and returns how many cells lie on more than one spawn cell's corridor.
func _corridor_overlap(origins: Array[Vector2i]) -> int:
	var world: World = _world()
	for origin: Vector2i in origins:
		AiRig.give(world, 1, "barracks", origin.x, origin.y)
	var view: PlayerView = PlayerView.of(world, 1)
	var economy: AiEconomy = _ready_economy(world, 1)
	var plant: int = AiRig.type_of(world, "power_plant")
	economy._cuts_exit(view, plant, Vector2i(20, 2))
	var guard: AiExitGuard = economy._exit
	var expected: PackedByteArray = PackedByteArray()
	expected.resize(SIZE * SIZE)
	var overlap: int = 0
	for at: int in guard._classes.size():
		var move_class: int = guard._classes[at]
		var costs: PackedByteArray = guard._costs[at]
		var far: PackedInt32Array = guard._far[at]
		var near: PackedInt32Array = KnownGround.walk_from_cells(
			costs, move_class, SIZE, SIZE, guard._home
		)
		var base: int = AiExitGuard._reach(near, guard._away)
		for cell: int in SIZE * SIZE:
			if near[cell] >= 0 and far[cell] >= 0 and near[cell] + far[cell] == base:
				expected[cell] = 1
		var hits: PackedInt32Array = PackedInt32Array()
		hits.resize(SIZE * SIZE)
		var foot: bool = move_class == World.MoveClass.FOOT
		assert_int(guard._exits[at].size()).is_equal(origins.size() if foot else 0)
		for spawn: int in guard._exits[at]:
			var out: PackedInt32Array = KnownGround.walk_from(costs, move_class, SIZE, SIZE, spawn)
			for cell: int in SIZE * SIZE:
				if out[cell] >= 0 and far[cell] >= 0 and out[cell] + far[cell] == far[spawn]:
					expected[cell] = 1
					hits[cell] += 1
		for cell: int in SIZE * SIZE:
			overlap += int(hits[cell] > 1)
	assert_array(guard._corridor).is_equal(expected)
	return overlap


## The base is still made once per key: checks on the same census flood one walk per guarded exit
## and class when it is made, and a check off every corridor floods nothing.
func test_the_exit_walks_are_made_with_the_base() -> void:
	var world: World = _world()
	AiRig.give(world, 1, "barracks", CORNER.x, CORNER.y)
	var plant: int = AiRig.type_of(world, "power_plant")
	var view: PlayerView = PlayerView.of(world, 1)
	var economy: AiEconomy = _ready_economy(world, 1)
	for _try: int in 4:
		economy._cuts_exit(view, plant, Vector2i(20, 2))
	assert_int(economy._exit.bases_made).is_equal(1)
	assert_int(economy._exit.floods).is_equal(0)
	assert_int(economy._exit._exits.size()).is_greater(1)
	for at: int in economy._exit._classes.size():  # A barracks' exit is kept for FOOT only.
		var foot: bool = economy._exit._classes[at] == World.MoveClass.FOOT
		assert_int(economy._exit._exits[at].size()).is_equal(1 if foot else 0)


## `tile` for seat 1, or the origin of the footprint of `size` that mirrors it under the half turn
## for seat 2.
func _at(seat: int, tile: Vector2i, size: Vector2i) -> Vector2i:
	if seat == 1:
		return tile
	return Vector2i(SIZE - tile.x - size.x, SIZE - tile.y - size.y)


## The rig: open ground, a 4 x 4 pocket in each seat's corner walled with rock but for a two-tile
## gap (seat 1: the wall is column 4 and row 4, the gap (4, 1) and (4, 2); seat 2 its mirror), the
## Headquarters near the middle, every tile explored.
func _world(rocks: Array[Vector2i] = [], scrub_line: int = -1) -> World:
	var lines: Array[String] = []
	for line: int in SIZE:
		var text: String = ""
		for column: int in SIZE:
			var rock: bool = _wall(column, line) or _wall(SIZE - 1 - column, SIZE - 1 - line)
			rock = rock or rocks.has(Vector2i(column, line))
			rock = rock or rocks.has(Vector2i(SIZE - 1 - column, SIZE - 1 - line))
			var scrub: bool = line == scrub_line or SIZE - 1 - line == scrub_line
			text += "#" if rock else ("^" if scrub else ".")
		lines.append(text)
	var hqs: Array[Vector2i] = [HQ_1, _at(2, HQ_1, Vector2i(HQ, HQ))]
	return _world_of(lines, MapRelief.SYM_HALF_TURN, hqs)


## Open ground of `symmetry`, the Headquarters at (3, 12) and its mirror, every tile explored.
func _open_world(symmetry: int) -> World:
	var lines: Array[String] = []
	for _line: int in SIZE:
		lines.append(".".repeat(SIZE))
	var second: Vector2i = Vector2i(12, 3)
	if symmetry == MapRelief.SYM_HALF_TURN:
		second = Vector2i(SIZE - 3 - HQ, SIZE - 12 - HQ)
	return _world_of(lines, symmetry, [Vector2i(3, 12), second])


## A fossil-fossil World of map `lines` and `symmetry` with the Headquarters at `hqs`, every tile
## explored and both players rich.
func _world_of(lines: Array[String], symmetry: int, hqs: Array[Vector2i]) -> World:
	var scenario: ScenarioDef = FactionRig.scenario("fossil", "fossil")
	scenario.map.rows = PackedStringArray(lines)
	scenario.map.symmetry = symmetry
	var spawns: Array[SpawnDef] = []
	for seat: int in [1, 2]:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = seat
		spawn.unit = load(FactionRig.UNIT_DIR + "headquarters.tres") as UnitDef
		spawn.count = 1
		spawn.origin_tile = hqs[seat - 1]
		spawns.append(spawn)
	scenario.spawns = spawns
	var world: World = World.from_scenario(scenario)
	AiRig.explore_all(world)
	world.credits[1] = 100000
	world.credits[2] = 100000
	Power.run(world)
	return world


## Closes the exit `tile` of the barracks at `origin` with a player 1 plant that does not overlap
## the barracks' footprint and stays on the map.
func _close_with_plant(world: World, tile: Vector2i, origin: Vector2i) -> void:
	for shift: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]:
		var at: Vector2i = tile + shift
		var inside: bool = at.x >= 0 and at.y >= 0 and at.x + 2 <= SIZE and at.y + 2 <= SIZE
		var clear: bool = absi(at.x - origin.x) >= 2 or absi(at.y - origin.y) >= 2
		if inside and clear:
			AiRig.give(world, 1, "power_plant", at.x, at.y)
			return
	assert_bool(false).override_failure_message("no plant site closes %s" % tile).is_true()


## Seat 1's pocket wall: column 4 and row 4 up to the corner, but for the gap.
func _wall(column: int, line: int) -> bool:
	var wall: bool = (column == 4 and line <= 4) or (line == 4 and column <= 4)
	return wall and not (column == 4 and (line == 1 or line == 2))


## A Normal fossil economy of `seat` whose census has run on `world`, with
## `exit_guard_producers` as given (-1: the level's own) and the pocket guard at `_pockets()` (off
## with the producers off).
func _ready_economy(world: World, seat: int, producers: int = -1) -> AiEconomy:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate()
	level.exit_guard_pockets = _pockets() if producers != 0 else 0  # "Off" is every guard off.
	if producers >= 0:
		level.exit_guard_producers = producers
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), level, seat)
	economy._resolve(PlayerView.of(world, seat))
	economy._take_census(PlayerView.of(world, seat))
	return economy


## The pocket guard this suite runs with: 0, P1215-2 alone; `test_ai_exit_pockets_shipped.gd` runs
## every case again at the shipped value (row 210).
func _pockets() -> int:
	return 0

