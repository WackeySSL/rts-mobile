class_name MapNoise
extends RefCounted
## Integer building blocks of the map generator (ADR 0055 section 12): value noise from a lattice
## of DetRandom ints, a threshold, majority smoothing, and opening and closing by one cell. A mask
## is one byte per cell (0 or 1), a field one int (0..VALUE_MAX). Every pass charges the
## MapBudget first; one that does not fit returns its input (an empty grid for the first two).
## All kernels are 3 x 3 and symmetric, so a mask that is symmetric under the transpose or the
## half turn stays so.

const VALUE_MAX: int = 1000

## Bilinear value noise: lattice points `step` tiles apart hold `rng` ints in 0..VALUE_MAX
## (drawn row by row), and each cell blends its four corners in integers.
@warning_ignore("integer_division")
static func value_field(
	rng: DetRandom, cols: int, rows: int, step: int, budget: MapBudget
) -> PackedInt32Array:
	var lat_cols: int = (cols - 1) / step + 2
	var lat_rows: int = (rows - 1) / step + 2
	var out: PackedInt32Array = PackedInt32Array()
	if not budget.charge(lat_cols * lat_rows + cols * rows):
		return out
	var lattice: PackedInt32Array = PackedInt32Array()
	lattice.resize(lat_cols * lat_rows)
	for i: int in lattice.size():
		lattice[i] = rng.next_int(VALUE_MAX + 1)
	out.resize(cols * rows)
	for y: int in rows:
		var row0: int = (y / step) * lat_cols
		var fy: int = y % step
		for x: int in cols:
			var i: int = row0 + x / step
			var fx: int = x % step
			var top: int = lattice[i] * (step - fx) + lattice[i + 1] * fx
			var bottom: int = lattice[i + lat_cols] * (step - fx) + lattice[i + lat_cols + 1] * fx
			out[y * cols + x] = (top * (step - fy) + bottom * fy) / (step * step)
	return out


## 1 where the field is at or above `level`, else 0.
static func threshold(field: PackedInt32Array, level: int, budget: MapBudget) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	if not budget.charge(field.size()):
		return out
	out.resize(field.size())
	for i: int in field.size():
		if field[i] >= level:
			out[i] = 1
	return out


## One majority pass: a cell is 1 when more than half of the in-map cells of its 3 x 3 window
## are 1 (the cell counts itself).
static func smooth(
	mask: PackedByteArray, cols: int, rows: int, budget: MapBudget
) -> PackedByteArray:
	if not budget.charge(mask.size()):
		return mask
	var out: PackedByteArray = mask.duplicate()
	for y: int in rows:
		for x: int in cols:
			var ones: int = 0
			var seen: int = 0
			for ny: int in range(maxi(y - 1, 0), mini(y + 2, rows)):
				for nx: int in range(maxi(x - 1, 0), mini(x + 2, cols)):
					ones += mask[ny * cols + nx]
					seen += 1
			out[y * cols + x] = 1 if ones * 2 > seen else 0
	return out


## Erosion (`grow` false: a cell stays 1 only when its whole in-map window is 1) or dilation
## (`grow` true: a cell becomes 1 when any in-map window cell is). Cells outside the map are
## ignored, so the border is no special case.
static func morph(
	mask: PackedByteArray, cols: int, rows: int, grow: bool, budget: MapBudget
) -> PackedByteArray:
	if not budget.charge(mask.size()):
		return mask
	var out: PackedByteArray = mask.duplicate()
	var hit: int = 1 if grow else 0
	for y: int in rows:
		for x: int in cols:
			var value: int = 1 - hit
			for ny: int in range(maxi(y - 1, 0), mini(y + 2, rows)):
				for nx: int in range(maxi(x - 1, 0), mini(x + 2, cols)):
					if mask[ny * cols + nx] == hit:
						value = hit
			out[y * cols + x] = value
	return out


## Opening (erode, then dilate): removes every feature thinner than 3 cells.
static func open(mask: PackedByteArray, cols: int, rows: int, budget: MapBudget) -> PackedByteArray:
	return morph(morph(mask, cols, rows, false, budget), cols, rows, true, budget)


## Closing (dilate, then erode): fills every hole and gap thinner than 3 cells.
static func close(
	mask: PackedByteArray, cols: int, rows: int, budget: MapBudget
) -> PackedByteArray:
	return morph(morph(mask, cols, rows, true, budget), cols, rows, false, budget)


## A 32-bit FNV-1a digest of the bytes, for pinning (every product stays below 2^57).
static func digest_bytes(bytes: PackedByteArray) -> int:
	var h: int = 2166136261
	for b: int in bytes:
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


## The same digest over an int field, each value as two bytes (a field holds 0..65535).
static func digest_ints(values: PackedInt32Array) -> int:
	var h: int = 2166136261
	for v: int in values:
		h = ((h ^ (v & 0xFF)) * 16777619) & 0xFFFFFFFF
		h = ((h ^ (v >> 8)) * 16777619) & 0xFFFFFFFF
	return h
