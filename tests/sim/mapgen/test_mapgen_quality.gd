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
## to hide. Measured by `_sample_count` at MapGen.VERSION 12 (row 154; 348 at version 11) with
## the kit at res://assets/art/terrain/kit.tres.
const PINNED_FALLBACKS: Dictionary[String, int] = {"ground": 199, "ramps": 0, "props": 0}

## The digest of each of the 90 maps (type, size, then seed order of `_digest_seed`), by
## `MapGen.VERSION`: a version bump has no row until the table is re-pinned, and fails.
const PINNED_DIGESTS: Dictionary[int, Array] = {
	12:
	[
		2196024110,
		1109964600,
		1440360731,
		4229951269,
		1568686398,
		1453993212,
		3034909805,
		121171592,
		2413963164,
		3307985538,
		3468117047,
		2309332880,
		2379539601,
		2275715,
		3330820392,
		3562346263,
		2992307955,
		2853538801,
		642868469,
		4259091422,
		651498780,
		1815918287,
		3791058456,
		2216845169,
		1787583368,
		2631784950,
		2569555915,
		2663163422,
		1512817317,
		2602004228,
		216244913,
		893708865,
		3180025002,
		4010445300,
		4283783208,
		552912677,
		3656503292,
		3854272575,
		361072976,
		125784094,
		1964780095,
		4124947975,
		979770377,
		132797601,
		32106133,
		3951031559,
		1748692652,
		3601386929,
		2330834593,
		1942394085,
		1782391447,
		1944253705,
		4259006368,
		885031571,
		3762881231,
		1891843667,
		1332685035,
		1755818181,
		1609992777,
		3273136105,
		1141897982,
		1605451272,
		4248607519,
		2939793424,
		2929258688,
		1379509380,
		3866702143,
		1803048566,
		2711625345,
		2733942703,
		3589846554,
		1854053080,
		1651071681,
		294138788,
		2795833855,
		1704219608,
		1157824011,
		160797834,
		3013195029,
		547605623,
		1658352491,
		3984046979,
		3812019281,
		3075770444,
		3226731817,
		1943893788,
		2053858142,
		2937974884,
		2642559349,
		4012026424,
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
