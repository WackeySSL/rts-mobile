extends GdUnitTestSuite
## The way out (plan row 139, `AiDifficultyDef.way_out_cut_max`, `AiDockLane.centre_cell`): the AI
## places no building other than a refinery where it would cut an own refinery's dock off the map's
## centre cell, or lengthen that walk by more than `way_out_cut_max`. Row 138's probe showed why the
## ore rule (row 134) cannot see it: a corner base walls in a dock whose near field still has a
## short walk, and the long walk only comes when that field runs dry. Here a moat of water one tile
## out round a refinery keeps one gap as wide as a power plant: a plant in the gap cuts the dock off
## the centre. The rig is the fossil mirror on Kestrel Flats with the fog opened, as row 134's.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")

var _world: World = null
var _refinery: Vector2i = Vector2i(-1, -1)
var _gap_plant: Vector2i = Vector2i(-1, -1)


func before_test() -> void:
	_refinery = _place_refinery(_flats())
	_world = null
	_gap_plant = Vector2i(-1, -1)
	for side: int in 4:
		var world: World = _moated(_refinery, side)
		var plant: Vector2i = _gap_tile(side)
		var view: PlayerView = PlayerView.of(world, 1)
		if view.placement(_type(world, "power_plant"), plant.x, plant.y) != Placement.Reason.OK:
			continue
		_world = world
		_gap_plant = plant
		return


## The centre cell is the cell nearest the map's middle that the base can reach: the middle itself
## or a cell next to it on open ground, the nearest cell outside a water ring round the middle (an
## island the tankers cannot reach), and a water middle moves to a reachable neighbour.
@warning_ignore("integer_division")
func test_the_centre_is_the_nearest_cell_the_base_can_reach() -> void:
	var world: World = _flats()
	var cols: int = world.map_cols
	var mid: Vector2i = Vector2i(cols / 2, world.map_rows / 2)
	var water: int = world.terrain_ids.find(&"water")
	var open: int = _centre(world)
	assert_int(_reach(open, mid, cols)).is_less_equal(4)
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var cell: int = (mid.y + dy) * cols + mid.x + dx
			if maxi(absi(dx), absi(dy)) == 3:
				world.set_terrain(cell, water)  # The ring that makes the middle an island.
			elif world.move_cost[cell] == 0:
				world.set_terrain(cell, 0)  # Open grass inside, so the island is standable.
	var outside: int = _centre(world)
	assert_int(_reach(outside, mid, cols)).is_greater_equal(4)
	var economy: AiEconomy = _ready_economy(0, 20)
	var view: PlayerView = PlayerView.of(world, 1)
	var ground: PackedInt32Array = KnownGround.walk_from_cells(
		KnownGround.costs_of(view, _class(view)),
		_class(view),
		cols,
		world.map_rows,
		economy._home_ring(view)
	)
	assert_int(ground[outside]).is_greater_equal(0)
	assert_int(ground[mid.y * cols + mid.x]).is_equal(-1)


## A plant in the gap is refused by the way out alone (the ore rule off); the Normal level has it.
func test_a_plant_that_cuts_the_way_out_is_refused() -> void:
	assert_int(Rig.level_of("normal").way_out_cut_max).is_equal(20)
	assert_object(_world).override_failure_message("no side with a legal plant gap").is_not_null()
	var economy: AiEconomy = _ready_economy(0, 20)
	var view: PlayerView = PlayerView.of(_world, 1)
	assert_bool(economy._cuts_lane(view, _type(_world, "power_plant"), _gap_plant)).is_true()
	assert_int(economy._way_out.skips).is_equal(1)
	assert_int(economy._lane.skips).is_equal(0)


## Both rules off: the same plant is not refused; a refinery head never is.
func test_off_or_a_refinery_head_never_refuses() -> void:
	var view: PlayerView = PlayerView.of(_world, 1)
	var plant: int = _type(_world, "power_plant")
	assert_bool(_ready_economy(0, 0)._cuts_lane(view, plant, _gap_plant)).is_false()
	var refinery: int = _type(_world, "refinery")
	assert_bool(_ready_economy(0, 20)._cuts_lane(view, refinery, _gap_plant)).is_false()


## A plant away from the moat leaves the way out as it was: not refused.
func test_a_plant_far_from_the_refinery_is_placed() -> void:
	var economy: AiEconomy = _ready_economy(0, 20)
	var view: PlayerView = PlayerView.of(_world, 1)
	var plant: int = _type(_world, "power_plant")
	var far: Vector2i = Vector2i(-1, -1)
	for dy: int in range(8, 14):
		for dx: int in range(-12, 13):
			for sign: int in [1, -1]:
				var at: Vector2i = _refinery + Vector2i(dx, dy * sign)
				if far.x < 0 and view.placement(plant, at.x, at.y) == Placement.Reason.OK:
					if not _cuts_way(at):
						far = at
	assert_int(far.x).override_failure_message("no legal plant tile far away").is_greater(-1)
	assert_bool(economy._cuts_lane(view, plant, far)).is_false()


## The way out's target in `world` for player 1, as a fresh Normal economy finds it.
func _centre(world: World) -> int:
	var view: PlayerView = PlayerView.of(world, 1)
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	economy._resolve(view)
	economy._take_census(view)
	return AiDockLane.centre_cell(view, _class(view), economy._home_ring(view))


func _class(view: PlayerView) -> int:
	return view.type_move_class[view.type_index_of(&"harvester")]


@warning_ignore("integer_division")
func _reach(cell: int, mid: Vector2i, cols: int) -> int:
	return maxi(absi(cell % cols - mid.x), absi(cell / cols - mid.y))


func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


func _type(world: World, id: String) -> int:
	return AiRig.type_of(world, id)


## True when a plant at `at` would lengthen the refinery's walk to the centre by more than 20.
func _cuts_way(at: Vector2i) -> bool:
	return _walk(at) < 0 or _walk(at) > _walk(Vector2i(-1, -1)) + 20


## The walk from the centre cell to the refinery's dock in the gap world, with a plant's footprint
## at `plant` closed too (none when x is -1); -1 where none reaches.
func _walk(plant: Vector2i) -> int:
	var view: PlayerView = PlayerView.of(_world, 1)
	var move_class: int = view.type_move_class[_type(_world, "harvester")]
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	var cells: int = _world.map_cols * _world.map_rows
	if plant.x >= 0:
		for dy: int in 2:
			for dx: int in 2:
				costs[move_class * cells + (plant.y + dy) * _world.map_cols + plant.x + dx] = 0
	var start: PackedInt32Array = PackedInt32Array([_centre(_world)])
	var ground: PackedInt32Array = KnownGround.walk_from_cells(
		costs, move_class, _world.map_cols, _world.map_rows, start
	)
	return AiDockLane.dock_walk(
		view, _type(_world, "refinery"), _refinery, costs, ground, move_class
	)


## The Kestrel world with the refinery at `tile` and a moat of water one tile out round it, but
## for a gap as wide as a power plant on `side` (0 top, 1 right, 2 bottom, 3 left).
func _moated(tile: Vector2i, side: int) -> World:
	var world: World = _flats()
	var type: int = _type(world, "refinery")
	world.add_building(1, type, tile.x, tile.y)
	var size: Vector2i = Vector2i(world.type_foot_w[type], world.type_foot_h[type])
	var water: int = world.terrain_ids.find(&"water")
	var outer: Vector2i = tile - Vector2i.ONE
	var wide: Vector2i = size + Vector2i(2, 2)
	var gap: Array[Vector2i] = _gap_cells(side)
	for at: int in ProductionSpawn.ring_length(wide):
		var moat: Vector2i = ProductionSpawn.ring_tile(outer, wide, at)
		if gap.has(moat):
			continue
		if moat.x >= 0 and moat.y >= 0 and moat.x < world.map_cols and moat.y < world.map_rows:
			world.set_terrain(moat.y * world.map_cols + moat.x, water)
	return world


## The two moat cells of the gap on `side` of the 3x3 refinery (the moat is two tiles out: the
## refinery's own ring stays dry, as P697i's moat).
func _gap_cells(side: int) -> Array[Vector2i]:
	match side:
		0:
			return [_refinery + Vector2i(0, -2), _refinery + Vector2i(1, -2)]
		1:
			return [_refinery + Vector2i(4, 0), _refinery + Vector2i(4, 1)]
		2:
			return [_refinery + Vector2i(0, 4), _refinery + Vector2i(1, 4)]
	return [_refinery + Vector2i(-2, 0), _refinery + Vector2i(-2, 1)]


## The plant's top-left tile that covers the gap on `side` and reaches outward from the moat.
func _gap_tile(side: int) -> Vector2i:
	var cells: Array[Vector2i] = _gap_cells(side)
	match side:
		0:
			return cells[0] + Vector2i(0, -1)
		1:
			return cells[0]
		2:
			return cells[0]
	return cells[0] + Vector2i(-1, 0)


## A Normal fossil economy of player 1 whose census has run on the gap world, with the two rules'
## thresholds as given.
func _ready_economy(dock_cut_max: int, way_out_cut_max: int) -> AiEconomy:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate()
	level.dock_cut_max = dock_cut_max
	level.way_out_cut_max = way_out_cut_max
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), level, 1)
	economy._resolve(PlayerView.of(_world, 1))
	economy._take_census(PlayerView.of(_world, 1))
	return economy


## The top-left tile a fresh Normal fossil economy of player 1 places its first refinery on in
## `world` (its PLACE applied); (-1, -1) when none within 1200 thinks.
@warning_ignore("integer_division")
func _place_refinery(world: World) -> Vector2i:
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), Rig.level_of("normal"), 1)
	var type: int = _type(world, "refinery")
	var queue: int = World.TABS + World.Tab.STRUCTURES
	world.queue_type[queue * world.queue_slots] = type
	world.queue_count[queue] = 1
	world.queue_progress[queue] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var mind: AiMemory = AiMemory.create(Rig.def_of("fossil"))
	for _think: int in 1200:
		mind.commands_left = 99
		var out: Array[Command] = []
		economy.run(
			PlayerView.of(world, 1), mind, DetRandom.create(1, DetRandom.STREAM_AI_BASE), out
		)
		for command: Command in out:
			if command.type == Command.Type.PLACE:
				var col: int = command.target_x / 1000
				var line: int = command.target_y / 1000
				world.add_building(1, type, col, line)
				return Vector2i(col, line)
	return Vector2i(-1, -1)
