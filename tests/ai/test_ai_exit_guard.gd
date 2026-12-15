extends GdUnitTestSuite
## The exit guard (plan row 150, `AiExitGuard`, `AiDifficultyDef.exit_guard`): the AI places no
## building other than a refinery where it would cut the walk from its Headquarters' ring to the
## enemy base estimate (the mirror of that ring under the map's symmetry) from some walk to none.
## The probe of row 149 (Kestrel Flats seed 2) had a power plant fill the only two-tile exit of a
## rock-walled pocket. The rig is a 24 x 24 map of open ground with a rock wall round the first
## Headquarters' pocket and a two-tile gap in it, on a half-turn map and on a transpose one; a
## power plant in the gap closes the pocket for every ground class.

const Rig: GDScript = preload("res://tests/ai/support/opponent_rig.gd")
const AiRig: GDScript = preload("res://tests/ai/support/ai_rig.gd")
const FactionRig: GDScript = preload("res://tests/ai/support/faction_rig.gd")

const SIZE: int = 24
const HQ: int = 3
## Per symmetry: [Headquarters 1, Headquarters 2, the gap's first cell, the plant that closes the
## gap, the plant that leaves one gap cell open, a plant off the corridor].
const HALF_TURN: Array[Vector2i] = [
	Vector2i(3, 3),
	Vector2i(SIZE - 3 - HQ, SIZE - 3 - HQ),
	Vector2i(9, 5),
	Vector2i(8, 5),
	Vector2i(7, 6),
	Vector2i(0, 3),
]
const TRANSPOSE: Array[Vector2i] = [
	Vector2i(3, 12),
	Vector2i(12, 3),
	Vector2i(9, 13),
	Vector2i(8, 13),
	Vector2i(7, 12),
	Vector2i(0, 12)
]


func test_the_rig_has_a_gap_the_plant_closes() -> void:
	for symmetry: int in [MapRelief.SYM_HALF_TURN, MapRelief.SYM_TRANSPOSE]:
		var spots: Array[Vector2i] = _spots(symmetry)
		var world: World = _world(symmetry)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, 1)
		assert_int(world.map_symmetry).is_equal(symmetry)
		for at: int in [3, 4, 5]:
			assert_int(view.placement(plant, spots[at].x, spots[at].y)).is_equal(
				Placement.Reason.OK
			)
		for move_class: int in World.GROUND_CLASSES:
			assert_int(_walk(world, move_class, Vector2i(-1, -1))).is_greater(0)
			assert_int(_walk(world, move_class, spots[3])).is_equal(-1)
			assert_int(_walk(world, move_class, spots[4])).is_greater(0)
			assert_int(_walk(world, move_class, spots[5])).is_greater(0)


## The plant in the gap is refused; one that leaves a gap cell open, and one off the corridor, are
## not, and the one off the corridor floods nothing. Both symmetries; the Normal level has it on.
func test_a_full_cut_is_refused_and_a_kept_route_is_not() -> void:
	assert_int(Rig.level_of("normal").exit_guard).is_equal(1)
	assert_int(Rig.level_of("easy").exit_guard).is_equal(1)
	assert_int(Rig.level_of("hard").exit_guard).is_equal(1)
	for symmetry: int in [MapRelief.SYM_HALF_TURN, MapRelief.SYM_TRANSPOSE]:
		var spots: Array[Vector2i] = _spots(symmetry)
		var world: World = _world(symmetry)
		var plant: int = AiRig.type_of(world, "power_plant")
		var economy: AiEconomy = _ready_economy(world)
		var view: PlayerView = PlayerView.of(world, 1)
		assert_bool(economy._cuts_exit(view, plant, spots[5])).is_false()
		assert_int(economy._exit.floods).is_equal(0)
		assert_bool(economy._cuts_exit(view, plant, spots[4])).is_false()
		assert_int(economy._exit.floods).is_greater(0)
		assert_int(economy._exit.skips).is_equal(0)
		assert_bool(economy._cuts_exit(view, plant, spots[3])).is_true()
		assert_int(economy._exit.skips).is_equal(1)


## Off (`exit_guard` 0) the same plant is not refused, and it does cut the pocket off: the case
## the guard exists for. A refinery head is never refused by row 150 alone (row 210 refuses it).
func test_off_and_a_refinery_head_are_never_refused() -> void:
	for symmetry: int in [MapRelief.SYM_HALF_TURN, MapRelief.SYM_TRANSPOSE]:
		var spots: Array[Vector2i] = _spots(symmetry)
		var world: World = _world(symmetry)
		var plant: int = AiRig.type_of(world, "power_plant")
		var view: PlayerView = PlayerView.of(world, 1)
		var off: AiEconomy = _ready_economy(world, 0)
		assert_bool(off._cuts_exit(view, plant, spots[3])).is_false()
		assert_int(off._exit.floods).is_equal(0)
		assert_int(_walk(world, World.MoveClass.FOOT, spots[3])).is_equal(-1)
		var refinery: int = AiRig.type_of(world, "refinery")
		var refused: bool = _ready_economy(world)._cuts_exit(view, refinery, spots[3])
		assert_bool(refused).is_equal(_pockets() > 0)  # Row 210 guards a refinery too.


## The safety valve: once the head has been refused a whole dense set's worth of tiles, it is
## placed where it can be, so a base never stops building.
@warning_ignore("integer_division")
func test_after_a_dense_set_of_refusals_the_head_is_placed_anyway() -> void:
	var spots: Array[Vector2i] = _spots(MapRelief.SYM_HALF_TURN)
	var world: World = _world(MapRelief.SYM_HALF_TURN)
	var plant: int = AiRig.type_of(world, "power_plant")
	var economy: AiEconomy = _ready_economy(world)
	var view: PlayerView = PlayerView.of(world, 1)
	economy._exit.skips = economy._dense.size() / 2 - 1
	assert_bool(economy._cuts_exit(view, plant, spots[3])).is_true()
	assert_bool(economy._cuts_exit(view, plant, spots[3])).is_false()


## The base walk is made once per change of the own building count: checks on the same count, off
## the corridor or on it, make no base and no flood off the corridor; a new count makes it again.
func test_the_base_is_made_once_per_rows_change() -> void:
	var spots: Array[Vector2i] = _spots(MapRelief.SYM_HALF_TURN)
	var world: World = _world(MapRelief.SYM_HALF_TURN)
	var plant: int = AiRig.type_of(world, "power_plant")
	var economy: AiEconomy = _ready_economy(world)
	var view: PlayerView = PlayerView.of(world, 1)
	for _try: int in 5:
		economy._cuts_exit(view, plant, spots[5])
	assert_int(economy._exit.bases_made).is_equal(1)
	assert_int(economy._exit.floods).is_equal(0)
	economy._cuts_exit(view, plant, spots[4])
	economy._cuts_exit(view, plant, spots[3])
	assert_int(economy._exit.bases_made).is_equal(1)
	var floods: int = economy._exit.floods
	for _try: int in 3:
		economy._cuts_exit(view, plant, spots[5])
	assert_int(economy._exit.floods).is_equal(floods)
	economy._buildings += 1
	economy._cuts_exit(view, plant, spots[5])
	assert_int(economy._exit.bases_made).is_equal(2)


## Row 152: a building of another owner newly seen on the corridor makes the base again, though
## the own count and the anchor hold. A player 2 plant filling the whole gap leaves no walk, so the
## plant in the gap cuts nothing more and is not refused; a stale corridor would still refuse it.
func test_a_newly_seen_building_on_the_corridor_makes_the_base_again() -> void:
	var spots: Array[Vector2i] = _spots(MapRelief.SYM_HALF_TURN)
	var world: World = _world(MapRelief.SYM_HALF_TURN)
	var plant: int = AiRig.type_of(world, "power_plant")
	var economy: AiEconomy = _ready_economy(world)
	assert_bool(economy._cuts_exit(PlayerView.of(world, 1), plant, spots[3])).is_true()
	assert_int(economy._exit.bases_made).is_equal(1)
	economy._exit.skips = 0
	AiRig.give(world, 2, "power_plant", spots[2].x, spots[2].y)
	FogUpdate.run(world)
	var view: PlayerView = PlayerView.of(world, 1)
	assert_int(view.seen_rows.size()).is_greater(0)
	assert_bool(economy._cuts_exit(view, plant, spots[3])).is_false()
	assert_int(economy._exit.bases_made).is_equal(2)
	assert_int(economy._exit.skips).is_equal(0)
	for _try: int in 3:
		economy._cuts_exit(PlayerView.of(world, 1), plant, spots[3])
	assert_int(economy._exit.bases_made).is_equal(2)


## The mirror of the Headquarters' ring under each symmetry, and a transpose map that is not
## square (no estimate, so no refusal).
func test_the_enemy_estimate_is_the_mirror_of_the_ring() -> void:
	var ring: PackedInt32Array = PackedInt32Array([2 * 10 + 5, 3 * 10 + 7])
	assert_array(AiExitGuard.mirror(ring, 10, 10, MapRelief.SYM_HALF_TURN)).is_equal(
		PackedInt32Array([7 * 10 + 4, 6 * 10 + 2])
	)
	assert_array(AiExitGuard.mirror(ring, 10, 10, MapRelief.SYM_TRANSPOSE)).is_equal(
		PackedInt32Array([5 * 10 + 2, 7 * 10 + 3])
	)
	assert_bool(AiExitGuard.mirror(ring, 10, 8, MapRelief.SYM_TRANSPOSE).is_empty()).is_true()


func _spots(symmetry: int) -> Array[Vector2i]:
	return HALF_TURN if symmetry == MapRelief.SYM_HALF_TURN else TRANSPOSE


## The rig as a World with the map's `symmetry`, every tile explored: open ground, the pocket of
## Headquarters 1 walled with rock but for the two-tile gap (a column of rock east of it and a row
## of rock beside it, the map's edge on the other sides).
func _world(symmetry: int) -> World:
	var spots: Array[Vector2i] = _spots(symmetry)
	var scenario: ScenarioDef = FactionRig.scenario("fossil", "fossil")
	var half: bool = symmetry == MapRelief.SYM_HALF_TURN
	var lines: Array[String] = []
	for line: int in SIZE:
		var text: String = ""
		for column: int in SIZE:
			var wall: bool = false
			if half:
				wall = (column == 9 and line <= 9) or (line == 9 and column <= 9)
			else:
				wall = (column == 9 and line >= 8) or (line == 8 and column <= 9)
			if (
				wall
				and not (column == spots[2].x and (line == spots[2].y or line == spots[2].y + 1))
			):
				text += "#"
			else:
				text += "."
		lines.append(text)
	scenario.map.rows = PackedStringArray(lines)
	scenario.map.symmetry = symmetry
	var spawns: Array[SpawnDef] = []
	for player: int in [1, 2]:
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = player
		spawn.unit = load(FactionRig.UNIT_DIR + "headquarters.tres") as UnitDef
		spawn.count = 1
		spawn.origin_tile = spots[player - 1]
		spawns.append(spawn)
	scenario.spawns = spawns
	var world: World = World.from_scenario(scenario)
	AiRig.explore_all(world)
	world.credits[1] = 100000
	world.credits[2] = 100000
	Power.run(world)
	return world


## The walk over the known ground for `move_class` from the first Headquarters' ring to its mirror
## in `world`, with a plant's footprint at `plant` closed too (none when x is -1); -1 where none
## reaches.
func _walk(world: World, move_class: int, plant: Vector2i) -> int:
	var view: PlayerView = PlayerView.of(world, 1)
	var cells: int = world.map_cols * world.map_rows
	var costs: PackedByteArray = KnownGround.costs_of(view, move_class)
	if plant.x >= 0:
		for dy: int in 2:
			for dx: int in 2:
				costs[move_class * cells + (plant.y + dy) * world.map_cols + plant.x + dx] = 0
	var spots: Array[Vector2i] = _spots(world.map_symmetry)
	var home: PackedInt32Array = AiExitGuard.ring_cells(
		spots[0], Vector2i(HQ, HQ), world.map_cols, world.map_rows
	)
	var away: PackedInt32Array = AiExitGuard.mirror(
		home, world.map_cols, world.map_rows, world.map_symmetry
	)
	var ground: PackedInt32Array = KnownGround.walk_from_cells(
		costs, move_class, world.map_cols, world.map_rows, home
	)
	return AiExitGuard._reach(ground, away)


## A Normal fossil economy of player 1 whose census has run on `world`, with `exit_guard` as given
## (-1: the level's own) and the pocket guard at `_pockets()`.
func _ready_economy(world: World, guard: int = -1) -> AiEconomy:
	var level: AiDifficultyDef = Rig.level_of("normal").duplicate()
	level.exit_guard_pockets = _pockets()
	if guard >= 0:
		level.exit_guard = guard
	var economy: AiEconomy = AiEconomy.create(Rig.def_of("fossil"), level, 1)
	economy._resolve(PlayerView.of(world, 1))
	economy._take_census(PlayerView.of(world, 1))
	return economy


## The pocket guard this suite runs with: 0, row 150 alone; `test_ai_exit_guard_shipped.gd` runs
## every case again at the shipped value (row 210).
func _pockets() -> int:
	return 0

