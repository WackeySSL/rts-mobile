extends GdUnitTestSuite
## The showcase map (plan row P691, ADR 0055): `data/maps/highland_showcase.tres`, 56 x 56,
## transpose symmetric, relief on, every feature of the landscape on one map. The suite pins the
## layout, so a change to the map is a change here too: validity, exact symmetry, the features at
## their tiles, the outline rules of P694c, reachability by ground, and an AI against AI match on
## each pairing. Fairness (the same ground, ore and distances for both seats) is
## `test_map_fairness.gd`'s.
##
## The layout, (column, row), seat 1 on the left corner of the screen and seat 2 its transpose:
##   * Raised corner: a quarter disc at (0, 0); its ramps, 4 wide, at (1, 10) and (10, 1).
##   * Central plateau about (18..35, 17..35) with a corner ramp n at its front tip, the box
##     (31, 31) to (35, 35), and the 8 wide ramps (22, 34) climbing north and (34, 22) west.
##   * A lake against the raised corner's front: its cliff drops into the water along (5, 11) to
##     (11, 5), faces the camera sees (round (7, 9) and (9, 7)).
##   * A river arm each side of the spine (|row - column| 20 to 23) with a bridge at row 30, a ford
##     at row 42 and a bridge at row 50 (their transposes at the columns), woods, a hamlet of five
##     houses beside each bank, a ridge of 2 x 5 cells at (19, 46) and (46, 19).
##   * Starts: the Headquarters at (7, 46) and (46, 7), centres (8, 47) and (47, 8); three ore
##     fields each, the third in the spine, so the contested pair is as far from one seat as the
##     other.

const Rig: GDScript = preload("res://tests/sim/support/kestrel_rig.gd")
const Measure: GDScript = preload("res://tests/sim/support/outline_measure.gd")
const SmokeRun: GDScript = preload("res://tests/smoke/smoke_run.gd")
const SmokeCount: GDScript = preload("res://tests/smoke/smoke_count.gd")

const MAP_PATH: String = "res://data/maps/highland_showcase.tres"
const STEM: String = "res://data/scenarios/skirmish_highland_showcase"
const SUFFIXES: Array[String] = ["", "_mirrored", "_fossil_mirror", "_renew_mirror"]
const OUTLINE_PATH: String = "res://data/mapgen/outline.tres"
const RULES_PATH: String = "res://data/rules.tres"
const SIDE: int = 56
const HQ_ORIGINS: Array[Vector2i] = [Vector2i(7, 46), Vector2i(46, 7)]
const HQ_WIDE: int = 3
## The ridge boxes (column, row, wide, tall) and the corner ramp's box: the ridge is the one place
## where the outline rule on square turns is not met (a two cell strip's ends are square), so every
## square turn of the raised class must lie on it.
const RIDGES: Array[Rect2i] = [Rect2i(19, 46, 2, 5), Rect2i(46, 19, 5, 2)]
const MATCH_TICKS: int = 3000
const KINDS: Array[String] = ["", "_mirrored"]


func _map() -> MapDef:
	return load(MAP_PATH) as MapDef


func _world(suffix: String = "") -> World:
	return Rig.world("%s%s.tres" % [STEM, suffix])


func test_the_map_is_valid_square_transpose_symmetric_and_has_relief() -> void:
	var map: MapDef = _map()
	assert_that(map.size_tiles()).is_equal(Vector2i(SIDE, SIDE))
	assert_int(map.symmetry).is_equal(MapRelief.SYM_TRANSPOSE)
	assert_bool(map.relief).is_true()
	assert_int(map.heights.size()).is_equal(SIDE)
	var rules: RulesDef = load(RULES_PATH) as RulesDef
	var starts: PackedInt32Array = PackedInt32Array()
	for origin: Vector2i in HQ_ORIGINS:
		for y: int in HQ_WIDE:
			for x: int in HQ_WIDE:
				starts.append((origin.y + y) * SIDE + origin.x + x)
	assert_array(map.validate(rules, starts)).is_empty()
	assert_array(Array(map.rows)).is_equal(Array(_transposed(map.rows)))
	assert_array(Array(map.heights)).is_equal(Array(_transposed(map.heights)))


func test_the_world_is_its_own_transpose_in_height_cost_and_ore() -> void:
	var world: World = _world()
	assert_int(world.map_symmetry).is_equal(MapRelief.SYM_TRANSPOSE)
	var cells: int = SIDE * SIDE
	for row: int in SIDE:
		for column: int in SIDE:
			var at: int = row * SIDE + column
			var partner: int = column * SIDE + row
			assert_int(world.height[at]).is_equal(world.height[partner])
			assert_bool(world.ore_cell.has(at) == world.ore_cell.has(partner)).is_true()
			for move_class: int in Rig.CLASSES:
				assert_int(world.move_cost[move_class * cells + at]).is_equal(
					world.move_cost[move_class * cells + partner]
				)


func test_the_four_scenarios_play_the_one_map_for_both_pairings() -> void:
	var map: MapDef = _map()
	for suffix: String in SUFFIXES:
		var scenario: ScenarioDef = load("%s%s.tres" % [STEM, suffix]) as ScenarioDef
		assert_object(scenario.map).is_same(map)
		assert_that(scenario.map_size_tiles).is_equal(Vector2i(SIDE, SIDE))
		assert_int(scenario.player_count).is_equal(2)
		assert_that(scenario.camera_start_tile).is_equal(Vector2i(8, 47))
		var world: World = _world(suffix)
		assert_int(world.map_symmetry).is_equal(MapRelief.SYM_TRANSPOSE)
		for player: int in [1, 2]:
			assert_int(Rig.building_rows(world, player).size()).is_equal(1)
			assert_int(Rig.mobile_ids(world, player).size()).is_equal(2)


## The features, each at its tile (see the header): ramps by shape and size, the lifted ground, the
## ridge, the cliff against the lake, the crossings, woods, houses and ore.
func test_every_feature_of_the_landscape_is_on_the_map() -> void:
	var map: MapDef = _map()
	var levels: PackedByteArray = MapRelief.levels(map)
	var world: World = _world()
	# A raised corner and a central plateau.
	assert_int(world.height[0]).is_equal(MapRelief.HIGH)
	assert_int(world.height[27 * SIDE + 27]).is_equal(MapRelief.HIGH)
	# Ramps: the corner n, the two 8 wide, the corner plateau's two 4 wide, and no other.
	var ramps: PackedInt32Array = MapRelief.ramps(levels, SIDE, SIDE)
	var found: Dictionary[Vector3i, Vector4i] = {}
	for at: int in ramps.size() / MapRelief.RAMP_STRIDE:
		var base: int = at * MapRelief.RAMP_STRIDE
		found[Vector3i(ramps[base], ramps[base + 1], ramps[base + 4])] = Vector4i(
			ramps[base + 2], ramps[base + 3], ramps[base + 5], ramps[base + 6]
		)
	assert_int(found.size()).is_equal(5)
	# (column, row, direction) -> (wide, tall, shape, depth).
	assert_that(found[Vector3i(31, 31, MapRelief.CORNER_NW)]).is_equal(
		Vector4i(5, 5, MapRelief.SHAPE_CORNER, 2)
	)
	assert_that(found[Vector3i(22, 34, MapRelief.DIR_N)]).is_equal(
		Vector4i(8, 2, MapRelief.SHAPE_STRAIGHT, 2)
	)
	assert_that(found[Vector3i(34, 22, MapRelief.DIR_W)]).is_equal(
		Vector4i(2, 8, MapRelief.SHAPE_STRAIGHT, 2)
	)
	assert_bool(found.has(Vector3i(1, 10, MapRelief.DIR_N))).is_true()
	assert_bool(found.has(Vector3i(10, 1, MapRelief.DIR_W))).is_true()
	# A ridge: two cells wide, every cell a cliff, both on their own.
	for ridge: Rect2i in RIDGES:
		for y: int in range(ridge.position.y, ridge.end.y):
			for x: int in range(ridge.position.x, ridge.end.x):
				assert_int(world.height[y * SIDE + x]).is_equal(MapRelief.CLIFF)
	# A cliff into the lake, on the raised corner's front: cliff cells whose front neighbour (column
	# + 1 or row + 1, the faces the camera sees) is water.
	assert_int(_front_cliffs_over_water(map, world)).is_greater_equal(7)
	assert_int(world.height[9 * SIDE + 7]).is_equal(MapRelief.CLIFF)
	assert_str(map.rows[9][8]).is_equal("~")
	assert_str(map.rows[10][7]).is_equal("~")
	# A river with its crossings: three decks each side, two bridges and a ford, none joined.
	assert_int(_groups(map, "=").size()).is_equal(4)
	assert_int(_groups(map, ":").size()).is_equal(2)
	assert_str(map.rows[31][9]).is_equal("=")  # The bridge at row 30 to 32, columns 7 to 12.
	assert_str(map.rows[9][31]).is_equal("=")  # Its transpose.
	assert_str(map.rows[43][20]).is_equal(":")  # The ford.
	# Woods and two hamlets of five houses, one each side of the axis, and six ore fields of 12.
	assert_int(_count(map, "^")).is_greater(60)
	assert_int(_count(map, "H")).is_equal(10)
	var below: int = 0
	for y: int in SIDE:
		for x: int in y:
			below += 1 if map.rows[y][x] == "H" else 0
	assert_int(below).is_equal(5)
	var fields: Array[PackedInt32Array] = Rig.ore_fields(world)
	assert_int(fields.size()).is_equal(6)
	for field: PackedInt32Array in fields:
		assert_int(field.size()).is_equal(12)
	assert_int(map.field_kinds.size()).is_equal(6)


## ADR 0055 amendment P694c (natural outlines), measured as the quality suite measures a generated
## map (`tests/sim/support/outline_measure.gd`): water and raised ground, ramp frames and crossings
## exempt. O1 to O6 hold but O3 on raised ground: its square turns are the ridge strips' ends and
## nothing else (a two cell strip cannot end in a round turn).
## B23: each bridge and its transpose partner draw the same variant (wood or stone), because the
## variant hashes the pair's canonical cell (`PropKit.bridge_pieces` with the map's symmetry), not
## each bridge's own first cell, which gave one wood and three stone here.
func test_each_bridge_and_its_mirror_draw_the_same_variant() -> void:
	var world: World = _world()
	var kit: TerrainKitDef = load("res://assets/art/terrain/kit.tres") as TerrainKitDef
	var bridge: int = world.terrain_ids.find(PropKit.BRIDGE)
	var water: int = world.terrain_ids.find(WallKit.WATER)
	var cols: int = world.map_cols
	var pieces: Dictionary[int, Array] = PropKit.bridge_pieces(
		kit, world.terrain, cols, bridge, water, world.map_symmetry
	)
	assert_int(pieces.size()).is_greater(0)
	var pairs: int = 0
	for cell: int in pieces:
		var partner: int = MapSym.partner(cell, cols, world.map_rows, world.map_symmetry)
		assert_bool(pieces.has(partner)).override_failure_message(str(cell)).is_true()
		var here: bool = String(pieces[cell][0]).ends_with("_1")
		var there: bool = String(pieces[partner][0]).ends_with("_1")
		assert_bool(there).override_failure_message("%d / %d" % [cell, partner]).is_equal(here)
		pairs += 1
	assert_int(pairs).is_equal(pieces.size())
	# Without the symmetry the old pick comes back: some pair differs (the showcase's 3 to 1).
	var plain: Dictionary[int, Array] = PropKit.bridge_pieces(
		kit, world.terrain, cols, bridge, water
	)
	var differs: bool = false
	for cell: int in plain:
		var partner: int = MapSym.partner(cell, cols, world.map_rows, world.map_symmetry)
		differs = (
			differs
			or (String(plain[cell][0]).ends_with("_1") != String(plain[partner][0]).ends_with("_1"))
		)
	assert_bool(differs).is_true()


func test_the_water_and_the_raised_ground_follow_the_outline_rules() -> void:
	var def: MapOutlineDef = load(OUTLINE_PATH) as MapOutlineDef
	var made: MapGen.Result = _result_of(_map())
	var fixed: PackedByteArray = Measure.exempt(made)
	for kind: String in ["water", "raised"]:
		var grid: PackedByteArray = Measure.class_grid(kind, made)
		assert_int(grid.count(1)).is_greater(100)
		assert_int(Measure.outside(grid, fixed, SIDE)).is_equal(0)
		assert_int(Measure.longest_run(grid, fixed, SIDE)).is_less_equal(def.run_max)
		assert_int(Measure.longest_stair(grid, fixed, SIDE)).is_less_equal(def.stair_max)
		var squares: int = 0
		var turns: int = 0
		for blob: Dictionary in Measure.blobs(grid, fixed, SIDE, def.square_leg):
			squares += blob["square"]
			turns += blob["turns"]
			if blob["cells"] < def.blob_cells:
				continue
			assert_int(blob["square"]).is_less_equal(def.square_per_blob_max)
			assert_int(blob["turns"] * 1000).is_greater_equal(def.turn_permille_min * blob["edges"])
			for mark: int in blob["marks"]:
				assert_bool(_on_a_ridge(mark)).is_false()
		if kind == "water":
			assert_int(squares * 1000).is_less_equal(def.square_permille_max * turns)
		else:
			# Every square turn of the raised class is on a ridge, none on a plateau.
			var on_ridges: int = 0
			for blob: Dictionary in Measure.blobs(grid, fixed, SIDE, def.square_leg):
				for mark: int in blob["marks"]:
					assert_bool(_on_a_ridge(mark)).is_true()
					on_ridges += 1
			assert_int(on_ridges).is_equal(squares)
			assert_int(squares).is_equal(8)


## Every start reaches every ore field, the other start and the lake's far bank by ground, for
## foot, wheeled and tracked, over the bridges, the ford and the ramps.
func test_every_start_reaches_every_ore_field_and_the_other_start_by_ground() -> void:
	for suffix: String in KINDS:
		var world: World = _world(suffix)
		var fields: Array[PackedInt32Array] = Rig.ore_fields(world)
		for move_class: int in Rig.CLASSES:
			for player: int in [1, 2]:
				var home: Vector2i = _first_tile(world, player)
				var other: Vector2i = _first_tile(world, 3 - player)
				var flow: FlowField = Rig.field(world, home, move_class)
				assert_int(_cost(flow, other)).is_less(FlowField.UNREACHED)
				for field: PackedInt32Array in fields:
					var cell: Vector2i = Vector2i(field[0] % SIDE, field[0] / SIDE)
					assert_int(_cost(flow, cell)).is_less(FlowField.UNREACHED)
				# The central plateau's top is reached over a ramp (foot and the vehicles alike).
				assert_int(_cost(flow, Vector2i(27, 27))).is_less(FlowField.UNREACHED)


## An AI against the AI on each pairing for 3000 ticks, as the smoke run plays a match: no Command
## dropped, both seats still building, and the seats' buildings stand on mirrored sides.
func test_an_ai_match_runs_on_the_cross_and_the_mirrored_scenario() -> void:
	var levels: Array[String] = ["normal", "normal"]
	for index: int in KINDS.size():
		var path: String = "%s%s.tres" % [STEM, KINDS[index]]
		var seed_of: int = index + 1
		var world: World = SmokeRun.world_of(seed_of, path)
		SmokeRun.seat_income(world, levels)
		var counter: Variant = SmokeCount.new(2)
		counter.start(world)
		SmokeRun.run(
			world,
			SmokeRun.loop_of(world, seed_of, path),
			SmokeRun.controllers_of(seed_of, path, levels),
			MATCH_TICKS,
			counter
		)
		assert_int(world.tick).is_equal(MATCH_TICKS)
		assert_int(counter.first_drop_tick).is_equal(-1)
		for player: int in [1, 2]:
			assert_int(Rig.building_rows(world, player).size()).is_greater(3)


## The ground grids of the map as a generator result, for the measure: the water (a ford and a
## bridge over water count as water, as the generator's grid keeps them), the authored levels and
## the ramp frames kept (each ramp cell and the cells within one of it).
func _result_of(map: MapDef) -> MapGen.Result:
	var made: MapGen.Result = MapGen.Result.new()
	made.cols = SIDE
	made.rows = SIDE
	made.water = PackedByteArray()
	made.water.resize(SIDE * SIDE)
	made.ground = PackedByteArray()
	made.ground.resize(SIDE * SIDE)
	made.kept = PackedByteArray()
	made.kept.resize(SIDE * SIDE)
	made.levels = MapRelief.levels(map)
	for y: int in SIDE:
		for x: int in SIDE:
			var symbol: String = map.rows[y][x]
			made.ground[y * SIDE + x] = symbol.unicode_at(0)
			made.water[y * SIDE + x] = 1 if symbol in ["~", "=", ":"] else 0
	for cell: int in SIDE * SIDE:
		if made.levels[cell] != MapRelief.RAMP:
			continue
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var x: int = cell % SIDE + dx
				var y: int = cell / SIDE + dy
				if x >= 0 and y >= 0 and x < SIDE and y < SIDE:
					made.kept[y * SIDE + x] = 1
	return made


func _on_a_ridge(cell: int) -> bool:
	for ridge: Rect2i in RIDGES:
		if ridge.grow(1).has_point(Vector2i(cell % SIDE, cell / SIDE)):
			return true
	return false


## The cliff cells that have water at column + 1 or at row + 1.
func _front_cliffs_over_water(map: MapDef, world: World) -> int:
	var total: int = 0
	for y: int in range(1, SIDE - 1):
		for x: int in range(1, SIDE - 1):
			if world.height[y * SIDE + x] != MapRelief.CLIFF:
				continue
			if map.rows[y][x + 1] == "~" or map.rows[y + 1][x] == "~":
				total += 1
	return total


func _count(map: MapDef, symbol: String) -> int:
	var total: int = 0
	for line: String in map.rows:
		total += line.count(symbol)
	return total


## The 4-connected groups of `symbol` on the map.
func _groups(map: MapDef, symbol: String) -> Array[PackedInt32Array]:
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(SIDE * SIDE)
	var out: Array[PackedInt32Array] = []
	for first: int in SIDE * SIDE:
		if seen[first] == 1 or map.rows[first / SIDE][first % SIDE] != symbol:
			continue
		var group: PackedInt32Array = PackedInt32Array([first])
		seen[first] = 1
		var at: int = 0
		while at < group.size():
			var cell: int = group[at]
			at += 1
			for step: Vector2i in Measure.EDGES:
				var x: int = cell % SIDE + step.x
				var y: int = cell / SIDE + step.y
				if x < 0 or y < 0 or x >= SIDE or y >= SIDE or seen[y * SIDE + x] == 1:
					continue
				if map.rows[y][x] == symbol:
					seen[y * SIDE + x] = 1
					group.append(y * SIDE + x)
		out.append(group)
	return out


func _transposed(lines: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for x: int in len(lines[0]):
		var column: String = ""
		for line: String in lines:
			column += line[x]
		out.append(column)
	return out


@warning_ignore("integer_division")
func _first_tile(world: World, player: int) -> Vector2i:
	var best: Vector2i = Vector2i(SIDE * 1000, SIDE * 1000)
	for row: int in world.unit_count():
		if world.owner[row] == player and world.type_speed[world.type_index[row]] > 0:
			var at: Vector2i = Vector2i(world.pos_x[row], world.pos_y[row])
			if at.x < best.x or (at.x == best.x and at.y < best.y):
				best = at
	return Vector2i(best.x / 1000, best.y / 1000)


func _cost(flow: FlowField, tile: Vector2i) -> int:
	return flow.cost[(tile.y + 1) * (SIDE + FlowField.PAD) + tile.x + 1]


## The dev route (`scenes/dev/highland_showcase.tscn`): opened without arguments, as the scene scan
## does, it does nothing; its scenario is the cross one.
func test_the_dev_route_scene_does_nothing_without_arguments_and_names_the_cross_scenario() -> void:
	var scene: Node = auto_free(
		(load("res://scenes/dev/highland_showcase.tscn") as PackedScene).instantiate()
	)
	add_child(scene)
	assert_bool(scene.is_processing()).is_false()
	assert_str(scene.SCENARIO).is_equal("%s.tres" % STEM)
