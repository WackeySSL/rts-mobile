class_name MapSym
extends RefCounted
## The symmetric writer (ADR 0055 sections 8 and 12). Cell (x, y) of a `cols * rows` grid has one
## partner: (y, x) under the transpose, (cols - 1 - x, rows - 1 - y) under the half turn. A cell
## on the axis is its own partner. The generator writes the canonical half (a cell whose index is
## not above its partner's) and mirrors it, so both halves are exact images, in a fixed order.
## The transpose needs a square grid.

## Index of the cell's partner.
@warning_ignore("integer_division")
static func partner(index: int, cols: int, rows: int, kind: int) -> int:
	var x: int = index % cols
	var y: int = index / cols
	if kind == MapRelief.SYM_TRANSPOSE:
		return x * cols + y
	return (rows - 1 - y) * cols + (cols - 1 - x)


## Writes `value` at (x, y) and at its partner.
static func set_byte(
	grid: PackedByteArray, cols: int, rows: int, kind: int, x: int, y: int, value: int
) -> void:
	var index: int = y * cols + x
	grid[index] = value
	grid[partner(index, cols, rows, kind)] = value


## Copies the canonical half of `grid` over the other half.
static func mirror_bytes(grid: PackedByteArray, cols: int, rows: int, kind: int) -> void:
	for index: int in cols * rows:
		var other: int = partner(index, cols, rows, kind)
		if other < index:
			grid[index] = grid[other]


## `mirror_bytes` for an int grid (the noise field).
static func mirror_ints(grid: PackedInt32Array, cols: int, rows: int, kind: int) -> void:
	for index: int in cols * rows:
		var other: int = partner(index, cols, rows, kind)
		if other < index:
			grid[index] = grid[other]


## True when every cell equals its partner.
static func is_symmetric(grid: PackedByteArray, cols: int, rows: int, kind: int) -> bool:
	for index: int in cols * rows:
		if grid[index] != grid[partner(index, cols, rows, kind)]:
			return false
	return true
