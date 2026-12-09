extends GdUnitTestSuite
## No lane cut (plan row 134, `AiDockLane`, `AiDifficultyDef.dock_cut_max`): the AI places no
## building other than a refinery where it would cut an own refinery's dock off the known own-kind
## ore, or lengthen that walk by more than `dock_cut_max`. The probe of row 134 found map_3 seed 27,
## where the Headquarters, a barracks and a power plant in the map corner closed the only way in.
## Here a moat of water one tile out round a refinery (P697i's) keeps one gap as wide as a power
## plant: a plant in the gap cuts the dock off. The rig is the fossil mirror on Kestrel Flats with
## the fog opened, as P697i's suite.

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
		var plant: Vector2i = _gap_tile(world, side)
		var view: PlayerView = PlayerView.of(world, 1)
		if view.placement(_type(world, "power_plant"), plant.x, plant.y) != Placement.Reason.OK:
			continue
		if _walk(world, Vector2i(-1, -1)) < 0:
			continue  # The gap faces no ore the walk reaches.
		_world = world
		_gap_plant = plant
		return


## The rig holds: a side whose gap the walk comes in by, a plant there is legal, and it cuts the
## dock off.
func test_the_rig_has_a_gap_a_plant_closes() -> void:
	assert_int(_refinery.x).is_greater_equal(0)
	assert_object(_world).override_failure_message("no side with a legal plant gap").is_not_null()
	assert_int(_walk(_world, Vector2i(-1, -1))).is_greater_equal(0)
	assert_int(_walk(_world, _gap_plant)).is_equal(-1)


## A plant in the gap is refused (the dock would be cut off); the Normal level has the rule on.
func test_a_plant_that_cuts_the_dock_off_is_refused() -> void:
	assert_int(Rig.level_of("normal").dock_cut_max).is_equal(20)
	var economy: AiEconomy = _ready_economy()
	var view: PlayerView = PlayerView.of(_world, 1)
	var plant: int = _type(_world, "power_plant")
	assert_bool(economy._cuts_lane(view, plant, _gap_plant)).is_true()
	assert_int(economy._lane.skips).is_equal(1)


## A plant away from the lane is not refused, and needs no walk of its own (`_lane` is 0 there).
@warning_ignore("integer_division")
func test_a_plant_off_the_lane_is_placed() -> void:
	var economy: AiEconomy = _ready_economy()
	var view: PlayerView = PlayerView.of(_world, 1)
	var plant: int = _type(_world, "power_plant")
	var far: Vector2i = _legal_plant_off_lane(economy, view)
	assert_int(far.x).override_failure_message("no legal plant tile off the lane").is_greater_equal(
		0
	)
	assert_bool(economy._cuts_lane(view, plant, far)).is_false()
	assert_int(economy._lane.skips).is_equal(0)


## The threshold is exact: a plant that lengthens the walk by `d` (it closes part of a wider way)
## passes at `cut_max` = d and is refused at d - 1.
func test_a_detour_up_to_cut_max_passes_and_one_more_is_refused() -> void:
	var world: World = _flats()
	world.add_building(1, _type(world, "refinery"), _refinery.x, _refinery.y)
	var plant: int = _type(world, "power_plant")
	var view: PlayerView = PlayerView.of(world, 1)
	var base: int = _walk(world, Vector2i(-1, -1))
	assert_int(base).is_greater_equal(0)
	var tile: Vector2i = Vector2i(-1, -1)
	var longer: int = -1
	for dy: int in range(-6, 7):
		for dx: int in range(-6, 7):
			var at: Vector2i = _refinery + Vector2i(dx, dy)
			if view.placement(plant, at.x, at.y) != Placement.Reason.OK:
				continue
			var walk: int = _walk(world, at)
			if walk > base:
				tile = at
				longer = walk
				break
		if tile.x >= 0:
			break
	assert_int(tile.x).override_failure_message("no plant tile lengthens the walk").is_greater(-1)
	var detour: int = longer - base
	var economy: AiEconomy = _ready_economy(world, detour)
	assert_bool(economy._cuts_lane(view, plant, tile)).is_false()
	economy = _ready_economy(world, detour - 1)
	assert_bool(economy._cuts_lane(view, plant, tile)).is_true()


## Off (`dock_cut_max` 0), a refinery head, and a side with no refinery yet: never refused.
func test_off_a_refinery_head_or_no_refinery_never_refuses() -> void:
	var view: PlayerView = PlayerView.of(_world, 1)
	var plant: int = _type(_world, "power_plant")
	var refinery: int = _type(_world, "refinery")
	assert_bool(_ready_economy(_world, 0)._cuts_lane(view, plant, _gap_plant)).is_false()
	assert_bool(_ready_economy()._cuts_lane(view, refinery, _gap_plant)).is_false()
	var bare: World = _flats()
	var none: AiEconomy = _economy(Rig.level_of("normal"))
	none._resolve(PlayerView.of(bare, 1))
	none._take_census(PlayerView.of(bare, 1))
	assert_int(none._refineries).is_equal(0)
	assert_bool(none._cuts_lane(PlayerView.of(bare, 1), plant, _gap_plant)).is_false()


## The safety valve: once the head has passed over a whole dense set's worth of tiles for the
## lane, it is placed where it can be, so a base never stops building.
@warning_ignore("integer_division")
func test_after_a_dense_set_of_refusals_the_head_is_placed_anyway() -> void:
	var economy: AiEconomy = _ready_economy()
	var view: PlayerView = PlayerView.of(_world, 1)
	var plant: int = _type(_world, "power_plant")
	economy._lane.skips = economy._dense.size() / 2 - 1
	assert_bool(economy._cuts_lane(view, plant, _gap_plant)).is_true()
	assert_bool(economy._cuts_lane(view, plant, _gap_plant)).is_false()


func _flats() -> World:
	var world: World = SmokeRun.world_of(1, SmokeRun.FOSSIL_MIRROR)
	AiRig.explore_all(world)
	return world


func _type(world: World, id: String) -> int:
	return AiRig.type_of(world, id)


## The Kestrel world with the refinery at `tile` and a moat of water one tile out round it, but
## for a gap as wide as a power plant on `side` (0 top, 1 right, 2 bottom, 3 left), one tile in
## from the corner.
func _moated(tile: Vector2i, side: int) -> World:
	var world: World = _flats()
	world.add_building(1, _type(world, "refinery"), tile.x, tile.y)
	var type: int = _type(world, "refinery")
	var size: Vector2i = Vector2i(world.type_foot_w[type], world.type_foot_h[type])
	var water: int = world.terrain_ids.find(&"water")
	var outer: Vector2i = tile - Vector2i.ONE
	var wide: Vector2i = size + Vector2i(2, 2)
	var gap: Array[Vector2i] = _gap_cells(tile, side)
	for at: int in ProductionSpawn.ring_length(wide):
		var moat: Vector2i = ProductionSpawn.ring_tile(outer, wide, at)
		if gap.has(moat):
			continue
		if moat.x >= 0 and moat.y >= 0 and moat.x < world.map_cols and moat.y < world.map_rows:
			world.set_terrain(moat.y * world.map_cols + moat.x, water)
	return world


## The two moat cells of the gap on `side` of the refinery at `tile` (3x3, moat one tile out).
func _gap_cells(tile: Vector2i, side: int) -> Array[Vector2i]:
	match side:
		0:
			return [tile + Vector2i(0, -2), tile + Vector2i(1, -2)]
		1:
			return [tile + Vector2i(4, 0), tile + Vector2i(4, 1)]
		2:
			return [tile + Vector2i(0, 4), tile + Vector2i(1, 4)]
	return [tile + Vector2i(-2, 0), tile + Vector2i(-2, 1)]


## The plant's top-left tile that covers the gap on `side` and reaches outward from the moat.
func _gap_tile(world: World, side: int) -> Vector2i:
	var cells: Array[Vector2i] = _gap_cells(_refinery, side)
	assert_int(world.map_cols).is_greater(0)
	match side:
		0:
			return cells[0] + Vector2i(0, -1)
		1:
			return cells[0]
		2:
			return cells[0]
	return cells[0] + Vector2i(-1, 0)


## The walk from the known ore to the refinery's dock in `world`, with a plant's footprint at
## `plant` closed too (none when x is -1); -1 where none reaches.
func _walk(world: World, plant: Vector2i) -> int:
	var view: PlayerView = PlayerView.of(world, 1)
	var harvester: int = _type(world, "harvester")
	var move_class: int = view.type_move_class[harvester]
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	var cells: int = world.map_cols * world.map_rows
	if plant.x >= 0:
		for dy: int in 2:
			for dx: int in 2:
				costs[move_class * cells + (plant.y + dy) * world.map_cols + plant.x + dx] = 0
	var ore: PackedInt32Array = PackedInt32Array()
	for cell: int in world.ore_cell:
		ore.append(cell)
	var ground: PackedInt32Array = KnownGround.walk_from_cells(
		costs, move_class, world.map_cols, world.map_rows, ore
	)
	return AiDockLane.dock_walk(
		view, _type(world, "refinery"), _refinery, costs, ground, move_class
	)


## A legal plant tile that touches no lane cell, near the refinery.
func _legal_plant_off_lane(economy: AiEconomy, view: PlayerView) -> Vector2i:
	var plant: int = _type(_world, "power_plant")
	economy._cuts_lane(view, plant, _gap_plant)  # Makes the lane.
	economy._lane.skips = 0
	for dy: int in range(-12, 13):
		for dx: int in range(-12, 13):
			var at: Vector2i = _refinery + Vector2i(dx, dy)
			if view.placement(plant, at.x, at.y) != Placement.Reason.OK:
				continue
			var clear: bool = true
			for fy: int in 2:
				for fx: int in 2:
					if economy._lane._lane[(at.y + fy) * view.map_cols + at.x + fx] != 0:
						clear = false
			if clear:
				return at
	return Vector2i(-1, -1)


func _economy(level: AiDifficultyDef) -> AiEconomy:
	return AiEconomy.create(Rig.def_of("fossil"), level, 1)


## A Normal fossil economy of player 1 whose census has run on `world` (the gap world by default),
## with `cut_max` as given (-1: the level's own).
func _ready_economy(world: World = null, cut_max: int = -1) -> AiEconomy:
	var at: World = _world if world == null else world
	var level: AiDifficultyDef = Rig.level_of("normal")
	if cut_max >= 0:
		level = level.duplicate()
		level.dock_cut_max = cut_max
	var economy: AiEconomy = _economy(level)
	economy._resolve(PlayerView.of(at, 1))
	economy._take_census(PlayerView.of(at, 1))
	return economy


## The tile a fresh Normal fossil economy of player 1 places its first refinery on in `world`.
@warning_ignore("integer_division")
func _place_refinery(world: World) -> Vector2i:
	return _place_head(world, _economy(Rig.level_of("normal")), "refinery")


## The top-left tile `economy` places a ready `id` on (its PLACE is applied, so it then stands in
## `world`); (-1, -1) when none within 1200 thinks. As P697i's suite's `_place_with`.
@warning_ignore("integer_division")
func _place_head(world: World, economy: AiEconomy, id: String) -> Vector2i:
	var type: int = _type(world, id)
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


## Row 138 probe (probe branch only): the log of a plant in the gap shows it on the lane, the walk
## before, and the cut dock after (-1); the lane cache stays untouched.
func test_the_probe_logs_a_gap_plant_on_the_lane() -> void:
	var economy: AiEconomy = _ready_economy()
	var view: PlayerView = PlayerView.of(_world, 1)
	economy._log_place(view, _type(_world, "power_plant"), _gap_plant)
	assert_int(economy.place_log.size()).is_equal(1)
	var entry: Dictionary = economy.place_log[0]
	assert_bool(entry["on_lane"]).is_true()
	assert_int((entry["walks"] as Array).size()).is_equal(1)
	assert_int(int(entry["walks_after"][0])).is_equal(-1)
	assert_int(economy._lane._walks.size()).is_equal(0)
