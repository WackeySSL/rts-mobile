extends GdUnitTestSuite
## The fairness of the generator's ore (ADR 0061 sections 2 and 6, as amended 2026-12-01; plan
## 2026-12-01-separate-fields, row P826). Each field is one seat's: the first start's by the
## straight sum of its cells (`MapCheck.seat_of`, the rule the load reads) and by ground distance,
## its mirror the second start's, the two seats' fields at least `ore_kind_gap_tiles` apart, and the
## seats' own cells equal. On a grid of generated maps every rule holds; a `GeneratedMatch` World's
## anchors are partners and its kinds are the seats MapCheck names; and MapCheck refuses a planted
## tie, a planted self-mirror, a short gap and a field that shares a seat with its mirror.

const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
const SEEDS_PER_CELL: int = 3
const TEMPLATE: String = "res://data/scenarios/skirmish_kestrel_flats.tres"

var _cache: Array[Dictionary] = []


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


func _grid() -> Array[Dictionary]:
	if not _cache.is_empty():
		return _cache
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				for n: int in SEEDS_PER_CELL:
					var map_seed: int = 34 + n * 7919 + size * 13 + symmetry * 101
					var preset: MapGenPresetDef = _preset(type, symmetry)
					_cache.append(
						{
							"label": "%s/%d/%d seed %d" % [type, symmetry, size, map_seed],
							"preset": preset,
							"result": _make(preset, size, map_seed)
						}
					)
	return _cache


func test_the_presets_set_a_field_of_twelve_cells_with_a_side_of_four() -> void:
	for type: String in TYPES:
		var preset: MapGenPresetDef = _preset(type)
		assert_bool(preset.ore_w == 4 or preset.ore_h == 4).is_true()
		assert_int(preset.ore_w * preset.ore_h).is_equal(12)


## Every field of the grid: no tie, the same seat by the straight sum and by ground distance, its
## mirror another field on the other seat, at least the gap from every field of the other seat,
## and equal own cells per seat. Each field is still one block.
@warning_ignore("integer_division")
func test_every_field_of_the_grid_is_one_seats_and_the_seats_are_fair() -> void:
	var gap: int = _rules().ore_kind_gap_tiles
	assert_int(gap).is_equal(6)
	var failed: Array[String] = []
	for entry: Dictionary in _grid():
		var r: MapGen.Result = entry["result"]
		var preset: MapGenPresetDef = entry["preset"]
		var label: String = entry["label"]
		var size: int = r.cols
		if not r.ok:
			failed.append(label + ": no map")
			continue
		var walk: PackedByteArray = MapCheck.walk(
			r, MapRelief.derive(r.levels, size, size), _terrain(), World.MoveClass.TRACKED
		)
		var from_a: PackedInt32Array = MapCheck.distance(walk, size, r.starts[0])
		var from_b: PackedInt32Array = MapCheck.distance(walk, size, r.starts[1])
		var fields: Array[PackedInt32Array] = MapCheck.fields(r.ground, size)
		var own: Array[int] = [0, 0]
		var seats: Array[int] = []
		for cells: PackedInt32Array in fields:
			var seat: int = _sum_seat(cells, size, r.starts)
			seats.append(seat)
			if seat < 0:
				failed.append(label + ": a tie")
				continue
			own[seat] += cells.size()
			var ground: int = 0 if _least(from_a, cells) < _least(from_b, cells) else 1
			if ground != seat:
				failed.append(label + ": the straight and ground seats differ")
			var mirror: PackedInt32Array = PackedInt32Array()
			for cell: int in cells:
				mirror.append(MapSym.partner(cell, size, size, preset.symmetry))
			mirror.sort()
			if mirror == cells:
				failed.append(label + ": a field is its own mirror")
			elif _sum_seat(mirror, size, r.starts) != 1 - seat:
				failed.append(label + ": a mirror on the same seat")
			if not _is_block(cells, size):
				failed.append(label + ": a field is not a block")
		for i: int in fields.size():
			for j: int in range(i + 1, fields.size()):
				if seats[i] >= 0 and seats[j] >= 0 and seats[i] != seats[j]:
					if _chebyshev_gap(fields[i], fields[j], size) < gap:
						failed.append(label + ": two seats' fields closer than the gap")
		if own[0] != own[1]:
			failed.append(label + ": own cells %d and %d" % own)
	assert_array(failed).is_empty()


## A match played on a generated map takes the HQ the start's own centre as its anchor, so every
## field is the seat MapCheck names: player 1's kind on seat 0's fields, player 2's on seat 1's.
@warning_ignore("integer_division")
func test_a_generated_match_gives_each_field_the_kind_of_its_seat() -> void:
	var template: ScenarioDef = load(TEMPLATE) as ScenarioDef
	var specs: Array[MapSpec] = [
		GeneratedMatch.default_spec(&"kestrel_flats", 31),
		GeneratedMatch.default_spec(&"map_2", 7),
		GeneratedMatch.default_spec(&"map_3", 12),
	]
	for spec: MapSpec in specs:
		var played: ScenarioDef = GeneratedMatch.scenario_for(template, spec)
		assert_object(played).override_failure_message(str(spec.type)).is_not_null()
		var world: World = World.from_scenario(played)
		assert_int(world.ore_mixed).is_equal(1)
		var size: int = world.map_cols
		var preset: MapGenPresetDef = GeneratedMatch.preset_of(spec.type)
		var starts: PackedInt32Array = MapFeatures.starts(preset, size)
		var one: Vector2i = _first_building(world, 1)
		var two: Vector2i = _first_building(world, 2)
		for seat: int in 2:
			var at: Vector2i = one if seat == 0 else two
			assert_array([at]).override_failure_message(str(spec.type)).is_equal(
				[Vector2i(starts[seat] % size * 1000 + 500, starts[seat] / size * 1000 + 500)]
			)
		var kind_one: int = World.HarvestKind.FOSSIL
		var kind_two: int = World.HarvestKind.LITHIUM
		var labels: PackedInt32Array = WorldLoad.ore_fields(world)
		var cells_of: Dictionary[int, PackedInt32Array] = {}
		for index: int in world.ore_cell.size():
			if not cells_of.has(labels[index]):
				cells_of[labels[index]] = PackedInt32Array()
			cells_of[labels[index]].append(world.ore_cell[index])
		for label: int in cells_of:
			var seat: int = MapCheck.seat_of(cells_of[label], size, starts)
			var want: int = kind_one if seat == 0 else kind_two
			for index: int in world.ore_cell.size():
				if labels[index] == label:
					assert_int(world.ore_kind[index]).is_equal(want)


func test_mapcheck_refuses_a_tie_and_a_self_mirror() -> void:
	var r: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
	_clear_ore(r)
	# A 2 x 2 block on the centre of a half-turn map is its own mirror and as near each start.
	for cell: int in [23 * 48 + 23, 23 * 48 + 24, 24 * 48 + 23, 24 * 48 + 24]:
		r.ground[cell] = MapFeatures.ORE
	var found: PackedStringArray = _ore_problems(r, MapRelief.SYM_HALF_TURN, 6)
	assert_array(found).contains(
		["an ore field is as near one start as the other", "an ore field is its own mirror"]
	)


func test_mapcheck_refuses_a_gap_shorter_than_the_rule() -> void:
	var r: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
	assert_array(_ore_problems(r, MapRelief.SYM_HALF_TURN, 6)).is_empty()
	# The same fields against a gap wider than the map: every pair of seats is too close.
	assert_array(_ore_problems(r, MapRelief.SYM_HALF_TURN, 1000)).contains(
		["two fields of the two seats are closer than the gap"]
	)
	# And through `run`, with the rule read from the rules.
	var rules: RulesDef = _rules().duplicate()
	rules.ore_kind_gap_tiles = 1000
	var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
	var budget: MapBudget = MapBudget.make(preset.visit_budget)
	assert_array(MapCheck.run(r, preset, _terrain(), rules, budget)).contains(
		["two fields of the two seats are closer than the gap"]
	)


@warning_ignore("integer_division")
func test_mapcheck_refuses_a_field_that_shares_a_seat_with_its_mirror() -> void:
	var r: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
	# Starts that are not partners: the second in the far corner beyond the first, so every field
	# and its mirror are nearer the first.
	var size: int = r.cols
	var first: int = r.starts[0]
	r.starts = PackedInt32Array([first, (size - 1) * size])
	assert_array(_ore_problems(r, MapRelief.SYM_HALF_TURN, 6)).contains(
		["an ore field and its mirror are one seat's"]
	)


## The features never place a field MapCheck would refuse for its seat, mirror or gap: on the
## landforms of grid seeds, the ore `MapFeatures.apply` lays raises none of those problems (only
## reach and count problems may remain, which a new attempt answers).
func test_the_features_place_only_fields_the_check_accepts_for_seat_and_gap() -> void:
	var refused: Array[String] = [
		"an ore field is as near one start as the other",
		"an ore field is one seat's by distance and the other's by ground",
		"an ore field is its own mirror",
		"an ore field and its mirror are one seat's",
		"two fields of the two seats are closer than the gap",
		"the seats' own ore cells differ",
	]
	var failed: Array[String] = []
	var checked: int = 0
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for map_seed: int in [11, 29, 47, 83]:
				var preset: MapGenPresetDef = _preset(type, symmetry)
				var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, 48)
				var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
				var budget: MapBudget = MapBudget.make(preset.visit_budget)
				var r: MapGen.Result = MapGen._landforms(spec, preset, rng, budget)
				if not r.ok:
					continue
				MapFeatures.apply(r, preset, rng, _terrain(), budget, MapCheck.gap_of(_rules()))
				checked += 1
				for problem: String in _ore_problems(r, symmetry, 6, preset):
					if refused.has(problem):
						failed.append("%s/%d seed %d: %s" % [type, symmetry, map_seed, problem])
	assert_int(checked).is_greater(12)
	assert_array(failed).is_empty()


## `MapFeatures._ore` on a flat map whose "ground" distance counts a column step twice a row step
## (10 a step) from each start, which names another seat than the straight sum in a band between
## them: a
## field it lays is seat 0's by both, so every field and its mirror agree. With every tile already
## the second seat's, no field fits the gap and none is laid.
@warning_ignore("integer_division")
func test_ore_lays_only_fields_both_rules_give_seat_zero_and_keeps_the_gap() -> void:
	var laid: int = 0
	for map_seed: int in range(1, 25):
		var r: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
		_clear_ore(r)
		var size: int = r.cols
		var near: PackedInt32Array = _skewed_from(r.starts[0], size)
		var far: PackedInt32Array = _skewed_from(r.starts[1], size)
		var preset: MapGenPresetDef = _preset("kestrel_flats", MapRelief.SYM_HALF_TURN)
		preset.ore_safe_dist = 1000  # Draws over the whole map, accepted up to 100 steps.
		preset.ore_far_dist = 4000
		var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
		var second: PackedInt32Array = PackedInt32Array()
		for _field: int in 4:
			MapFeatures._ore(r, preset, rng, near, far, true, 6, second)
		for cells: PackedInt32Array in MapCheck.fields(r.ground, size):
			var straight: int = _sum_seat(cells, size, r.starts)
			var ground: int = 0 if _least(near, cells) < _least(far, cells) else 1
			laid += 1 if straight == 0 else 0
			assert_int(ground).override_failure_message(str(map_seed)).is_equal(straight)
		# Every tile the second seat's: nothing fits.
		var full: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
		_clear_ore(full)
		var everywhere: PackedInt32Array = PackedInt32Array()
		for cell: int in size * size:
			everywhere.append(cell)
		MapFeatures._ore(full, preset, rng, near, far, true, 6, everywhere)
		assert_int(_count_ore(full)).is_equal(0)
	assert_int(laid).is_greater(24)


## 10 times (twice the column distance plus the row distance) from `home` to every tile of a
## `size` map: kept by the half turn, and its line between the starts is not the diagonal.
@warning_ignore("integer_division")
func _skewed_from(home: int, size: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for cell: int in size * size:
		out.append(10 * (2 * absi(cell % size - home % size) + absi(cell / size - home / size)))
	return out


func _count_ore(r: MapGen.Result) -> int:
	var count: int = 0
	for cell: int in r.ground.size():
		count += 1 if r.ground[cell] == MapFeatures.ORE else 0
	return count


## The gap is at least `gap` empty tiles: one cell and its mirror 4 empty tiles apart are refused
## under a rule of 5 and accepted under 4.
func test_the_gap_rule_is_exact() -> void:
	var r: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
	_clear_ore(r)
	r.ground[23 * 48 + 21] = MapFeatures.ORE  # (21, 23); its half turn (26, 24), 5 tiles across.
	r.ground[24 * 48 + 26] = MapFeatures.ORE
	var message: String = "two fields of the two seats are closer than the gap"
	assert_array(_ore_problems(r, MapRelief.SYM_HALF_TURN, 5)).contains([message])
	assert_array(_ore_problems(r, MapRelief.SYM_HALF_TURN, 4)).not_contains([message])


func test_mapcheck_refuses_unequal_own_cells() -> void:
	var r: MapGen.Result = _flat("kestrel_flats", MapRelief.SYM_HALF_TURN)
	_clear_ore(r)
	# Two cells on seat 0's side, one on seat 1's: the half turn of only one of them.
	for cell: int in [40 * 48 + 8, 40 * 48 + 9, 7 * 48 + 39]:
		r.ground[cell] = MapFeatures.ORE
	assert_array(_ore_problems(r, MapRelief.SYM_HALF_TURN, 6)).contains(
		["the seats' own ore cells differ"]
	)


## The fallback map of `type` at 48 (flat: every tile reaches both starts).
func _flat(type: String, symmetry: int) -> MapGen.Result:
	var preset: MapGenPresetDef = _preset(type, symmetry)
	var spec: MapSpec = MapGen.spec_for(7, preset.id, 48)
	var rng: DetRandom = DetRandom.create(7, DetRandom.STREAM_MAPGEN)
	var r: MapGen.Result = MapGen._fallback(spec, preset, rng, _terrain(), _rules())
	assert_array(r.problems).is_empty()
	return r


func _clear_ore(r: MapGen.Result) -> void:
	for cell: int in r.ground.size():
		if r.ground[cell] == MapFeatures.ORE:
			r.ground[cell] = MapFeatures.GRASS


func _ore_problems(
	r: MapGen.Result, symmetry: int, gap: int, preset: MapGenPresetDef = null
) -> PackedStringArray:
	var size: int = r.cols
	var walk: PackedByteArray = MapCheck.walk(
		r, MapRelief.derive(r.levels, size, size), _terrain(), World.MoveClass.TRACKED
	)
	return MapCheck._ore_problems(
		r,
		preset if preset != null else _preset("kestrel_flats", symmetry),
		MapCheck.distance(walk, size, r.starts[0]),
		MapCheck.distance(walk, size, r.starts[1]),
		gap
	)


## The seat by the straight sum, counted here apart from `MapCheck.seat_of`.
@warning_ignore("integer_division")
func _sum_seat(cells: PackedInt32Array, size: int, starts: PackedInt32Array) -> int:
	var sums: Array[int] = [0, 0]
	for seat: int in 2:
		for cell: int in cells:
			sums[seat] += absi(cell % size - starts[seat] % size)
			sums[seat] += absi(cell / size - starts[seat] / size)
	return -1 if sums[0] == sums[1] else (0 if sums[0] < sums[1] else 1)


func _least(dist: PackedInt32Array, cells: PackedInt32Array) -> int:
	var best: int = 1 << 30
	for cell: int in cells:
		if dist[cell] >= 0:
			best = mini(best, dist[cell])
	return best


@warning_ignore("integer_division")
func _chebyshev_gap(a: PackedInt32Array, b: PackedInt32Array, size: int) -> int:
	var least: int = 1 << 30
	for one: int in a:
		for two: int in b:
			var step: int = maxi(absi(one % size - two % size), absi(one / size - two / size))
			least = mini(least, step - 1)
	return least


@warning_ignore("integer_division")
func _is_block(cells: PackedInt32Array, size: int) -> bool:
	var low: Vector2i = Vector2i(size, size)
	var high: Vector2i = Vector2i(-1, -1)
	for cell: int in cells:
		low = Vector2i(mini(low.x, cell % size), mini(low.y, cell / size))
		high = Vector2i(maxi(high.x, cell % size), maxi(high.y, cell / size))
	return (high.x - low.x + 1) * (high.y - low.y + 1) == cells.size()


func _first_building(world: World, owner: int) -> Vector2i:
	for row: int in world.unit_id.size():
		if world.owner[row] == owner and world.type_foot_w[world.type_index[row]] > 0:
			return Vector2i(world.pos_x[row], world.pos_y[row])
	return Vector2i(-1, -1)
