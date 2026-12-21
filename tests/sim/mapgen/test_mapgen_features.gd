extends GdUnitTestSuite
## The features and the checks of the generator (ADR 0055 section 12, plan row P694): starts with
## build space, ore equal by ground distance for both seats, bridges and fords, the re-roll and the
## fallback recipe, and MapCheck itself on crafted faults. The first half of the quality suite: the
## validity, symmetry and shape rules on 3 types x both symmetries x 3 sizes over many seeds.

const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
## Seeds per (type, symmetry, size) cell of the quality grid: 54 seeds in all, each 3 x 2 x 3 times.
const SEEDS_PER_CELL: int = 3
## The cell visits of each type at 56 and seed 42 (attempts, re-rolls and checks included).
## B11b: kestrel_flats takes 9 attempts there now (2 before), map_2 1 (2 before): 547,651,
## 384,783 and 249,058 before. All stay under the 3,000,000 budget.
## P826 (the seat and gap checks): kestrel_flats 2,221,625 -> 1,051,986 (its attempts re-roll on
## the moved stream and one passes sooner); map_2 and map_3 unchanged.
## P697c (the home field within `ore_home_dist`, every safe field drawn from all the tiles of its
## reach that fit): kestrel_flats 1,051,986 -> 680,104 and map_2 211,042 -> 404,980 (their
## attempts re-roll on the moved stream); map_3 unchanged.
## Row 154 (pockets filled by `MapPockets`, charged, version 12): 680,104 -> 764,099,
## 404,980 -> 455,734 and 250,434 -> 287,544.
## Row 155 (version 13: the pocket options, B's no-worse rule, the skipped second fill, the count
## once, a new plateau top joining a ramped top): 764,099 -> 733,548, 455,734 -> 422,487 and
## 287,544 -> 268,132. With `raise_cells_max` 40 only the second moves: 422,487 -> 432,521.
## Row 247 (version 14): River Valley rolls again until a bridge and a ford are left, and its
## crossings check reach (charged: the reach pass, the row scans, the apron reads): 448,808 ->
## 737,420 (more attempts on this seed; the budget is 3,000,000).
## Row 256, WOOD3 (version 16): the pocket repair and its second fill are gone, so their charges
## go: 698,168 -> 688,760, 724,560 -> 721,424 and 262,855 -> 259,719. No map changes.
const PINNED_VISITS: Array[int] = [688760, 721424, 259719]


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int = -1) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	return preset


func _make(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen.generate(spec, preset, rng, _terrain(), _rules())


## A flat, valid result to break: the fallback recipe of the kestrel preset.
func _flat(map_seed: int = 7) -> MapGen.Result:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, 48)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	return MapGen._fallback(spec, preset, rng, _terrain(), _rules())


func _check(result: MapGen.Result, preset: MapGenPresetDef) -> PackedStringArray:
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	return MapCheck.run(result, preset, _terrain(), _rules(), budget)


func _has(problems: PackedStringArray, part: String) -> bool:
	for text: String in problems:
		if part in text:
			return true
	return false


func test_the_quality_grid_is_valid_symmetric_and_has_its_shape() -> void:
	var failed: Array[String] = []
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				for n: int in SEEDS_PER_CELL:
					var map_seed: int = 34 + n * 7919 + size * 13 + symmetry * 101
					var preset: MapGenPresetDef = _preset(type, symmetry)
					var result: MapGen.Result = _make(preset, size, map_seed)
					var label: String = "%s/%d/%d seed %d" % [type, symmetry, size, map_seed]
					failed.append_array(_shape_faults(result, preset, label))
	assert_array(failed).is_empty()


## Every fault of a generated map the suite looks for, as labelled texts.
func _shape_faults(result: MapGen.Result, preset: MapGenPresetDef, label: String) -> Array[String]:
	var out: Array[String] = []
	if not result.ok:
		out.append(label + ": not ok " + str(result.problems))
		return out
	var size: int = result.cols
	var map: MapDef = MapCheck.map_of(result, preset, _terrain())
	var problems: PackedStringArray = map.validate(_rules(), result.starts)
	if not problems.is_empty():
		out.append(label + ": " + problems[0])
	for grid: PackedByteArray in [result.ground, result.levels, result.ore_kind]:
		if not MapSym.is_symmetric(grid, size, size, preset.symmetry):
			out.append(label + ": a grid is not symmetric")
	if result.starts[1] != MapSym.partner(result.starts[0], size, size, preset.symmetry):
		out.append(label + ": starts are not partners")
	for field: PackedInt32Array in MapCheck.fields(result.ground, size):
		if len(field) != preset.ore_w * preset.ore_h:
			out.append(label + ": an ore field is not a whole block")
	if map.field_kinds.size() != MapCheck.fields(result.ground, size).size():
		out.append(label + ": field kinds do not match the fields")
	for cell: int in size * size:
		var symbol: int = result.ground[cell]
		if symbol == MapFeatures.BRIDGE and result.water[cell] == 0:
			out.append(label + ": a bridge is not over water")
		if symbol == MapFeatures.ORE and result.levels[cell] != MapRelief.LOW:
			out.append(label + ": ore on raised ground")
	return out


func test_ore_is_equal_by_ground_distance_for_both_seats() -> void:
	var terrain: TerrainSetDef = _terrain()
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			var preset: MapGenPresetDef = _preset(type, symmetry)
			var result: MapGen.Result = _make(preset, 56, 77)
			var size: int = result.cols
			var top: PackedByteArray = MapRelief.derive(result.levels, size, size)
			var walk: PackedByteArray = MapCheck.walk(result, top, terrain, World.MoveClass.TRACKED)
			var from_a: PackedInt32Array = MapCheck.distance(walk, size, result.starts[0])
			var from_b: PackedInt32Array = MapCheck.distance(walk, size, result.starts[1])
			var a_side: PackedInt32Array = PackedInt32Array()
			var b_side: PackedInt32Array = PackedInt32Array()
			for field: PackedInt32Array in MapCheck.fields(result.ground, size):
				var mirror: PackedInt32Array = PackedInt32Array()
				for cell: int in field:
					mirror.append(MapSym.partner(cell, size, size, preset.symmetry))
				# The mirrored field is as far from seat B as this one is from seat A.
				assert_int(MapCheck._least(from_b, mirror)).is_equal(MapCheck._least(from_a, field))
				a_side.append(MapCheck._least(from_a, field))
				b_side.append(MapCheck._least(from_b, field))
			a_side.sort()
			b_side.sort()
			assert_array(a_side).is_equal(b_side)
			var safe: int = 0
			for dist: int in a_side:
				safe += 1 if dist <= preset.ore_safe_dist else 0
			assert_int(safe).is_greater_equal(preset.ore_safe)
			# P697c: each seat's nearest field is its home field, within `ore_home_dist`.
			assert_int(a_side[0]).is_less_equal(preset.ore_home_dist)
			assert_int(a_side.size()).is_greater_equal(2 * preset.ore_safe)


func test_ore_distance_agrees_with_the_ai_ground_walk() -> void:
	# ReliefFacts is the AI's own Dijkstra: the generator's measure must give its numbers.
	var terrain: TerrainSetDef = _terrain()
	var index: Dictionary[int, int] = {}
	var cost: PackedByteArray = PackedByteArray()
	for i: int in terrain.terrains.size():
		index[terrain.terrains[i].symbol.unicode_at(0)] = i
		for move: int in World.GROUND_CLASSES:
			cost.append(terrain.terrains[i].cost[move])
	var checked: int = 0
	for map_seed: int in [3, 4, 5, 6]:
		var result: MapGen.Result = _make(_preset("map_3"), 48, map_seed)
		var size: int = result.cols
		var kinds: PackedByteArray = PackedByteArray()
		for symbol: int in result.ground:
			kinds.append(index[symbol])
		var top: PackedByteArray = MapRelief.derive(result.levels, size, size)
		var facts: ReliefFacts = ReliefFacts.build(top, kinds, cost, size, size, result.starts[0])
		if not facts.active:
			continue
		var walk: PackedByteArray = MapCheck.walk(result, top, terrain, World.MoveClass.TRACKED)
		var ours: PackedInt32Array = MapCheck.distance(walk, size, result.starts[0])
		for cell: int in size * size:
			assert_int(ours[cell]).is_equal(facts.ground_at(cell))
		checked += 1
	assert_int(checked).is_greater(0)


func test_the_river_is_crossed_by_bridges_and_fords_only() -> void:
	var terrain: TerrainSetDef = _terrain()
	var fords: int = 0
	var decks: int = 0
	var checked: int = 0
	for map_seed: int in [5, 6, 7, 8, 9, 10]:
		var preset: MapGenPresetDef = _preset("map_2")
		var result: MapGen.Result = _make(preset, 56, map_seed)
		if result.fallback:
			continue
		checked += 1
		var size: int = result.cols
		var crossed: int = 0
		for cell: int in size * size:
			decks += 1 if result.ground[cell] == MapFeatures.BRIDGE else 0
			fords += 1 if result.ground[cell] == MapFeatures.SAND else 0
			crossed += 1 if result.ground[cell] in [MapFeatures.BRIDGE, MapFeatures.SAND] else 0
		assert_int(crossed).is_greater(0)
		# Take the crossings away and the two start corners fall apart: the river is the only link.
		var top: PackedByteArray = MapRelief.derive(result.levels, size, size)
		var walk: PackedByteArray = MapCheck.walk(result, top, terrain, World.MoveClass.FOOT)
		var with: PackedInt32Array = MapCheck.distance(walk, size, result.starts[0])
		assert_int(with[result.starts[1]]).is_greater_equal(0)
		for cell: int in size * size:
			if result.ground[cell] == MapFeatures.BRIDGE or result.ground[cell] == MapFeatures.SAND:
				walk[cell] = 0
		var without: PackedInt32Array = MapCheck.distance(walk, size, result.starts[0])
		assert_int(without[result.starts[1]]).is_equal(-1)
	assert_int(checked).is_greater_equal(3)
	assert_int(decks).is_greater(0)
	assert_int(fords).is_greater(0)


func test_starts_have_their_buildable_square_clear_of_ramps() -> void:
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		var result: MapGen.Result = _make(preset, 64, 21)
		var size: int = result.cols
		var reach: int = preset.build_reach + _rules().ramp_clearance_tiles
		for start: int in result.starts:
			for dy: int in range(-reach, reach + 1):
				for dx: int in range(-reach, reach + 1):
					var cell: int = (start / size + dy) * size + start % size + dx
					assert_int(result.levels[cell]).is_not_equal(MapRelief.RAMP)
					if absi(dx) <= preset.build_reach and absi(dy) <= preset.build_reach:
						assert_int(result.levels[cell]).is_equal(MapRelief.LOW)
						(
							assert_bool(
								result.ground[cell] in [MapFeatures.GRASS, MapFeatures.SAND]
							)
							. is_true()
						)


func test_the_same_spec_gives_the_same_map_and_attempts_and_the_seed_changes_it() -> void:
	for type: String in TYPES:
		var a: MapGen.Result = _make(_preset(type), 48, 99)
		var b: MapGen.Result = _make(_preset(type), 48, 99)
		assert_array(a.ground).is_equal(b.ground)
		assert_array(a.ore_kind).is_equal(b.ore_kind)
		assert_array(a.starts).is_equal(b.starts)
		assert_int(a.attempts).is_equal(b.attempts)
		assert_int(a.visits).is_equal(b.visits)
		assert_bool(a.ground == _make(_preset(type), 48, 100).ground).is_false()


func test_a_failed_attempt_is_rolled_again_and_the_count_is_in_the_result() -> void:
	var rolled: int = 0
	for map_seed: int in 40:
		var result: MapGen.Result = _make(_preset("map_3"), 48, map_seed)
		assert_bool(result.ok).is_true()
		assert_int(result.attempts).is_between(1, _preset("map_3").attempts_max)
		rolled += 1 if result.attempts > 1 else 0
	assert_int(rolled).is_greater(0)


func test_when_the_attempts_run_out_the_fallback_recipe_is_built_and_valid() -> void:
	var tried: int = 0
	for type: String in TYPES:
		for map_seed: int in 30:
			var preset: MapGenPresetDef = _preset(type)
			if _make(preset, 48, map_seed).attempts == 1:
				continue
			preset.attempts_max = 1
			var result: MapGen.Result = _make(preset, 48, map_seed)
			assert_bool(result.fallback).is_true()
			assert_bool(result.ok).is_true()
			assert_int(result.attempts).is_equal(1)
			var map: MapDef = MapCheck.map_of(result, preset, _terrain())
			assert_array(map.validate(_rules(), result.starts)).is_empty()
			assert_int(result.levels.count(MapRelief.HIGH)).is_equal(0)
			tried += 1
			break
	assert_int(tried).is_equal(3)


## Highlands 64 at seed 6 spent the attempts' whole 3 M visit budget (2,999,032 visits before B8)
## before an attempt passed. With the outline pass (P694c) it needs 7 attempts and 2,465,346 visits
## and no longer runs out, so the preset's budget is cut here: the attempts run out again and the
## fallback recipe comes back, valid, not an empty result (ADR 0055, P694). P826 (map_3's
## `ore_tries` 200 and the seat and gap checks) lets it pass within 1 M, so the cut is 400 000.
func test_when_the_budget_runs_out_the_fallback_recipe_is_built_and_valid() -> void:
	var preset: MapGenPresetDef = _preset("map_3")
	preset.visit_budget = 400000
	var result: MapGen.Result = _make(preset, 64, 6)
	assert_bool(result.fallback).is_true()
	assert_bool(result.ok).is_true()
	assert_array(result.problems).is_empty()
	assert_int(result.cols).is_equal(64)
	assert_int(result.attempts).is_between(1, preset.attempts_max - 1)  # Cut short by the budget.
	assert_int(result.visits).is_less_equal(preset.visit_budget)
	assert_array(_check(result, preset)).is_empty()
	var map: MapDef = MapCheck.map_of(result, preset, _terrain())
	assert_array(map.validate(_rules(), result.starts)).is_empty()
	assert_int(result.levels.count(MapRelief.HIGH)).is_equal(0)
	assert_array(_shape_faults(result, preset, "map_3")).is_empty()
	var again: MapGen.Result = _make(preset, 64, 6)
	assert_array(again.ground).is_equal(result.ground)
	assert_array(again.starts).is_equal(result.starts)
	assert_int(again.attempts).is_equal(result.attempts)


func test_the_fallback_recipe_is_valid_for_every_type_size_and_symmetry() -> void:
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				var preset: MapGenPresetDef = _preset(type, symmetry)
				var spec: MapSpec = MapGen.spec_for(5, preset.id, size)
				var rng: DetRandom = DetRandom.create(5, DetRandom.STREAM_MAPGEN)
				var result: MapGen.Result = MapGen._fallback(
					spec, preset, rng, _terrain(), _rules()
				)
				assert_bool(result.ok).is_true()
				assert_array(_shape_faults(result, preset, type)).is_empty()


func test_cell_visits_stay_in_budget_and_are_pinned() -> void:
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		var worst: int = 0
		for map_seed: int in 6:
			worst = maxi(worst, _make(preset, 64, map_seed).visits)
		assert_int(worst).is_less_equal(preset.visit_budget)
	var seen: Array[int] = []
	for type: String in TYPES:
		seen.append(_make(_preset(type), 56, 42).visits)
	assert_array(seen).is_equal(PINNED_VISITS)


func test_the_presets_and_their_feature_numbers_are_usable() -> void:
	for type: String in TYPES:
		assert_array(_preset(type).problems()).is_empty()
	var bad: MapGenPresetDef = _preset("map_2")
	bad.attempts_max = 0
	bad.start_inset = bad.build_reach
	bad.bridge_width = 5
	assert_int(bad.problems().size()).is_equal(3)


func test_mapcheck_refuses_a_grid_that_is_not_a_mirror_image() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	assert_array(_check(result, preset)).is_empty()
	result.ground[20 * 48 + 21] = MapFeatures.WATER
	assert_bool(_has(_check(result, preset), "not symmetric")).is_true()


func test_mapcheck_refuses_starts_that_cannot_reach_each_other() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	for x: int in 48:
		MapSym.set_byte(result.ground, 48, 48, preset.symmetry, x, 47 - x, MapFeatures.ROCK)
		if x + 1 < 48:
			MapSym.set_byte(result.ground, 48, 48, preset.symmetry, x + 1, 47 - x, MapFeatures.ROCK)
	assert_bool(_has(_check(result, preset), "cannot reach each other")).is_true()


func test_mapcheck_fills_a_pocket_with_woods_and_fails_one_that_holds_ore() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	var pocket: int = 10 * 48 + 10
	# A grass cell ringed by rock: nothing reaches it.
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				MapSym.set_byte(result.ground, 48, 48, preset.symmetry, 10 + dx, 10 + dy, 35)
	assert_int(result.ground[pocket]).is_equal(MapFeatures.GRASS)
	var found: PackedStringArray = _check(result, preset)
	assert_int(result.ground[pocket]).is_equal(MapFeatures.WOODS)  # ADR 0071: woods, not rock.
	assert_bool(_has(found, "pocket")).is_false()
	# Ore inside a pocket is a failure, not a fill.
	var walled: MapGen.Result = _flat(8)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var edge: bool = absi(dx) == 2 or absi(dy) == 2
			var symbol: int = MapFeatures.ROCK if edge else MapFeatures.ORE
			MapSym.set_byte(walled.ground, 48, 48, preset.symmetry, 24 + dx, 8 + dy, symbol)
			MapSym.set_byte(walled.ore_kind, 48, 48, preset.symmetry, 24 + dx, 8 + dy, 1)
	# A grass pocket beside it fills, so the fill takes a second round; the ore pocket's cells are
	# still named once each (B13).
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				MapSym.set_byte(walled.ground, 48, 48, preset.symmetry, 34 + dx, 30 + dy, 35)
	var named: PackedStringArray = _check(walled, preset)
	assert_bool(_has(named, "holds ore")).is_true()
	for text: String in named:
		if "pocket" in text:
			assert_int(named.count(text)).override_failure_message(text).is_equal(1)


func test_mapcheck_refuses_unequal_ore_and_too_few_safe_fields() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	var starved: MapGenPresetDef = _preset("kestrel_flats")
	starved.ore_safe = 5
	assert_bool(_has(_check(result, starved), "too few safe ore")).is_true()
	# One field bent out of the mirror: its distances no longer match.
	var field: PackedInt32Array = MapCheck.fields(result.ground, 48)[0]
	var moved: int = 0
	for cell: int in field:
		result.ground[cell] = MapFeatures.GRASS
		result.ground[cell + 48 * 3] = MapFeatures.ORE
		moved += 1
	assert_int(moved).is_greater(0)
	assert_array(_check(result, preset)).is_not_empty()


func test_mapcheck_refuses_a_start_without_build_space() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	var start: int = result.starts[0]
	MapSym.set_byte(result.ground, 48, 48, preset.symmetry, start % 48 + 1, start / 48, 126)
	assert_bool(_has(_check(result, preset), "buildable square")).is_true()
	var ramped: MapGen.Result = _flat(9)
	ramped.levels[ramped.starts[0] - 48 * 3] = MapRelief.RAMP
	ramped.levels[MapSym.partner(ramped.starts[0] - 48 * 3, 48, 48, preset.symmetry)] = (
		MapRelief.RAMP
	)
	assert_bool(_has(_check(ramped, preset), "buildable square")).is_true()


func test_mapcheck_runs_the_relief_and_ring_one_rules_of_mapdef() -> void:
	var preset: MapGenPresetDef = _preset("kestrel_flats")
	var result: MapGen.Result = _flat()
	var field: PackedInt32Array = MapCheck.fields(result.ground, 48)[0]
	# Rock beside an ore tile, behind it: ring 1 (the cell right and below).
	var at: int = field[len(field) - 1]
	MapSym.set_byte(result.ground, 48, 48, preset.symmetry, at % 48 + 1, at / 48, 35)
	var found: PackedStringArray = _check(result, preset)
	assert_bool(_has(found, "ring 1")).is_true()


func test_ore_keeps_clear_of_the_buildable_squares() -> void:
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		var result: MapGen.Result = _make(preset, 56, 13)
		for cell: int in 56 * 56:
			if result.ground[cell] != MapFeatures.ORE:
				continue
			for start: int in result.starts:
				var apart: int = maxi(absi(cell % 56 - start % 56), absi(cell / 56 - start / 56))
				assert_int(apart).is_greater(preset.build_reach + 2)


func test_crossings_keep_their_gap() -> void:
	var preset: MapGenPresetDef = _preset("map_2")
	preset.bridge_count = 3
	preset.ford_count = 1
	preset.crossing_gap = 10
	for map_seed: int in [5, 6, 7, 8]:
		var rows: PackedInt32Array = _make(preset, 64, map_seed).crossings
		for i: int in rows.size():
			for j: int in range(i + 1, rows.size()):
				assert_int(absi(rows[i] - rows[j])).is_greater_equal(10)
