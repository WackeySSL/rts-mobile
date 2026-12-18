extends GdUnitTestSuite
## MapCheck.run is idempotent (B13): a second run on a checked result changes nothing. What the
## pocket fill writes for one move class can close a diagonal step and leave a walkable cell no
## start reaches, so the fill runs until a round fills nothing.

const CLASSES: Array[int] = [World.MoveClass.FOOT, World.MoveClass.TRACKED]


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	return preset


func _make(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen.generate(spec, preset, rng, _terrain(), _rules())


func test_a_second_run_on_a_checked_result_changes_nothing() -> void:
	var preset: MapGenPresetDef = _preset("map_3", -1)
	var result: MapGen.Result = _make(preset, 64, 6)
	assert_bool(result.ok).is_true()
	var ground: PackedByteArray = result.ground.duplicate()
	var water: PackedByteArray = result.water.duplicate()
	var levels: PackedByteArray = result.levels.duplicate()
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	var problems: PackedStringArray = MapCheck.run(result, preset, _terrain(), _rules(), budget)
	assert_array(problems).is_empty()
	assert_array(result.ground).is_equal(ground)
	assert_array(result.water).is_equal(water)
	assert_array(result.levels).is_equal(levels)


## Transpose maps that went wrong before B13: the first three kept walkable foot cells no start
## reached (38, 41 and 48 cells: the tracked fill had shut a diagonal), the rest changed on a second
## run. Every walkable cell is now reached from start 0 by both classes after the check,
## and a second run changes nothing.
func test_no_walkable_cell_is_left_unreached_after_the_check() -> void:
	var failed: Array[String] = []
	var cases: Array[Array] = [
		["kestrel_flats", 48, 4],
		["kestrel_flats", 56, 11],
		["kestrel_flats", 64, 3],
		["kestrel_flats", 48, 11],
		["kestrel_flats", 64, 1],
		["kestrel_flats", 64, 6],
		["kestrel_flats", 64, 7],
		["kestrel_flats", 64, 9],
		["map_2", 48, 8],
		["map_2", 48, 11],
	]
	for case: Array in cases:
		var preset: MapGenPresetDef = _preset(case[0], MapRelief.SYM_TRANSPOSE)
		var result: MapGen.Result = _make(preset, case[1], case[2])
		var label: String = "%s %d seed %d" % [case[0], case[1], case[2]]
		if not result.ok:
			failed.append(label + ": not ok")
			continue
		var top: PackedByteArray = MapRelief.derive(result.levels, result.cols, result.rows)
		for move: int in CLASSES:
			var open: PackedByteArray = MapCheck.walk(result, top, _terrain(), move)
			var reached: PackedInt32Array = MapCheck.distance(open, result.cols, result.starts[0])
			for cell: int in open.size():
				# Woods no start reaches on foot are a settled pocket (ADR 0071), not a miss.
				var settled: bool = (
					move == World.MoveClass.FOOT and result.ground[cell] == MapFeatures.WOODS
				)
				var low: bool = result.levels[cell] == MapRelief.LOW
				if open[cell] == 1 and reached[cell] < 0 and low and not settled:
					failed.append("%s: cell %d unreached (class %d)" % [label, cell, move])
					break
		var ground: PackedByteArray = result.ground.duplicate()
		var budget: MapBudget = MapBudget.make(preset.visit_budget)
		MapCheck.run(result, preset, _terrain(), _rules(), budget)
		if result.ground != ground:
			failed.append(label + ": a second run changed the ground")
	assert_array(failed).is_empty()


## ADR 0071's settled pocket: woods a foot unit could walk, that no start reaches, is filled.
## A woods cell ringed by rock passes the check and stays woods, and a second check changes
## nothing; without the skip each round would fill it again until the budget ran out.
func test_a_woods_pocket_no_start_reaches_is_settled_and_the_check_ends() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var spec: MapSpec = MapGen.spec_for(7, preset.id, 48)
	var rng: DetRandom = DetRandom.create(7, DetRandom.STREAM_MAPGEN)
	var result: MapGen.Result = MapGen._fallback(spec, preset, rng, _terrain(), _rules())
	var pocket: int = 10 * 48 + 10
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var symbol: int = MapFeatures.WOODS if dx == 0 and dy == 0 else MapFeatures.ROCK
			MapSym.set_byte(result.ground, 48, 48, preset.symmetry, 10 + dx, 10 + dy, symbol)
	var found: PackedStringArray = _check(result, preset)
	assert_array(Array(found)).is_empty()
	assert_int(result.ground[pocket]).is_equal(MapFeatures.WOODS)
	var ground: PackedByteArray = result.ground.duplicate()
	assert_array(Array(_check(result, preset))).is_empty()
	assert_array(Array(result.ground)).is_equal(Array(ground))


## The settled skip tests the pocket's LOW cells, not the whole group: a foot pocket whose low
## cells are all woods but which also holds raised ground (a ramp up to a plateau top) is
## settled. Woods low cells and a ramp column up to a one-cell top sit in a ring of rock, so only
## a unit inside reaches the top. The check passes and a second check changes nothing; with the
## whole group tested (the top and the ramp are grass) the fill would rewrite the pocket.
func test_a_foot_pocket_of_woods_with_raised_ground_inside_is_settled() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var spec: MapSpec = MapGen.spec_for(7, preset.id, 48)
	var rng: DetRandom = DetRandom.create(7, DetRandom.STREAM_MAPGEN)
	var result: MapGen.Result = MapGen._fallback(spec, preset, rng, _terrain(), _rules())
	for y: int in range(8, 13):  # The ring of rock, x 8..14 and y 8..12.
		for x: int in range(8, 15):
			_put_cell(result, preset, x, y, MapFeatures.ROCK, MapRelief.LOW)
	for y: int in range(9, 12):
		for x: int in range(9, 11):  # Low woods, x 9..10.
			_put_cell(result, preset, x, y, MapFeatures.WOODS, MapRelief.LOW)
		_put_cell(result, preset, 11, y, MapFeatures.GRASS, MapRelief.RAMP)  # A ramp column.
		for x: int in range(12, 14):  # Raised ground; (12, 10) has no low cell beside it: a top.
			_put_cell(result, preset, x, y, MapFeatures.GRASS, MapRelief.HIGH)
	var top: PackedByteArray = MapRelief.derive(result.levels, 48, 48)
	assert_int(top[10 * 48 + 12]).is_equal(MapRelief.HIGH)
	var found: PackedStringArray = _check(result, preset)
	assert_array(Array(found)).is_empty()
	assert_int(result.ground[10 * 48 + 9]).is_equal(MapFeatures.WOODS)
	assert_int(result.levels[10 * 48 + 12]).is_equal(MapRelief.HIGH)
	var ground: PackedByteArray = result.ground.duplicate()
	var levels: PackedByteArray = result.levels.duplicate()
	assert_array(Array(_check(result, preset))).is_empty()
	assert_array(Array(result.ground)).is_equal(Array(ground))
	assert_array(Array(result.levels)).is_equal(Array(levels))


func _put_cell(
	r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int, ground: int, level: int
) -> void:
	MapSym.set_byte(r.ground, 48, 48, preset.symmetry, x, y, ground)
	MapSym.set_byte(r.levels, 48, 48, preset.symmetry, x, y, level)


func _check(result: MapGen.Result, preset: MapGenPresetDef) -> PackedStringArray:
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	return MapCheck.run(result, preset, _terrain(), _rules(), budget)
