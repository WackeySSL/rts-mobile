class_name MapLandforms
extends RefCounted
## The landforms of the map generator (ADR 0055 section 12): plateaus from the blob mask, raised
## quarter-disc corners and ridges, lakes and a river along the axis (water against a plateau gives
## a cliff into water), then the ramps (`MapRamps`). Every grid is written symmetrically
## (`MapSym`), so both halves are exact images. Every pass charges the budget first.

const _DX: Array[int] = [0, 1, 0, -1]
const _DY: Array[int] = [-1, 0, 1, 0]
## The 8 headings of a ridge that bends by 45 degrees, clockwise from north.
const _DX8: Array[int] = [0, 1, 1, 1, 0, -1, -1, -1]
const _DY8: Array[int] = [-1, -1, 0, 1, 1, 1, 0, -1]

## Builds the level grid and the water mask of a `size` by `size` map. `field` and `mask` are the
## symmetric noise and blob mask of the core. The result's `run()` has not been called: `MapGen`
## does that, so the budget decides.
@warning_ignore("integer_division")
static func build(
	preset: MapGenPresetDef,
	rng: DetRandom,
	field: PackedInt32Array,
	mask: PackedByteArray,
	size: int,
	budget: MapBudget
) -> MapRamps:
	var kind: int = preset.symmetry
	var cells: int = size * size
	var water: PackedByteArray = PackedByteArray()
	water.resize(cells)
	if not budget.charge(cells * 3):
		return MapRamps.make(PackedByteArray(), water, size, preset, rng, budget)
	for y: int in size:
		for x: int in size:
			var cell: int = y * size + x
			var wet: bool = field[cell] < preset.lake_level
			if preset.river_half > 0:
				var mid: int = ((x + y) / 2) * (size + 1)
				var half: int = preset.river_half + field[mid] * preset.river_wobble / 1000
				wet = wet or absi(x - y) <= half
			water[cell] = 1 if wet and not in_clear(preset, x, y, size) else 0
	MapSym.mirror_bytes(water, size, size, kind)
	water = MapNoise.open(water, size, size, budget)
	var high: PackedByteArray = mask.duplicate()
	for cell: int in cells:
		if not _open(preset, water, cell % size, cell / size, size):
			high[cell] = 0
	high = MapNoise.open(high, size, size, budget)
	var raise: int = preset.corner_raise
	var disc_end: int = cells if raise > 0 else 0  # No corners without a radius.
	for cell: int in disc_end:
		var x: int = cell % size
		var y: int = cell / size
		var reach: int = raise + field[cell] * preset.corner_wobble / 1000
		var far_x: int = size - 1 - x
		var far_y: int = size - 1 - y
		# A quarter disc round each axis corner, its radius wobbled by the noise (P694c).
		var disc: bool = x * x + y * y < reach * reach
		disc = disc or far_x * far_x + far_y * far_y < reach * reach
		if disc and _open(preset, water, x, y, size):
			high[cell] = 1
	for _ridge: int in preset.ridge_count:
		_ridge_walk(preset, rng, high, water, size)
	if preset.bank_gap > 0 and budget.charge(cells * 18):
		high = _bank_line(high, water, size)
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(cells)
	for cell: int in cells:
		levels[cell] = MapRelief.HIGH if high[cell] == 1 else MapRelief.LOW
	return MapRamps.make(levels, water, size, preset, rng, budget)


## Whether (x, y) lies in a start corner's clear ground (the Manhattan distance to the corner).
static func in_clear(preset: MapGenPresetDef, x: int, y: int, size: int) -> bool:
	return x + (size - 1 - y) < preset.start_clear or (size - 1 - x) + y < preset.start_clear


## Whether a cell may be raised: on the map, dry and out of the start corners.
static func _open(
	preset: MapGenPresetDef, water: PackedByteArray, x: int, y: int, size: int
) -> bool:
	return water[y * size + x] == 0 and not in_clear(preset, x, y, size)


## One ridge: a two-cell-wide strip walked from a random cell, turning now and then.
static func _ridge_walk(
	preset: MapGenPresetDef,
	rng: DetRandom,
	high: PackedByteArray,
	water: PackedByteArray,
	size: int
) -> void:
	var x: int = rng.next_int(size)
	var y: int = rng.next_int(size)
	var heading: int = rng.next_int(4)
	var eight: bool = preset.ridge_bend_45
	if eight:
		heading *= 2  # The same draw, on the 8 headings.
	var width: int = preset.ridge_width
	for step: int in preset.ridge_length:
		for dy: int in width:
			for dx: int in width:
				var rx: int = x + dx
				var ry: int = y + dy
				if rx < size and ry < size and _open(preset, water, rx, ry, size):
					if preset.ridge_shore_gap > 0 and _wet_beside(water, rx, ry, size):
						continue  # No ridge cell next to water (P125a).
					MapSym.set_byte(high, size, size, preset.symmetry, rx, ry, 1)
		if step % 4 == 3:
			var turn: int = rng.next_int(3)  # -1, 0 or +1 heading: a quarter turn, or 45 degrees.
			heading = (heading + (7 if eight else 3) + turn) % (8 if eight else 4)
		var sx: int = _DX8[heading] if eight else _DX[heading]
		var sy: int = _DY8[heading] if eight else _DY[heading]
		x = clampi(x + sx, 0, size - 1)
		y = clampi(y + sy, 0, size - 1)


## The bank line (P125a): a raised cell next to a dry low cell that touches water would leave a low
## strip one cell wide between the cliff and the water, too narrow for the outline pass to shape;
## such a cell is lowered. Read from the grid before the pass, so the result stays symmetric.
@warning_ignore("integer_division")
static func _bank_line(high: PackedByteArray, water: PackedByteArray, size: int) -> PackedByteArray:
	var out: PackedByteArray = high.duplicate()
	for cell: int in size * size:
		var x: int = cell % size
		var y: int = cell / size
		if high[cell] != 1 or _wet_beside(water, x, y, size):
			continue  # A cliff straight into the water stays.
		var faces: bool = false
		for ny: int in range(maxi(y - 1, 0), mini(y + 2, size)):
			for nx: int in range(maxi(x - 1, 0), mini(x + 2, size)):
				var next: int = ny * size + nx
				if high[next] == 0 and water[next] == 0 and _wet_beside(water, nx, ny, size):
					faces = true
		if faces:
			out[cell] = 0
	return out


## Whether a cell has water among its 8 neighbours.
static func _wet_beside(water: PackedByteArray, x: int, y: int, size: int) -> bool:
	for ny: int in range(maxi(y - 1, 0), mini(y + 2, size)):
		for nx: int in range(maxi(x - 1, 0), mini(x + 2, size)):
			if water[ny * size + nx] == 1:
				return true
	return false
