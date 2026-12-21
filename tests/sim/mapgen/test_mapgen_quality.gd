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
## to hide. Measured by `_sample_count` at MapGen.VERSION 16 (row WOOD3: rock growth and
## the repair go; nothing wrote rock any more, so 26 stands; 26 at 15, row 256, ADR 0071: woods,
## so the rock edge defects go; 156 at version 14, row 247; 162 at 13, row 155; 199 at 12, 348 at
## 11) with the kit at
## res://assets/art/terrain/kit.tres.
const PINNED_FALLBACKS: Dictionary[String, int] = {"ground": 26, "ramps": 0, "props": 0}

## The digest of each of the 90 maps (type, size, then seed order of `_digest_seed`), by
## `MapGen.VERSION`: a version bump has no row until the table is re-pinned, and fails.
const PINNED_DIGESTS: Dictionary[int, Array] = {
	14:
	[
		2196024110,
		1109964600,
		1881091119,
		132038031,
		1568686398,
		2911201156,
		1655648639,
		121171592,
		3953537824,
		3307985538,
		3468117047,
		930733849,
		2379539601,
		2275715,
		652570728,
		3562346263,
		1128299115,
		2853538801,
		864057947,
		4259091422,
		651498780,
		2717199209,
		212956168,
		3385819103,
		2901531950,
		2631784950,
		2569555915,
		2663163422,
		308962009,
		746334269,
		853578214,
		2989723376,
		897524680,
		1982815210,
		2428511706,
		259839788,
		3254275490,
		2862412230,
		3064058320,
		2423836826,
		1532267769,
		4097613795,
		1387462219,
		653568455,
		4270761633,
		4244524789,
		2417337165,
		3214702277,
		1281176717,
		1526389229,
		2924834741,
		3700958315,
		2300307175,
		53255153,
		3274307043,
		69946963,
		1295319649,
		2652563347,
		995203869,
		1815691947,
		1141897982,
		1605451272,
		2177928721,
		2192651812,
		2929258688,
		1379509380,
		3866702143,
		1803048566,
		121883505,
		3096292259,
		3589846554,
		1854053080,
		1602598093,
		3538126758,
		2795833855,
		177214180,
		1157824011,
		160797834,
		3013195029,
		1225955095,
		4100501273,
		462320899,
		4134727302,
		3456793670,
		579164257,
		3080585808,
		1033160760,
		2054632392,
		4154319159,
		2461581392,
	],
	15:
	[
		2196024110,
		1109964600,
		129256232,
		132038031,
		1585066952,
		2385371871,
		1655648639,
		121171592,
		3953537824,
		2736434738,
		654943025,
		93399783,
		2379539601,
		250672787,
		3106281564,
		393412348,
		1128299115,
		2853538801,
		3132553489,
		1039312574,
		1867525460,
		2887162478,
		3423893441,
		2963030292,
		2234236501,
		1010970854,
		2569555915,
		2663163422,
		3717578823,
		3192290638,
		853578214,
		2789784922,
		2192884674,
		16864814,
		4218400174,
		259839788,
		618491734,
		2319882844,
		3064058320,
		2423836826,
		793232977,
		3497275389,
		1991409591,
		1477160173,
		2280149509,
		238459847,
		2417337165,
		3214702277,
		2874732769,
		2721638315,
		1950411981,
		3700958315,
		45032221,
		377108051,
		646082111,
		2869400145,
		608559673,
		2652563347,
		3968484513,
		1815691947,
		3030557710,
		1605451272,
		1386140609,
		2192651812,
		2929258688,
		2981145442,
		3866702143,
		1803048566,
		966909180,
		2701515927,
		3589846554,
		2748013807,
		3842668007,
		1744511477,
		1472125905,
		2419944947,
		1157824011,
		1552951580,
		3013195029,
		2854953159,
		2266284551,
		2464614211,
		2905747625,
		971390654,
		579164257,
		3080585808,
		3162239494,
		1556647072,
		3622336379,
		3536264364,
	],
	16:
	[
		2196024110,
		1109964600,
		129256232,
		132038031,
		1585066952,
		2385371871,
		1655648639,
		121171592,
		3953537824,
		2736434738,
		654943025,
		93399783,
		2379539601,
		250672787,
		3106281564,
		393412348,
		1128299115,
		2853538801,
		3132553489,
		1039312574,
		1867525460,
		2887162478,
		3423893441,
		2963030292,
		2234236501,
		1010970854,
		2569555915,
		2663163422,
		3717578823,
		3192290638,
		853578214,
		2789784922,
		2192884674,
		16864814,
		4218400174,
		259839788,
		618491734,
		2319882844,
		3064058320,
		2423836826,
		793232977,
		3497275389,
		1991409591,
		1477160173,
		2280149509,
		238459847,
		2417337165,
		3214702277,
		2874732769,
		2721638315,
		1950411981,
		3700958315,
		45032221,
		377108051,
		646082111,
		2869400145,
		608559673,
		2652563347,
		3968484513,
		1815691947,
		3030557710,
		1605451272,
		1386140609,
		2192651812,
		2929258688,
		2981145442,
		3866702143,
		1803048566,
		966909180,
		2701515927,
		3589846554,
		2748013807,
		3842668007,
		1744511477,
		1472125905,
		2419944947,
		1157824011,
		1552951580,
		3013195029,
		2854953159,
		2266284551,
		2464614211,
		2905747625,
		971390654,
		579164257,
		3080585808,
		3162239494,
		1556647072,
		3622336379,
		3536264364,
	],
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
