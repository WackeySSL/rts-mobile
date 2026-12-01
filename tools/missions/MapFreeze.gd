extends RefCounted
## Freezes a generated map into a `MapDef` file for hand editing (ADR 0056 section 12, plan row
## P713; docs/MISSION_AUTHORING.md). A developer tool: never shipped (every export preset excludes
## `tools/missions/`), never run in CI. The frozen file is a plain `MapDef` (ground rows, heights,
## field kinds, the preset's symmetry, relief on), so it no longer depends on `MapGen.VERSION`.
##
## The map is the one the skirmish screen makes from the same map code: `GeneratedMatch`'s preset
## and terrain set, the `DetRng` stream `STREAM_MAPGEN` of the seed, and the rules of `rules_path`
## for the checks.

const RULES_PATH: String = "res://data/rules.tres"


## The generated map of landscape `type`, `map_seed` and `size` tiles a side as a `MapDef`, or
## null when the spec is refused or the generator made no map.
static func freeze(
	type: StringName, map_seed: int, size: int, rules_path: String = RULES_PATH
) -> MapDef:
	var spec: MapSpec = MapGen.spec_for(map_seed, type, size)
	if not GeneratedMatch.problems(spec).is_empty():
		return null
	var preset: MapGenPresetDef = GeneratedMatch.preset_of(type)
	var terrain: TerrainSetDef = load(GeneratedMatch.TERRAIN_PATH) as TerrainSetDef
	var rules: RulesDef = load(rules_path) as RulesDef
	var rng: DetRandom = DetRng.create(map_seed, DetRandom.STREAM_MAPGEN)
	var made: MapGen.Result = MapGen.generate(spec, preset, rng, terrain, rules)
	if not made.ok:
		return null
	return MapCheck.map_of(made, preset, terrain)


## Writes `map` to `path` (a `res://` or absolute `.tres` path); returns the ResourceSaver's error.
static func save(map: MapDef, path: String) -> Error:
	return ResourceSaver.save(map, path)
