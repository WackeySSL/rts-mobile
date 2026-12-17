extends GdUnitTestSuite
## River Valley's crossings (row 247, Michael's option A). The preset turns half, so a crossing's
## mirror is a band of rows at the other end of the river, never a band of columns across the same
## cells (the X a transpose made). Over a spread of seeds and every size:
## - every crossing is one straight band of at most `bridge_width` rows, and the recorded bands are
##   self-mirrored (the centre crossing) or come with their mirror, `crossing_gap` apart;
## - no crossing ends as rock: no water cell holds rock (`MapPockets._put` turns a shut-in crossing
##   back to water, `test_mapgen_pocket_rim.gd`);
## - every map keeps at least one bridge and one ford, and none falls back to the flat recipe.

const SIZES: Array[int] = [48, 56, 64]
const SEEDS: int = 12  ## Seeds 1..12 at each size: 36 maps.
## Seeds that made a crossing rock at MapGen.VERSION 13 (main before row 247), at 56.
const ROCK_SEEDS_BEFORE: Array[int] = [2, 6, 10]
## The longest start-to-start ground route, as a percent of the straight line (row 251).
const ROUTE_MAX_PERCENT: int = 150

var _preset: MapGenPresetDef
var _terrain: TerrainSetDef
var _maps: Array[MapGen.Result] = []
var _tags: Array[String] = []


func before() -> void:
	_preset = load("res://data/mapgen/map_2.tres") as MapGenPresetDef
	_terrain = load("res://data/terrain/standard.tres")
	var terrain: TerrainSetDef = _terrain
	var rules: RulesDef = load("res://data/rules.tres")
	var seeds: Array[int] = []
	for map_seed: int in range(1, SEEDS + 1):
		seeds.append(map_seed)
	for size: int in SIZES:
		for map_seed: int in seeds:
			var spec: MapSpec = MapGen.spec_for(map_seed, _preset.id, size)
			var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
			_maps.append(MapGen.generate(spec, _preset, rng, terrain, rules))
			_tags.append("seed %d size %d" % [map_seed, size])


func test_river_valley_turns_half() -> void:
	assert_int(_preset.symmetry).is_equal(MapRelief.SYM_HALF_TURN)
	for size: int in SIZES:
		assert_int(_preset.yard_for(size)).is_greater(0)


func test_every_map_is_a_river_map_not_the_fallback() -> void:
	assert_int(_maps.size()).is_equal(SIZES.size() * SEEDS)
	for at: int in _maps.size():
		var wet: int = 0
		for cell: int in _maps[at].water.size():
			wet += _maps[at].water[cell]
		assert_bool(_maps[at].ok).override_failure_message(_tags[at]).is_true()
		assert_int(wet).override_failure_message(_tags[at] + ": the flat fallback").is_greater(0)


func test_every_crossing_is_one_straight_band_never_an_x() -> void:
	for at: int in _maps.size():
		var r: MapGen.Result = _maps[at]
		var n: int = r.cols
		for run: Array[int] in _runs(r):
			var rows: Dictionary[int, bool] = {}
			for cell: int in run:
				rows[cell / n] = true
			(
				assert_int(rows.size())
				. override_failure_message(
					"%s: a crossing spans %d rows: %s" % [_tags[at], rows.size(), rows.keys()]
				)
				. is_less_equal(_preset.bridge_width)
			)
			var least: int = rows.keys().min()
			var most: int = rows.keys().max()
			assert_int(most - least + 1).override_failure_message(_tags[at]).is_equal(rows.size())


func test_the_recorded_bands_are_their_own_mirror_or_come_with_it_and_keep_the_gap() -> void:
	var centres: int = 0
	for at: int in _maps.size():
		var r: MapGen.Result = _maps[at]
		var n: int = r.cols
		var bands: PackedInt32Array = r.crossings
		for i: int in bands.size():
			for j: int in range(i + 1, bands.size()):
				(
					assert_int(absi(bands[i] - bands[j]))
					. override_failure_message("%s: bands %s" % [_tags[at], bands])
					. is_greater_equal(_preset.crossing_gap)
				)
			var width: int = _preset.bridge_width
			var own: bool = (n - width) % 2 == 1 and bands[i] * 2 == n - width + 1
			own = own or bands[i] * 2 == n - width
			if own:
				centres += 1
				continue
			var image: int = n - width - bands[i]
			(
				assert_bool(bands.has(image))
				. override_failure_message("%s: band %d has no mirror" % [_tags[at], bands[i]])
				. is_true()
			)
	# The ford goes first on the centre band: most maps have one there.
	assert_int(centres).is_greater(_maps.size() / 2)


func test_the_centre_band_is_tried_first() -> void:
	for at: int in _maps.size():
		var bands: PackedInt32Array = _maps[at].crossings
		var n: int = _maps[at].cols
		for i: int in range(1, bands.size()):
			(
				assert_bool(_own(bands[i], n))
				. override_failure_message("%s: the centre band came late: %s" % [_tags[at], bands])
				. is_false()
			)


## Row 251: the routes between the starts stay short. With the bank kept low beside the river,
## a start reaches the crossings without zigzagging over the river round plateaus that hug it:
## the longest route on the spread is at most ROUTE_MAX_PERCENT of the straight line between the
## starts (main at version 14 had a map at 184 percent at size 56; 1274 against 693).
func test_the_routes_between_the_starts_stay_short() -> void:
	var worst: int = 0
	for at: int in _maps.size():
		var r: MapGen.Result = _maps[at]
		var n: int = r.cols
		var top: PackedByteArray = MapRelief.derive(r.levels, n, n)
		var walk: PackedByteArray = MapCheck.walk(r, top, _terrain, World.MoveClass.TRACKED)
		var route: int = MapCheck.distance(walk, n, r.starts[0])[r.starts[1]]
		var dx: int = r.starts[0] % n - r.starts[1] % n
		var dy: int = r.starts[0] / n - r.starts[1] / n
		var straight: int = int(sqrt(float(dx * dx + dy * dy)) * 10.0)  # 10 per tile, as MapCheck.
		assert_int(route).override_failure_message(_tags[at] + ": no route").is_greater(0)
		worst = maxi(worst, route * 100 / straight)
		(
			assert_int(route * 100 / straight)
			. override_failure_message("%s: route %d, straight %d" % [_tags[at], route, straight])
			. is_less_equal(ROUTE_MAX_PERCENT)
		)
	print("test_mapgen_crossings: the longest route is %d percent of the straight line" % worst)


func test_the_bridges_lie_outward_the_first_pair_farthest() -> void:
	assert_bool(_preset.bridges_outward).is_true()
	for at: int in _maps.size():
		var bands: PackedInt32Array = _maps[at].crossings
		var n: int = _maps[at].cols
		var far: Array[int] = []  # Each bridge pair's distance from the centre, in order.
		# The ford goes first: one band on the centre (odd count), else a pair (even count).
		var first_bridge: int = 1 if bands.size() % 2 == 1 else 2
		for i: int in range(first_bridge, bands.size(), 2):
			far.append(absi(2 * bands[i] + _preset.bridge_width - n))
		for i: int in range(1, far.size()):
			(
				assert_int(far[i])
				. override_failure_message("%s: pairs %s" % [_tags[at], bands])
				. is_less_equal(far[i - 1])
			)


func test_the_yard_is_one_per_size() -> void:
	assert_array(_preset.crossing_yards).has_size(_preset.sizes.size())
	assert_int(_preset.yard_for(48)).is_less(_preset.yard_for(64))
	assert_int(_preset.yard_for(50)).is_equal(0)  # A size the preset does not make.
	var bad: MapGenPresetDef = _preset.duplicate()
	bad.crossing_yards = PackedInt32Array([16, 20])
	assert_array(bad.problems()).contains(["crossing_yards does not give one yard per size"])


func test_a_band_whose_bank_no_start_reaches_does_not_fit() -> void:
	var r: MapGen.Result = _river(12)
	var reach: PackedInt32Array = PackedInt32Array()
	reach.resize(144)
	reach.fill(0)
	assert_that(MapFeatures._span(r, 3, 3, reach)).is_equal(Vector2i(5, 6))
	reach[4 * 12 + 4] = -1  # The west bank of the band's middle row.
	assert_that(MapFeatures._span(r, 3, 3, reach)).is_equal(Vector2i(-1, -1))
	assert_that(MapFeatures._span(r, 5, 3, reach)).is_equal(Vector2i(5, 6))


func test_woods_and_houses_keep_off_a_crossing() -> void:
	var r: MapGen.Result = _river(20)
	r.starts = PackedInt32Array([19 * 20, 19])  # Two far corners.
	for y: int in range(5, 8):  # A crossing and its half-turn mirror.
		for x: int in range(5, 7):
			r.ground[y * 20 + x] = MapFeatures.BRIDGE
			r.ground[(19 - y) * 20 + 19 - x] = MapFeatures.BRIDGE
	r.crossings = PackedInt32Array([5, 12])
	var rng: DetRandom = DetRandom.create(3, DetRandom.STREAM_MAPGEN)
	for _cluster: int in 8:
		MapFeatures._scatter(r, _preset, rng, 20, 200, 1, MapFeatures.WOODS)
	var woods: int = 0
	for cell: int in r.ground.size():
		if r.ground[cell] != MapFeatures.WOODS:
			continue
		woods += 1
		(
			assert_bool(MapFeatures.near_crossing(r, cell % 20, cell / 20))
			. override_failure_message("woods at %d beside a crossing" % cell)
			. is_false()
		)
	assert_int(woods).is_greater(20)


func test_no_crossing_ends_as_rock_woods_or_raised() -> void:
	for at: int in _maps.size():
		var r: MapGen.Result = _maps[at]
		for cell: int in r.ground.size():
			if r.water[cell] == 0:
				continue
			# A river cell is water, a bridge or a ford: never rock, woods or anything else.
			var g: int = r.ground[cell]
			(
				assert_bool(g == MapFeatures.WATER or MapFeatures.is_crossing(r, cell))
				. override_failure_message(
					"%s: ground %d in the river at %d" % [_tags[at], g, cell]
				)
				. is_true()
			)
			if MapFeatures.is_crossing(r, cell):
				(
					assert_int(r.levels[cell])
					. override_failure_message("%s: a raised crossing at %d" % [_tags[at], cell])
					. is_equal(MapRelief.LOW)
				)


func test_every_map_keeps_a_bridge_and_a_ford() -> void:
	for at: int in _maps.size():
		var r: MapGen.Result = _maps[at]
		var bridges: int = 0
		var fords: int = 0
		for cell: int in r.ground.size():
			bridges += int(r.ground[cell] == MapFeatures.BRIDGE)
			fords += int(r.ground[cell] == MapFeatures.SAND and r.water[cell] == 1)
		assert_int(bridges).override_failure_message(_tags[at] + ": no bridge").is_greater(0)
		assert_int(fords).override_failure_message(_tags[at] + ": no ford").is_greater(0)


func test_the_seeds_that_made_rock_before_now_cross_cleanly() -> void:
	for map_seed: int in ROCK_SEEDS_BEFORE:
		var at: int = SIZES.find(56) * SEEDS + map_seed - 1
		assert_str(_tags[at]).is_equal("seed %d size 56" % map_seed)
		assert_int(_runs(_maps[at]).size()).is_greater_equal(2)


func test_a_map_with_water_and_no_crossing_is_refused() -> void:
	var r: MapGen.Result = _copy(_maps[0])
	for cell: int in r.ground.size():
		if MapFeatures.is_crossing(r, cell):
			r.ground[cell] = MapFeatures.WATER
	var out: PackedStringArray = MapCheck._crossing_problems(r, _preset)
	assert_array(out).contains(["no bridge crosses the river", "no ford crosses the river"])
	var dry: MapGen.Result = _copy(_maps[0])
	dry.water.fill(0)
	assert_array(MapCheck._crossing_problems(dry, _preset)).is_empty()


## The crossings of `r`: 4-connected runs of bridge cells, and of ford cells (sand on water).
func _runs(r: MapGen.Result) -> Array[Array]:
	var n: int = r.cols
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(r.ground.size())
	var out: Array[Array] = []
	for first: int in r.ground.size():
		if seen[first] == 1 or not MapFeatures.is_crossing(r, first):
			continue
		var kind: int = r.ground[first]
		var run: Array[int] = []
		var todo: Array[int] = [first]
		seen[first] = 1
		while not todo.is_empty():
			var cell: int = todo.pop_back()
			run.append(cell)
			for step: Vector2i in [
				Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
			]:
				var x: int = cell % n + step.x
				var y: int = cell / n + step.y
				var next: int = y * n + x
				if x < 0 or y < 0 or x >= n or y >= n or seen[next] == 1:
					continue
				if r.ground[next] == kind and MapFeatures.is_crossing(r, next):
					seen[next] = 1
					todo.append(next)
		out.append(run)
	return out


## Whether `y0` starts the centre band of a map `n` tiles wide: its own half-turn mirror.
func _own(y0: int, n: int) -> bool:
	var width: int = _preset.bridge_width
	width -= (n - width) % 2
	return y0 * 2 == n - width


## An `n` x `n` low grass map with a river two columns wide down columns n/2 - 1 and n/2.
func _river(n: int) -> MapGen.Result:
	var r: MapGen.Result = MapGen.Result.new()
	r.cols = n
	r.levels.resize(n * n)
	r.levels.fill(MapRelief.LOW)
	r.water.resize(n * n)
	r.ground.resize(n * n)
	r.ground.fill(MapFeatures.GRASS)
	for y: int in n:
		for x: int in [n / 2 - 1, n / 2]:
			r.water[y * n + x] = 1
			r.ground[y * n + x] = MapFeatures.WATER
	return r


func _copy(r: MapGen.Result) -> MapGen.Result:
	var c: MapGen.Result = MapGen.Result.new()
	c.cols = r.cols
	c.ground = r.ground.duplicate()
	c.water = r.water.duplicate()
	c.levels = r.levels.duplicate()
	return c
