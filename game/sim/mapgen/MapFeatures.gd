class_name MapFeatures
extends RefCounted
## The features of the map generator (ADR 0055 sections 7 and 12): the two starts, bridges and fords
## over the river, woods and hamlets, then ore fields (safe and contested, equal by ground distance;
## each one seat's, the first start's by the straight sum and by ground distance, and its mirror the
## second's, at least the rules' `ore_kind_gap_tiles` apart: ADR 0061 section 2 as amended
## 2026-12-01). They are written into the ground grid (one ASCII symbol of the standard terrain per
## cell) through `MapSym`, so both halves stay exact images. Roads are decoration the terrain set
## has no symbol for, so none are made.

const GRASS: int = 46  # "."
const SAND: int = 58  # ":"
const WOODS: int = 94  # "^"
const ROCK: int = 35  # "#"
const WATER: int = 126  # "~"
const HOUSE: int = 72  # "H"
const ORE: int = 111  # "o"
const BRIDGE: int = 61  # "="
## Free tiles kept round the buildable square of a start, and round an ore field.
const _KEEP: int = 2


## Fills `r.ground`, `r.ore_kind` and `r.starts` from the landforms already in `r`. `gap` is the
## least gap, in empty tiles, between the two seats' fields (`MapCheck.gap_of`).
static func apply(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rng: DetRandom,
	terrain: TerrainSetDef,
	budget: MapBudget,
	gap: int
) -> void:
	var size: int = r.cols
	if not budget.charge(size * size * 8):
		return
	r.ground.resize(size * size)
	r.ore_kind.resize(size * size)
	for cell: int in size * size:
		r.ground[cell] = WATER if r.water[cell] == 1 else GRASS
	r.starts = starts(preset, size)
	for n: int in preset.bridge_count + preset.ford_count:
		_cross(r, preset, rng, BRIDGE if n < preset.bridge_count else SAND)
	for _wood: int in preset.wood_clusters:
		_scatter(r, preset, rng, preset.wood_reach, preset.wood_draws, 1, WOODS)
	for _hamlet: int in preset.hamlet_count:
		_scatter(r, preset, rng, 2, preset.hamlet_max, preset.hamlet_min, HOUSE)
	# Ore last (B11b): its distances are measured over the woods and houses, as MapCheck measures
	# them, so no tree or house can push a safe field past `ore_safe_dist` afterwards.
	var top: PackedByteArray = MapRelief.derive(r.levels, size, size)
	var walk: PackedByteArray = MapCheck.walk(r, top, terrain, World.MoveClass.TRACKED)
	var from_a: PackedInt32Array = MapCheck.distance(walk, size, r.starts[0])
	var from_b: PackedInt32Array = MapCheck.distance(walk, size, r.starts[1])
	var second: PackedInt32Array = PackedInt32Array()  # The second seat's ore cells so far.
	for n: int in preset.ore_safe + preset.ore_contested:
		_ore(r, preset, rng, from_a, from_b, n < preset.ore_safe, gap, second)


## The two start tiles: `start_inset` from a corner of the anti-diagonal, partners of each other.
static func starts(preset: MapGenPresetDef, size: int) -> PackedInt32Array:
	var first: int = (size - 1 - preset.start_inset) * size + preset.start_inset
	return PackedInt32Array([first, MapSym.partner(first, size, size, preset.symmetry)])


## A crossing of `symbol` (bridge or ford): `bridge_width` rows of water made into deck, from the
## dry cell before the first wet one to the dry cell after the last, all on low ground. Its mirror
## is written with it. Twelve draws of the rows; none that fit leaves the river whole.
static func _cross(r: MapGen.Result, preset: MapGenPresetDef, rng: DetRandom, symbol: int) -> void:
	var size: int = r.cols
	var width: int = preset.bridge_width
	for _try: int in 12:
		var y0: int = rng.next_int(size - width + 1)
		var seen: PackedInt32Array = r.crossings
		var near: bool = false
		for row: int in seen:
			near = near or absi(row - y0) < preset.crossing_gap
		var lo: int = size
		var hi: int = -1
		for y: int in range(y0, y0 + width):
			for x: int in size:
				if r.water[y * size + x] == 1:
					lo = mini(lo, x)
					hi = maxi(hi, x)
		if near or hi < 0 or lo < 1 or hi >= size - 1:
			continue
		var fits: bool = true
		for y: int in range(y0, y0 + width):
			for x: int in range(lo - 1, hi + 2):
				fits = fits and r.levels[y * size + x] == MapRelief.LOW
			fits = fits and r.water[y * size + lo - 1] + r.water[y * size + hi + 1] == 0
		if not fits:
			continue
		for y: int in range(y0, y0 + width):
			for x: int in range(lo, hi + 1):
				if r.water[y * size + x] == 1:
					MapSym.set_byte(r.ground, size, size, preset.symmetry, x, y, symbol)
		r.crossings.append(y0)
		if preset.symmetry == MapRelief.SYM_HALF_TURN:
			r.crossings.append(size - width - y0)
		return


## One ore field of `ore_w` by `ore_h`, with its mirror. `safe` ones lie within `ore_safe_dist` of
## the first start and nearer it than the second; the others between that and `ore_far_dist`. The
## ground distance of a field is its nearest tile's. A safe field is drawn near the first start
## (ground distance is at least ten per tile of straight reach), a contested one anywhere. A field
## needs free ground all round it (so no ore stands in ring 1 behind a raised cell) and must miss
## its own mirror. It is the first start's by the straight sum of its cells (`MapCheck.seat_of`,
## the rule the load reads) as well as by ground distance, and it keeps `gap` empty tiles from its
## own mirror and from the second seat's cells so far (`second`, which takes the mirror). Up to
## `ore_tries` draws.
@warning_ignore("integer_division")
static func _ore(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rng: DetRandom,
	from_a: PackedInt32Array,
	from_b: PackedInt32Array,
	safe: bool,
	gap: int,
	second: PackedInt32Array
) -> void:
	var size: int = r.cols
	var w: int = preset.ore_w
	var h: int = preset.ore_h
	var oil_or_gas: int = rng.next_int(2) + 1
	var reach: int = preset.ore_safe_dist / 10 if safe else size
	var home_x: int = r.starts[0] % size
	var home_y: int = r.starts[0] / size
	# A draw's block and its mirror, refilled at each try that reaches the seat check.
	var block: PackedInt32Array = PackedInt32Array()
	var mirror: PackedInt32Array = PackedInt32Array()
	block.resize(w * h)
	mirror.resize(w * h)
	for _try: int in preset.ore_tries:
		var x: int = clampi(home_x + rng.next_int(2 * reach + 1) - reach, 0, size - w)
		var y: int = clampi(home_y + rng.next_int(2 * reach + 1) - reach, 0, size - h)
		var near: int = MapCheck.nearest(from_a, size, x, y, w, h)
		var other: int = MapCheck.nearest(from_b, size, x, y, w, h)
		var in_range: bool = near <= preset.ore_safe_dist if safe else near > preset.ore_safe_dist
		if near < 0 or near >= other or not in_range or near > preset.ore_far_dist:
			continue
		if not _free(r, preset, x, y, w, h):
			continue
		var at: int = 0
		for by: int in range(y, y + h):
			for bx: int in range(x, x + w):
				block[at] = by * size + bx
				mirror[at] = MapSym.partner(by * size + bx, size, size, preset.symmetry)
				at += 1
		if MapCheck.seat_of(block, size, r.starts) != 0:
			continue
		if MapCheck.closer_than(block, mirror, size, gap):
			continue
		if MapCheck.closer_than(block, second, size, gap):
			continue
		for by: int in range(y, y + h):
			for bx: int in range(x, x + w):
				MapSym.set_byte(r.ground, size, size, preset.symmetry, bx, by, ORE)
				MapSym.set_byte(r.ore_kind, size, size, preset.symmetry, bx, by, oil_or_gas)
		second.append_array(mirror)
		return


## Whether the block and a ring of `_KEEP` free tiles round it is clear, and its mirror misses it.
@warning_ignore("integer_division")
static func _free(
	r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int, w: int, h: int
) -> bool:
	var size: int = r.cols
	if x < 1 or y < 1 or x + w >= size or y + h >= size:
		return false
	for by: int in range(y - 1, y + h + 1):
		for bx: int in range(x - 1, x + w + 1):
			if not clear(r, preset, bx, by):
				return false
			var other: int = MapSym.partner(by * size + bx, size, size, preset.symmetry)
			if other % size >= x - 1 and other % size <= x + w and other / size >= y - 1:
				if other / size <= y + h:
					return false
	return true


## Scatters up to `draws` cells of `symbol` over a square of `reach` each way round a random tile;
## kept (with their mirrors) when at least `least` found clear ground.
static func _scatter(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rng: DetRandom,
	reach: int,
	draws: int,
	least: int,
	symbol: int
) -> void:
	var size: int = r.cols
	var cx: int = rng.next_int(size)
	var cy: int = rng.next_int(size)
	var cells: PackedInt32Array = PackedInt32Array()
	for _draw: int in draws:
		var x: int = cx + rng.next_int(2 * reach + 1) - reach
		var y: int = cy + rng.next_int(2 * reach + 1) - reach
		if x >= 0 and y >= 0 and x < size and y < size and clear(r, preset, x, y):
			if cells.find(y * size + x) < 0:
				cells.append(y * size + x)
	if len(cells) < least:
		return
	for cell: int in cells:
		r.ground[cell] = symbol
		r.ground[MapSym.partner(cell, size, size, preset.symmetry)] = symbol


## Whether (x, y) is plain low grass outside the buildable squares of both starts and their keep.
@warning_ignore("integer_division")
static func clear(r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int) -> bool:
	var size: int = r.cols
	if r.ground[y * size + x] != GRASS or r.levels[y * size + x] != MapRelief.LOW:
		return false
	for start: int in r.starts:
		var reach: int = preset.build_reach + _KEEP
		if absi(x - start % size) <= reach and absi(y - start / size) <= reach:
			return false
	return true
