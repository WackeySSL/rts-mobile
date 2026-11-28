extends RefCounted
## Maps for the relief tests (plan row P681, ADR 0055): a MapDef on the standard terrain set from
## rows and heights given as text, and the 12 x 12 plateau most cases start from. Not a test suite.
##
## The plateau: rows 0 to 5 high, rows 6 and 7 high but for a ramp three across and two long cut
## into the south edge (columns 5 to 7), rows 8 to 11 low.

const TERRAIN_PATH: String = "res://data/terrain/standard.tres"
const COLS: int = 12
const ROWS: int = 12
## No height layer: a typed empty array to pass where a literal `[]` is not accepted.
const NONE: Array[String] = []


static func plateau() -> Array[String]:
	var heights: Array[String] = []
	for _y: int in 6:
		heights.append("1".repeat(COLS))
	for _y: int in 2:
		heights.append("11111rrr1111")
	for _y: int in 4:
		heights.append("0".repeat(COLS))
	return heights


## `rows` lines of `cols` grass tiles.
static func grass(cols: int = COLS, rows: int = ROWS) -> Array[String]:
	var out: Array[String] = []
	for _y: int in rows:
		out.append(".".repeat(cols))
	return out


## `lines` with the character at (x, y) replaced.
static func put(lines: Array[String], x: int, y: int, char: String) -> Array[String]:
	var out: Array[String] = lines.duplicate()
	out[y] = out[y].left(x) + char + out[y].substr(x + 1)
	return out


static func map(
	rows: Array[String], heights: Array[String] = [], relief: bool = false, symmetry: int = 0
) -> MapDef:
	var made: MapDef = MapDef.new()
	made.terrain = load(TERRAIN_PATH) as TerrainSetDef
	made.rows = PackedStringArray(rows)
	made.heights = PackedStringArray(heights)
	made.relief = relief
	made.symmetry = symmetry
	return made


static func problems(rows: Array[String], heights: Array[String]) -> Array:
	return Array(map(rows, heights).validate())


static func flip_vertical(lines: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for y: int in range(lines.size() - 1, -1, -1):
		out.append(lines[y])
	return out


static func flip_horizontal(lines: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for line: String in lines:
		var flipped: String = ""
		for x: int in range(line.length() - 1, -1, -1):
			flipped += line[x]
		out.append(flipped)
	return out


static func transpose(lines: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for x: int in lines[0].length():
		var column: String = ""
		for line: String in lines:
			column += line[x]
		out.append(column)
	return out


static func count(levels: PackedByteArray, level: int) -> int:
	var found: int = 0
	for cell: int in levels.size():
		found += 1 if levels[cell] == level else 0
	return found


## The levels of heights laid on grass, with the cliffs derived.
static func derived(heights: Array[String]) -> PackedByteArray:
	var cols: int = heights[0].length()
	var rows: int = heights.size()
	var levels: PackedByteArray = MapRelief.levels(map(grass(cols, rows), heights))
	return MapRelief.derive(levels, cols, rows)
