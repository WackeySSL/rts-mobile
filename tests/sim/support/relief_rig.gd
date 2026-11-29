extends RefCounted
## The crafted relief of the P683 suites (ADR 0055 section 11): a 40 x 40 map with one plateau, cols
## 22 to 35 and rows 22 to 36, that holds the enemy base of the AI rig, and three ways up:
## a straight ramp A (3 wide, 2 long, cols 26-28, rows 20-21, climbing south), an 8-wide ramp B
## (cols 20-21, rows 26-33, climbing east) and a corner ramp n (CORNER_NW, box cols 32-35 and rows
## 33-36, notch cols 32-33 and rows 33-34, depth 2) at the south-east corner. Not a test suite.
##
## The mouths (foot, top), as tiles: A (27, 19) (27, 22); B (19, 29) (22, 29); the corner's south
## arm (32, 37) (32, 34), east arm (36, 33) (33, 33) and nose (36, 37) (33, 34).

const SIDE: int = 40
const HQ_CELL: int = 7 * SIDE + 7

const A_FOOT: Vector2i = Vector2i(27, 19)
const A_TOP: Vector2i = Vector2i(27, 22)
const B_FOOT: Vector2i = Vector2i(19, 29)
const B_TOP: Vector2i = Vector2i(22, 29)
const SOUTH_FOOT: Vector2i = Vector2i(32, 37)
const SOUTH_TOP: Vector2i = Vector2i(32, 34)
const EAST_FOOT: Vector2i = Vector2i(36, 33)
const EAST_TOP: Vector2i = Vector2i(33, 33)
const NOSE_FOOT: Vector2i = Vector2i(36, 37)
const NOSE_TOP: Vector2i = Vector2i(33, 34)


## The crafted map as text, '0' low, '1' high, 'r' ramp.
static func crafted() -> Array[String]:
	var lines: Array[String] = blank(SIDE)
	fill(lines, Rect2i(22, 22, 14, 15), "1")
	fill(lines, Rect2i(26, 20, 3, 2), "r")
	fill(lines, Rect2i(20, 26, 2, 8), "r")
	fill(lines, Rect2i(34, 33, 2, 2), "r")
	fill(lines, Rect2i(32, 35, 4, 2), "r")
	return lines


## A `side` x `side` map of low ground.
static func blank(side: int) -> Array[String]:
	var lines: Array[String] = []
	for _y: int in side:
		lines.append("0".repeat(side))
	return lines


## Writes `char` over the cells of `box` in `lines`.
static func fill(lines: Array[String], box: Rect2i, char: String) -> void:
	for y: int in range(box.position.y, box.end.y):
		var line: String = lines[y]
		lines[y] = line.left(box.position.x) + char.repeat(box.size.x) + line.substr(box.end.x)


## The derived heights of `lines` (cliffs included), one byte a cell.
static func heights_of(lines: Array[String]) -> PackedByteArray:
	var cols: int = len(lines[0])
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(cols * lines.size())
	for y: int in lines.size():
		for x: int in cols:
			var char: String = lines[y][x]
			var level: int = MapRelief.LOW
			if char == "1":
				level = MapRelief.HIGH
			elif char == "r":
				level = MapRelief.RAMP
			levels[y * cols + x] = level
	return MapRelief.derive(levels, cols, lines.size())


## Gives `world` the relief of `lines`: its height layer, and move cost 0 on every cliff cell.
static func apply(world: World, lines: Array[String]) -> void:
	world.height = heights_of(lines)
	var cells: int = world.map_cols * world.map_rows
	for cell_at: int in cells:
		if world.height[cell_at] == MapRelief.CLIFF:
			for move_class: int in 4:
				world.move_cost[move_class * cells + cell_at] = 0


## The cell of tile `at`.
static func cell(at: Vector2i) -> int:
	return at.y * SIDE + at.x
