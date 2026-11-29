extends RefCounted
## A generated map as a MapDef for the generator's tests (ADR 0055 section 12): the water mask as
## `~` rows on the standard terrain set, the authored levels as the height layer. Not a suite.

const TERRAIN_PATH: String = "res://data/terrain/standard.tres"
const TYPES: Array[String] = ["kestrel_flats", "map_2", "map_3"]


static func run(preset: MapGenPresetDef, size: int, map_seed: int) -> MapGen.Result:
	var spec: MapSpec = MapGen.spec_for(map_seed, preset.id, size)
	return MapGen.generate(spec, preset, DetRandom.create(map_seed, DetRandom.STREAM_MAPGEN))


static func map_of(result: MapGen.Result, symmetry: int) -> MapDef:
	var made: MapDef = MapDef.new()
	made.terrain = load(TERRAIN_PATH) as TerrainSetDef
	var rows: PackedStringArray = PackedStringArray()
	var heights: PackedStringArray = PackedStringArray()
	var chars: String = "0r1"
	for y: int in result.rows:
		var row: String = ""
		var line: String = ""
		for x: int in result.cols:
			var cell: int = y * result.cols + x
			row += "~" if result.water[cell] == 1 else "."
			line += chars[result.levels[cell]]
		rows.append(row)
		heights.append(line)
	made.rows = rows
	made.heights = heights
	made.relief = true
	made.symmetry = symmetry
	return made
