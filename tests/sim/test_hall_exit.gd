extends GdUnitTestSuite
## Row 240 (Michael, 2026-12-16; the ADR 0033 and ADR 0060 amendments): a building type with
## `exit_front_walls` (the two infantry halls) keeps its exit to the SOUTH and EAST walls. A NORTH
## facing uses EAST and a WEST facing uses SOUTH (`Buildings.exit_facing`); the sim's spawn, the
## placement gate and the AI's exit cell all follow it. The halls step their squads out through a
## door depth of 600. A 40 x 40 grass map with a hall at the spot of each facing.

const Rig: GDScript = preload("res://tests/sim/support/production_worlds.gd")
const Ore: GDScript = preload("res://tests/sim/support/harvest_worlds.gd")
const SPOTS: Dictionary[int, Vector2i] = {
	Buildings.Facing.SOUTH: Vector2i(19, 2),
	Buildings.Facing.NORTH: Vector2i(19, 35),
	Buildings.Facing.EAST: Vector2i(2, 19),
	Buildings.Facing.WEST: Vector2i(35, 19),
}
## The side each facing's hall uses: never NORTH or WEST.
const USED: Dictionary[int, int] = {
	Buildings.Facing.SOUTH: Buildings.Facing.SOUTH,
	Buildings.Facing.NORTH: Buildings.Facing.EAST,
	Buildings.Facing.EAST: Buildings.Facing.EAST,
	Buildings.Facing.WEST: Buildings.Facing.SOUTH,
}
## Each hall and the squad it trains.
const HALLS: Dictionary[String, String] = {
	"barracks": "rifle_squad", "renew_barracks": "renew_rifle"
}
const QUEUE: int = 1 * World.TABS + World.Tab.INFANTRY
const SIDE: int = 64


func test_the_exit_side_moves_off_the_hidden_walls_only_with_the_flag() -> void:
	for facing: int in USED:
		assert_int(Buildings.exit_facing(facing, 0)).is_equal(facing)
		assert_int(Buildings.exit_facing(facing, 1)).is_equal(USED[facing])


func test_only_the_two_halls_ship_the_flag_and_both_have_a_door_depth_of_600() -> void:
	var flagged: Array[String] = []
	for path: String in DirAccess.get_files_at("res://data/units"):
		var def: BuildingDef = load("res://data/units/" + path) as BuildingDef
		if def != null and def.exit_front_walls:
			flagged.append(String(def.type_id))
			assert_int(def.door_depth_milli).is_equal(600)
			assert_int(def.door_depth_e_milli).is_equal(0)
	flagged.sort()
	assert_array(flagged).is_equal(["barracks", "renew_barracks"])


## A hall of `hall` facing `facing` (row 0) on open grass, with credits: the shipped hall and squad
## of `data/units` (the suites' `Ore.world` reads the frozen arena defs, ADR 0031).
func _world(hall: String, facing: int) -> World:
	var map: MapDef = MapDef.new()
	map.rows = PackedStringArray(Ore.grass(40, 40, []))
	map.terrain = load(Ore.TERRAIN_PATH) as TerrainSetDef
	var scenario: ScenarioDef = ScenarioDef.new()
	scenario.map = map
	scenario.player_count = 2
	scenario.rules = load("res://data/rules.tres") as RulesDef
	for id: String in [hall, HALLS[hall]]:
		scenario.roster.append(load("res://data/units/%s.tres" % id) as UnitDef)
	var world: World = World.from_scenario(scenario)
	var spot: Vector2i = SPOTS[facing]
	world.add_building(1, Ore.type_of(world, hall), spot.x, spot.y)
	world.credits[1] = 10000
	return world


## The exit side (`exit_dir`) and the milli point of hall row 0's first squad once it has stepped
## out.
func _stepped_out(world: World, squad: String) -> Array:
	Rig.step(world, [Rig.queue(world, 1, squad)])
	var type: int = Ore.type_of(world, squad)
	world.queue_progress[QUEUE] = world.type_build_ticks[type] * Production.PROGRESS_PER_TICK
	var dir: int = -1
	for _tick: int in 40:
		Rig.step(world)
		var rows: Array[int] = Rig.rows_of(world, 1, squad)
		if not rows.is_empty():
			if dir < 0:
				dir = world.exit_dir[rows[0]]
			if world.exit_left[rows[0]] == 0:
				return [dir, Vector2i(world.pos_x[rows[0]], world.pos_y[rows[0]])]
	return [dir, Vector2i(-1, -1)]


func test_both_halls_step_out_on_a_wall_the_camera_sees_at_all_four_facings() -> void:
	for hall: String in HALLS:
		for facing: int in SPOTS:
			var world: World = _world(hall, facing)
			assert_int(Buildings.facing_of(world, 0)).is_equal(facing)
			var label: String = "%s facing %d" % [hall, facing]
			var got: Array = _stepped_out(world, HALLS[hall])
			assert_int(got[0]).override_failure_message(label).is_equal(USED[facing])
			var exit: Vector2i = Vector2i(1, 2)
			var want: Vector2i = SPOTS[facing] + Buildings.turned(exit, 2, USED[facing])
			var centre: Vector2i = Vector2i(want.x * 1000 + 500, want.y * 1000 + 500)
			assert_that(got[1]).override_failure_message(label).is_equal(centre)
			# SOUTH: the row below the hall; EAST: the column right of it.
			var on_front: bool = want.y == SPOTS[facing].y + 2 or want.x == SPOTS[facing].x + 2
			assert_bool(on_front).override_failure_message(label).is_true()


## The door depth follows the exit's side, not the facing: with an east depth set, a NORTH hall
## (out on EAST) takes it and a WEST hall (out on SOUTH) does not.
func test_the_door_depth_follows_the_exit_side() -> void:
	var cases: Dictionary[int, int] = {Buildings.Facing.NORTH: 300, Buildings.Facing.WEST: 600}
	for facing: int in cases:
		var world: World = _world("barracks", facing)
		world.type_door_depth_e[world.type_index[0]] = 300
		assert_int(ProductionSpawn.door_depth(world, 0)).is_equal(cases[facing])


func test_a_type_without_the_flag_keeps_its_hidden_wall() -> void:
	var world: World = _world("barracks", Buildings.Facing.NORTH)
	world.type_exit_front[world.type_index[0]] = 0  # A type without the flag, as a factory is.
	assert_int(Buildings.exit_side(world, 0)).is_equal(Buildings.Facing.NORTH)


func test_placement_guards_the_new_exit_tile_and_frees_the_hidden_one() -> void:
	for hall: String in HALLS:
		var world: World = _world(hall, Buildings.Facing.NORTH)
		var input: PlacementInput = PlacementInput.of_world(world)
		var spot: Vector2i = SPOTS[Buildings.Facing.NORTH]
		var east: Vector2i = spot + Buildings.turned(Vector2i(1, 2), 2, Buildings.Facing.EAST)
		var north: Vector2i = spot + Buildings.turned(Vector2i(1, 2), 2, Buildings.Facing.NORTH)
		assert_bool(Placement._covers_gate(input, east.x, east.y, 1, 1)).is_true()
		assert_bool(Placement._covers_gate(input, north.x, north.y, 1, 1)).is_false()


func test_the_ai_reads_the_same_exit_cell_as_the_spawn() -> void:
	for hall: String in HALLS:
		for facing: int in SPOTS:
			var world: World = _world(hall, facing)
			var type: int = Ore.type_of(world, hall)
			var tile: Vector2i = ProductionSpawn.exit_tile(world, 0, World.MoveClass.FOOT)
			var cell: int = AiSiteMath.exit_cell(PlayerView.of(world, 1), type, SPOTS[facing])
			assert_int(cell).override_failure_message("%s %d" % [hall, facing]).is_equal(
				tile.y * 40 + tile.x
			)


## The transpose swaps SOUTH with EAST and WEST with NORTH.
func _transposed(side: int) -> int:
	var sides: Array[int] = [
		Buildings.Facing.EAST, Buildings.Facing.NORTH, Buildings.Facing.WEST, Buildings.Facing.SOUTH
	]
	return sides[side]


## On a transpose map every tile off the diagonal sends a hall's squads out on the mirror image of
## the side its transpose uses, as ADR 0055 section 8 has it for the facing itself.
func test_the_halls_exit_side_is_a_mirror_image_on_a_transpose_map() -> void:
	var checked: int = 0
	for row: int in SIDE:
		for column: int in SIDE:
			if column == row:
				continue
			var here: int = Buildings.exit_facing(_facing(column, row), 1)
			var there: int = Buildings.exit_facing(_facing(row, column), 1)
			assert_int(there).override_failure_message("(%d, %d)" % [column, row]).is_equal(
				_transposed(here)
			)
			checked += 1
	assert_int(checked).is_equal(SIDE * SIDE - SIDE)


func _facing(column: int, row: int) -> int:
	return Buildings.facing(
		SIDE, SIDE, column * 1000 + 500, row * 1000 + 500, MapRelief.SYM_TRANSPOSE
	)
