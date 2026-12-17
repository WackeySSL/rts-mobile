class_name MapLandforms
extends RefCounted
## The landforms of the map generator (ADR 0055 section 12): plateaus from the blob mask, raised
## quarter-disc corners and ridges, lakes and a river along the axis (water against a plateau gives
## a cliff into water), then the ramps (`MapRamps`). Every grid is written symmetrically
## (`MapSym`), so both halves are exact images. Every pass charges the budget first.

const _DX: Array[int] = [0, 1, 0, -1]
const _DY: Array[int] = [-1, 0, 1, 0]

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
	var levels: PackedByteArray = PackedByteArray()
	levels.resize(cells)
	for cell: int in cells:
		levels[cell] = MapRelief.HIGH if high[cell] == 1 else MapRelief.LOW
	return MapRamps.make(levels, water, size, preset, rng, budget)


## Whether (x, y) lies in a start corner's clear ground (the Manhattan distance to the corner).
static func in_clear(preset: MapGenPresetDef, x: int, y: int, size: int) -> bool:
	return x + (size - 1 - y) < preset.start_clear or (size - 1 - x) + y < preset.start_clear


## Whether a cell may be raised: on the map, dry, out of the start corners and out of the
## crossing yard.
static func _open(
	preset: MapGenPresetDef, water: PackedByteArray, x: int, y: int, size: int
) -> bool:
	return (
		water[y * size + x] == 0
		and not in_clear(preset, x, y, size)
		and not in_yard(preset, x, y, size)
	)


## Whether (x, y) lies in the crossing yard (row 247): within `yard_for(size)` diagonal steps of the
## map centre along the river, and beside it (its widest reach and two cells of bank each side).
static func in_yard(preset: MapGenPresetDef, x: int, y: int, size: int) -> bool:
	var yard: int = preset.yard_for(size)
	if yard <= 0:
		return false
	var beside: int = preset.river_half + preset.river_wobble + preset.crossing_yard_bank
	return absi(x + y - (size - 1)) <= yard and absi(x - y) <= beside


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
	for step: int in preset.ridge_length:
		for dy: int in 2:
			for dx: int in 2:
				var rx: int = x + dx
				var ry: int = y + dy
				if rx < size and ry < size and _open(preset, water, rx, ry, size):
					MapSym.set_byte(high, size, size, preset.symmetry, rx, ry, 1)
		if step % 4 == 3:
			heading = (heading + 3 + rng.next_int(3)) % 4
		x = clampi(x + _DX[heading], 0, size - 1)
		y = clampi(y + _DY[heading], 0, size - 1)
