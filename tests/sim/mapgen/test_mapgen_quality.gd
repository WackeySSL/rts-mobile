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
const PINNED_FALLBACKS: Dictionary[String, int] = {"ground": 356, "ramps": 0, "props": 0}

## The digest of each of the 90 maps (type, size, then seed order of `_digest_seed`), by
## `MapGen.VERSION`: a version bump has no row until the table is re-pinned, and fails.
const PINNED_DIGESTS: Dictionary[int, Array] = {
	11:
	[
		3798850861,
		3840330922,
		1828611144,
		4091316204,
		4019466659,
		2414841365,
		493491740,
		512135957,
		1119782511,
		2312971399,
		3287599183,
		2981987595,
		913848811,
		2243299902,
		2165996534,
		85693149,
		36205835,
		927803507,
		3335198693,
		1481287819,
		652962390,
		3958651999,
		285151066,
		1035286289,
		3266475028,
		1558098152,
		2974163665,
		2785854958,
		1394859319,
		2995005870,
		1926067782,
		2106445362,
		4221717105,
		581656529,
		1304213551,
		2597931534,
		2731952873,
		2669775329,
		3438540845,
		4116223739,
		2306013937,
		3715635620,
		3486542277,
		3386258311,
		1516346649,
		2237126175,
		2606812048,
		3858777431,
		3342725543,
		3720890787,
		3735886123,
		4266553870,
		260630192,
		1713117901,
		3981149393,
		3016562189,
		117886071,
		1085162863,
		3463728917,
		1284362939,
		1722923129,
		1291231071,
		4094797521,
		3099341843,
		18130297,
		1669916113,
		3791884454,
		3411876801,
		4103757398,
		2652118552,
		3553480931,
		1528275344,
		171264143,
		3187866228,
		892907851,
		2745988540,
		2743984389,
		1873383078,
		2483280831,
		2112937577,
		2321615389,
		800283569,
		3136580137,
		440520949,
		3444009649,
		3772529914,
		1353447580,
		2634991090,
		2193546153,
		1524574492,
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
	var bytes: PackedByteArray = result.ground + result.levels + result.water + result.ore_kind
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
