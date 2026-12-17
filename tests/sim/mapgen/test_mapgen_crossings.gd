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

var _preset: MapGenPresetDef
var _maps: Array[MapGen.Result] = []
var _tags: Array[String] = []


func before() -> void:
	_preset = load("res://data/mapgen/map_2.tres") as MapGenPresetDef
	var terrain: TerrainSetDef = load("res://data/terrain/standard.tres")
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
	assert_int(_preset.crossing_yard).is_greater(0)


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


func _copy(r: MapGen.Result) -> MapGen.Result:
	var c: MapGen.Result = MapGen.Result.new()
	c.cols = r.cols
	c.ground = r.ground.duplicate()
	c.water = r.water.duplicate()
	c.levels = r.levels.duplicate()
	return c
