extends SceneTree
## The entry point of scripts/run-mapgen-quality.sh (plan row P696 part b): the generator's quality
## sweep. For each landscape type and size, seeds 1 to N each make a map with the preset's own
## symmetry; one record per map goes in the report JSON: the spec, whether the fallback recipe was
## built, the problems `MapCheck` and `MapDef.validate` found, whether the grids are symmetric,
## the kit fallbacks (`support/kit_fallbacks.gd`: ground edges, ramps, props), the outline misses,
## the cell visits against the preset's budget and the re-rolls. It REPORTS only: the verdict is
## scripts/ci/mapgen-quality-report.py's. No autoload is touched (`DetRandom.create` is static), so
## it runs as `-s`.
##
## Run: godot --headless --path . -s res://tests/sim/mapgen/run_mapgen_quality.gd -- --report PATH
##      [--types a,b] [--sizes 48,56] [--seeds N]   (PATH is absolute)
## Output: lines that start with "mapgen-quality: ", the last "mapgen-quality: OK, K maps" (exit 0);
## exit 2 for a bad argument. Never run in a session beyond a tiny argument (CLAUDE.md, Token
## budget); the full sweep is `.github/workflows/mapgen-quality.yml`.

const KitFallbacks: GDScript = preload("res://tests/sim/mapgen/support/kit_fallbacks.gd")
const PREFIX: String = "mapgen-quality: "
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]
const SIZES: Array[int] = [48, 56, 64]
const SEEDS: int = 200


func _init() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var types: Array[String] = TYPES.duplicate()
	var sizes: Array[int] = SIZES.duplicate()
	var seeds: int = SEEDS
	var report_path: String = ""
	for index: int in range(0, args.size(), 2):
		var value: String = args[index + 1] if index + 1 < args.size() else ""
		if args[index] == "--seeds" and value.is_valid_int() and int(value) > 0:
			seeds = int(value)
		elif args[index] == "--report" and value.is_absolute_path():
			report_path = value
		elif args[index] == "--types" and _all_in(value.split(","), TYPES):
			types.assign(Array(value.split(",")))
		elif args[index] == "--sizes" and _all_in(value.split(","), ["48", "56", "64"]):
			sizes.clear()
			for size: String in value.split(","):
				sizes.append(int(size))
		else:
			printerr(
				(
					"%sbad argument '%s' (--report PATH [--types a,b] [--sizes 48,56] [--seeds N])"
					% [PREFIX, args[index]]
				)
			)
			return 2
	if report_path.is_empty():
		printerr(PREFIX + "--report PATH is required")
		return 2
	var terrain: TerrainSetDef = load("res://data/terrain/standard.tres")
	var rules: RulesDef = load("res://data/rules.tres")
	var kit: TerrainKitDef = KitFallbacks.kit()
	var maps: Array[Dictionary] = []
	for type: String in types:
		var preset: MapGenPresetDef = load("res://data/mapgen/%s.tres" % type)
		for size: int in sizes:
			for map_seed: int in range(1, seeds + 1):
				maps.append(_record(preset, size, map_seed, terrain, rules, kit))
			print("%s%s %d: %d maps" % [PREFIX, type, size, seeds])
	var report: Dictionary = {
		"version": MapGen.VERSION,
		"commit": OS.get_environment("GITHUB_SHA"),
		"maps": maps,
	}
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	if file == null:
		printerr("%scannot write %s" % [PREFIX, report_path])
		return 1
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("%sOK, %d maps" % [PREFIX, maps.size()])
	return 0


func _all_in(values: PackedStringArray, allowed: Array) -> bool:
	for value: String in values:
		if not allowed.has(value):
			return false
	return not values.is_empty()


func _record(
	preset: MapGenPresetDef,
	size: int,
	map_seed: int,
	terrain: TerrainSetDef,
	rules: RulesDef,
	kit: TerrainKitDef
) -> Dictionary:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	var rng: DetRandom = DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN)
	var result: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, rules)
	var record: Dictionary = {
		"type": String(preset.id),
		"size": size,
		"seed": map_seed,
		"ok": result.ok,
		"fallback": result.fallback,
		"outline_misses": result.outline_misses,
		"visits": result.visits,
		"budget": preset.visit_budget,
		"rerolls": maxi(result.attempts - 1, 0),
		"problems": [],
		"symmetric": false,
		"kit": {"ground": 0, "ramps": 0, "props": 0},
	}
	if not result.ok:
		record["problems"] = Array(result.problems)
		return record
	var map: MapDef = MapCheck.map_of(result, preset, terrain)
	record["problems"] = Array(map.validate(rules, result.starts))
	var symmetric: bool = true
	for grid: PackedByteArray in [result.ground, result.levels, result.ore_kind]:
		symmetric = symmetric and MapSym.is_symmetric(grid, size, size, preset.symmetry)
	record["symmetric"] = symmetric
	record["kit"] = KitFallbacks.count(result, terrain, kit, preset.symmetry)
	return record
