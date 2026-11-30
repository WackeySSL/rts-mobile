extends GdUnitTestSuite
## TEMPORARY (P125a attribution, not committed): the ratchet counts with R1 / R2 on and off.

const M: GDScript = preload("res://tests/sim/support/outline_measure.gd")
const SIZES: Array[int] = [48, 56, 64]
const SYMMETRIES: Array[int] = [MapRelief.SYM_TRANSPOSE, MapRelief.SYM_HALF_TURN]
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SEEDS_PER_CELL: int = 3
const EXTRA_SEEDS: int = 20
var _bank: int = 0
var _width: int = 2
var _bend: bool = false
var _guard: int = 0


func before_test() -> void:
	_bank = 0
	_width = 2
	_bend = false
	_guard = 0


func _def() -> MapOutlineDef:
	return load("res://data/mapgen/outline.tres")


func _terrain() -> TerrainSetDef:
	return load("res://data/terrain/standard.tres")


func _rules() -> RulesDef:
	return load("res://data/rules.tres")


func _preset(type: String, symmetry: int = -1) -> MapGenPresetDef:
	var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type).duplicate()
	if symmetry >= 0:
		preset.symmetry = symmetry
	preset.bank_gap = _bank
	preset.ridge_width = _width
	preset.ridge_bend_45 = _bend
	preset.ridge_shore_gap = _guard
	return preset


func _make(preset: MapGenPresetDef, size: int, map_seed: int, full: bool = true) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	if not full:
		return MapGen.generate(spec, preset, rng)
	return MapGen.generate(spec, preset, rng, _terrain(), _rules())


func _grid() -> Array[Array]:
	var out: Array[Array] = []
	for type: String in TYPES:
		for symmetry: int in SYMMETRIES:
			for size: int in SIZES:
				for n: int in SEEDS_PER_CELL:
					out.append([type, symmetry, size, 31 + n * 7919 + size * 13 + symmetry * 101])
		for n: int in EXTRA_SEEDS:
			out.append([type, -1, 64, 5000 + n * 31])
	return out


func _measure(tag: String) -> void:
	var def: MapOutlineDef = _def()
	var sums: Dictionary[String, int] = {}
	for entry: Array in _grid():
		var result: MapGen.Result = _make(_preset(entry[0], entry[1]), entry[2], entry[3])
		sums["attempts"] = sums.get("attempts", 0) + result.attempts
		if result.fallback:
			sums["fallback"] = sums.get("fallback", 0) + 1
			continue
		var size: int = result.cols
		var fixed: PackedByteArray = M.exempt(result)
		for kind: String in ["water", "raised", "rock"]:
			var grid: PackedByteArray = M.class_grid(kind, result)
			var outside: int = M.outside(grid, fixed, size)
			var broken: bool = outside > 0
			if kind != "rock":
				broken = broken or M.longest_run(grid, fixed, size) > def.run_max
				broken = broken or M.longest_stair(grid, fixed, size) > def.stair_max
			sums[kind + " maps"] = sums.get(kind + " maps", 0) + (1 if broken else 0)
			if kind == "rock":
				sums["rock outside"] = sums.get("rock outside", 0) + outside
			for blob: Dictionary in M.blobs(grid, fixed, size, def.square_leg):
				sums[kind + " squares"] = sums.get(kind + " squares", 0) + blob["square"]
				sums[kind + " turns"] = sums.get(kind + " turns", 0) + blob["turns"]
				if blob["cells"] < def.blob_cells:
					continue
				if blob["square"] > def.square_per_blob_max:
					sums[kind + " O4"] = sums.get(kind + " O4", 0) + 1
				if blob["turns"] * 1000 < def.turn_permille_min * blob["edges"]:
					sums[kind + " O5"] = sums.get(kind + " O5", 0) + 1
	print("ATTR %s %s" % [tag, str(sums)])


func test_width3_guard() -> void:
	_width = 3
	_guard = 1
	_measure("width3guard")
