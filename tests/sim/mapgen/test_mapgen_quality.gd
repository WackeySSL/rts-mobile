extends GdUnitTestSuite
## The second half of the generator's quality suite (plan row P696 part b, ADR 0055 section 12): a
## pinned kit-fallback count over a sample of maps, and per-version digests of 10 seeds per type
## and size. The first half (validity, symmetry, shape) is in test_mapgen_features.gd; the full
## sweep of 200 seeds per type and size runs in `.github/workflows/mapgen-quality.yml`
## (tests/sim/mapgen/run_mapgen_quality.gd), never in this suite.

const KitFallbacks: GDScript = preload("res://tests/sim/mapgen/support/kit_fallbacks.gd")
const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
## The sample of the fallback count: the grid of the first half, 3 types x 2 symmetries x 3 sizes
## x 3 seeds = 54 maps, the same seeds.
const SEEDS_PER_CELL: int = 3
## Seeds per type and size of the digest table: 3 x 3 x 10 = 90 maps.
const DIGEST_SEEDS: int = 10

## The kit fallbacks of the 54 sample maps: ground edges (a water or rock cell outside the 37
## patterns or without a piece), ramp cells without their wanted piece, props without a piece.
## The count is pinned, not gated at 0: a change that moves it is a decision, not a regression
## to hide. Measured by `_sample_count` at MapGen.VERSION 11 with the kit at
## res://assets/art/terrain/kit.tres.
const PINNED_FALLBACKS: Dictionary[String, int] = {"ground": 348, "ramps": 0, "props": 0}

## The digest of each of the 90 maps (type, size, then seed order of `_digest_seed`), by
## `MapGen.VERSION`: a version bump has no row until the table is re-pinned, and fails.
const PINNED_DIGESTS: Dictionary[int, Array] = {
	11:
	[
		1330137688,
		2081346007,
		1440360731,
		3647520335,
		1026301114,
		2040721076,
		3034909805,
		121171592,
		2413963164,
		183286318,
		3782256597,
		833961883,
		2379539601,
		4106024274,
		175288374,
		2742814587,
		3515119029,
		773496135,
		1420555045,
		2730779237,
		1748538750,
		1815918287,
		3791058456,
		2757719039,
		3672764716,
		2478193650,
		2867034731,
		144621878,
		643138653,
		1824150648,
		216244913,
		3401159113,
		517656248,
		210081570,
		997816072,
		1460059737,
		4133433042,
		2526067290,
		342522992,
		585002990,
		4257761029,
		252501882,
		3206863771,
		1552674049,
		1987273129,
		2655580831,
		2512161608,
		401960829,
		2332647599,
		3804221617,
		2446676629,
		3549970256,
		1237551854,
		2416506365,
		3573173431,
		1891843667,
		2033496433,
		2474761699,
		1684134517,
		210654591,
		918755020,
		3566308376,
		1473315128,
		1595728356,
		2929258688,
		1379509380,
		2824622371,
		1817310890,
		1667245437,
		3218999439,
		1765083381,
		1854053080,
		332495883,
		294138788,
		2795833855,
		177214180,
		1157824011,
		837048610,
		1046167805,
		3602198955,
		1658352491,
		2091700779,
		3812019281,
		2449823081,
		1495182605,
		1471115578,
		565914202,
		272622248,
		968978147,
		2705055680,
	]
}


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


func _sample_count() -> Dictionary[String, int]:
	var total: Dictionary[String, int] = {"ground": 0, "ramps": 0, "props": 0}
	var kit: TerrainKitDef = KitFallbacks.kit()
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				for n: int in SEEDS_PER_CELL:
					var map_seed: int = 34 + n * 7919 + size * 13 + symmetry * 101
					var preset: MapGenPresetDef = _preset(type, symmetry)
					var result: MapGen.Result = _make(preset, size, map_seed)
					var found: Dictionary[String, int] = KitFallbacks.count(
						result, _terrain(), kit, symmetry
					)
					for part: String in found:
						total[part] += found[part]
	return total


func test_the_kit_fallback_count_of_the_sample_is_pinned() -> void:
	var total: Dictionary[String, int] = _sample_count()
	assert_dict(total).is_equal(PINNED_FALLBACKS)


func _digest_seed(type_at: int, size: int, n: int) -> int:
	return 500 + type_at * 31 + size * 17 + n * 6151


## One number a map is pinned by: its ground, levels, water and ore kinds, chained.
func _digest(result: MapGen.Result) -> int:
	var bytes: PackedByteArray = (
		result.ground + result.levels + result.water + result.ore_kind + result.kept
	)
	bytes.append_array(result.starts.to_byte_array())
	return MapNoise.digest_bytes(bytes)


func test_the_map_digests_are_pinned_for_this_generator_version() -> void:
	(
		assert_bool(PINNED_DIGESTS.has(MapGen.VERSION))
		. override_failure_message(
			(
				"MapGen.VERSION is %d: pin the %d digests of this version in PINNED_DIGESTS"
				% [MapGen.VERSION, TYPES.size() * SIZES.size() * DIGEST_SEEDS]
			)
		)
		. is_true()
	)
	var seen: Array[int] = []
	for type_at: int in TYPES.size():
		var preset: MapGenPresetDef = _preset(TYPES[type_at])
		for size: int in SIZES:
			for n: int in DIGEST_SEEDS:
				var result: MapGen.Result = _make(preset, size, _digest_seed(type_at, size, n))
				assert_bool(result.ok).is_true()
				seen.append(_digest(result))
	assert_array(seen).is_equal(PINNED_DIGESTS.get(MapGen.VERSION, []))
