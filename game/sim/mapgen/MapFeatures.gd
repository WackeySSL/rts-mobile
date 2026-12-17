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
## Tiles round a crossing that woods and houses keep off (row 247): a wood at a bridge's end
## could shut it in, and a shut-in crossing became rock (`MapPockets`).
const CROSSING_APRON: int = 2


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
	# Row 247: a crossing joins ground a start reaches on both banks (else the pocket pass takes it
	# back), and the fords go first, the first of them on the centre band, so the bridges keep
	# their mirrored pairs off the centre.
	var reach: PackedInt32Array = PackedInt32Array()
	if preset.bridge_count + preset.ford_count > 0:
		if not budget.charge(size * size * 6):  # The heights, the walk, two distances, the max.
			return
		var flat: PackedByteArray = MapRelief.derive(r.levels, size, size)
		var open: PackedByteArray = MapCheck.walk(r, flat, terrain, World.MoveClass.TRACKED)
		reach = MapCheck.distance(open, size, r.starts[0])
		var other: PackedInt32Array = MapCheck.distance(open, size, r.starts[1])
		for cell: int in reach.size():
			reach[cell] = maxi(reach[cell], other[cell])
	for n: int in preset.ford_count + preset.bridge_count:
		if not budget.charge((size + 1) * size * preset.bridge_width):  # Every row, at most.
			return
		var kind: int = SAND if n < preset.ford_count else BRIDGE
		_cross(r, preset, rng, kind, reach, n == 0, kind == BRIDGE and preset.bridges_outward)
	var apron: int = (2 * CROSSING_APRON + 1) * (2 * CROSSING_APRON + 1)
	for _wood: int in preset.wood_clusters:
		if not r.crossings.is_empty() and not budget.charge(preset.wood_draws * apron):
			return
		_scatter(r, preset, rng, preset.wood_reach, preset.wood_draws, 1, WOODS)
	for _hamlet: int in preset.hamlet_count:
		if not r.crossings.is_empty() and not budget.charge(preset.hamlet_max * apron):
			return
		_scatter(r, preset, rng, 2, preset.hamlet_max, preset.hamlet_min, HOUSE)
	# Ore last (B11b): its distances are measured over the woods and houses, as MapCheck measures
	# them, so no tree or house can push a safe field past `ore_safe_dist` afterwards.
	var top: PackedByteArray = MapRelief.derive(r.levels, size, size)
	var walk: PackedByteArray = MapCheck.walk(r, top, terrain, World.MoveClass.TRACKED)
	var from_a: PackedInt32Array = MapCheck.distance(walk, size, r.starts[0])
	var from_b: PackedInt32Array = MapCheck.distance(walk, size, r.starts[1])
	var second: PackedInt32Array = PackedInt32Array()  # The second seat's ore cells so far.
	for n: int in preset.ore_safe + preset.ore_contested:
		if _ore(r, preset, rng, from_a, from_b, n < preset.ore_safe, gap, second, n == 0):
			# The home field cleared woods or houses: the ground distances are measured again.
			walk = MapCheck.walk(r, top, terrain, World.MoveClass.TRACKED)
			from_a = MapCheck.distance(walk, size, r.starts[0])
			from_b = MapCheck.distance(walk, size, r.starts[1])


## The two start tiles: `start_inset` from a corner of the anti-diagonal, partners of each other.
static func starts(preset: MapGenPresetDef, size: int) -> PackedInt32Array:
	var first: int = (size - 1 - preset.start_inset) * size + preset.start_inset
	return PackedInt32Array([first, MapSym.partner(first, size, size, preset.symmetry)])


## A crossing of `symbol` (bridge or ford): `bridge_width` rows of water made into deck, from the
## dry cell before the first wet one to the dry cell after the last, all on low ground, at least
## `crossing_gap` rows from every crossing so far. Its mirror is written with it. Under a half turn
## (row 247) a band nearer its own mirror than that is the centre crossing instead: one straight
## band that is its own mirror (a row narrower when the size and width differ in parity), so a
## crossing never overlaps its image. A transpose mirrors a row band to a column band across the
## same river cells, an X: only a half turn keeps crossings straight. Both ends of every row lie on
## ground `reach` (distances from either start, -1 for none) reaches. The rows are tried from one
## draw on (the centre band first when `centre`), every row once, so a crossing is laid wherever
## one fits; `outward` (row 251, the bridges) tries them from the map's edges in instead, the two
## ends in turn, so a bridge lies as far from the centre as it fits and the routes and fights
## spread along the river. False when none fits.
static func _cross(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rng: DetRandom,
	symbol: int,
	reach: PackedInt32Array,
	centre: bool,
	outward: bool = false
) -> bool:
	var size: int = r.cols
	var first: int = rng.next_int(size)
	for k: int in size + int(centre):
		var y0: int = (size - preset.bridge_width) / 2 if centre and k == 0 else (first + k) % size
		if outward:
			y0 = k / 2 if k % 2 == 0 else size - preset.bridge_width - k / 2
		var width: int = preset.bridge_width
		var own: bool = false  # The centre crossing: its own mirror.
		if preset.symmetry == MapRelief.SYM_HALF_TURN:
			own = absi(size - width - 2 * y0) < preset.crossing_gap
			if own:
				width -= (size - width) % 2
				y0 = (size - width) / 2
		if width < 1 or y0 + width > size:
			continue
		var near: bool = false
		var image: int = size - width - y0  # The mirror band's first row under a half turn.
		for row: int in r.crossings:
			near = near or absi(row - y0) < preset.crossing_gap
			if preset.symmetry == MapRelief.SYM_HALF_TURN and not own:
				near = near or absi(row - image) < preset.crossing_gap
		var span: Vector2i = Vector2i(-1, -1) if near else _span(r, y0, width, reach)
		if span.x < 0:
			continue
		for y: int in range(y0, y0 + width):
			for x: int in range(span.x, span.y + 1):
				if r.water[y * size + x] == 1:
					MapSym.set_byte(r.ground, size, size, preset.symmetry, x, y, symbol)
		r.crossings.append(y0)
		if preset.symmetry == MapRelief.SYM_HALF_TURN and not own:
			r.crossings.append(size - width - y0)
		return true
	return false


## The first and last wet column of rows `y0` to `y0 + width - 1`, when the band crosses the river
## from low dry ground that `reach` reaches to the same; (-1, -1) when it does not.
static func _span(r: MapGen.Result, y0: int, width: int, reach: PackedInt32Array) -> Vector2i:
	var size: int = r.cols
	var lo: int = size
	var hi: int = -1
	for y: int in range(y0, y0 + width):
		for x: int in size:
			if r.water[y * size + x] == 1:
				lo = mini(lo, x)
				hi = maxi(hi, x)
	if hi < 0 or lo < 1 or hi >= size - 1:
		return Vector2i(-1, -1)
	for y: int in range(y0, y0 + width):
		for x: int in range(lo - 1, hi + 2):
			if r.levels[y * size + x] != MapRelief.LOW:
				return Vector2i(-1, -1)
		if r.water[y * size + lo - 1] + r.water[y * size + hi + 1] != 0:
			return Vector2i(-1, -1)
		if reach[y * size + lo - 1] < 0 or reach[y * size + hi + 1] < 0:
			return Vector2i(-1, -1)
	return Vector2i(lo, hi)


## Whether a crossing cell (a bridge, or a ford over water) lies within `CROSSING_APRON` tiles of
## (x, y): woods and houses stay off it, so a crossing's ends stay open to the land (row 247).
static func near_crossing(r: MapGen.Result, x: int, y: int) -> bool:
	var size: int = r.cols
	for dy: int in range(-CROSSING_APRON, CROSSING_APRON + 1):
		for dx: int in range(-CROSSING_APRON, CROSSING_APRON + 1):
			var cx: int = x + dx
			var cy: int = y + dy
			if cx >= 0 and cy >= 0 and cx < size and cy < size and is_crossing(r, cy * size + cx):
				return true
	return false


## Whether `cell` is part of a crossing: a bridge, or a ford over water.
static func is_crossing(r: MapGen.Result, cell: int) -> bool:
	return r.ground[cell] == BRIDGE or (r.ground[cell] == SAND and r.water[cell] == 1)


## One ore field of `ore_w` by `ore_h`, with its mirror. `safe` ones lie within `ore_safe_dist` of
## the first start and nearer it than the second; the others between that and `ore_far_dist`. The
## ground distance of a field is its nearest tile's. A safe field is drawn near the first start
## (ground distance is at least ten per tile of straight reach), a contested one anywhere. A field
## needs free ground all round it (so no ore stands in ring 1 behind a raised cell) and must miss
## its own mirror. It is the first start's by the straight sum of its cells (`MapCheck.seat_of`,
## the rule the load reads) as well as by ground distance, and it keeps `gap` empty tiles from its
## own mirror and from the second seat's cells so far (`second`, which takes the mirror). Up to
## `ore_tries` draws for a contested field. A safe field (P697c) tries every top-left tile within
## its reach and draws one of those that fit, so it is laid whenever one fits; the `home` field
## (each seat's first) is a safe one within `ore_home_dist`, and when none fits on clear ground,
## woods and houses count as clear and it takes their place, its ring and its mirror's cleared to
## grass. True when it cleared any (the distances then change).
@warning_ignore("integer_division")
static func _ore(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	rng: DetRandom,
	from_a: PackedInt32Array,
	from_b: PackedInt32Array,
	safe: bool,
	gap: int,
	second: PackedInt32Array,
	home: bool = false
) -> bool:
	var size: int = r.cols
	var w: int = preset.ore_w
	var h: int = preset.ore_h
	var oil_or_gas: int = rng.next_int(2) + 1
	var limit: int = preset.ore_home_dist if home else preset.ore_safe_dist
	var near_only: bool = safe or home
	var reach: int = limit / 10 if near_only else size
	var home_x: int = r.starts[0] % size
	var home_y: int = r.starts[0] / size
	var fit: _Fit = _Fit.new(r, preset, from_a, from_b, near_only, limit, gap, second)
	if near_only:
		var fits: PackedInt32Array = PackedInt32Array()
		for over_decor: bool in [false, true] if home else [false]:
			fit.decor = over_decor
			for y: int in range(maxi(home_y - reach, 0), mini(home_y + reach, size - h) + 1):
				for x: int in range(maxi(home_x - reach, 0), mini(home_x + reach, size - w) + 1):
					if fit.fits(x, y):
						fits.append(y * size + x)
			if not fits.is_empty():
				var pick: int = fits[rng.next_int(fits.size())]
				fit.fits(pick % size, pick / size)  # Refills the block's mirror for `second`.
				if over_decor:
					_bare(r, preset, pick % size, pick / size)
				_lay(r, preset, pick % size, pick / size, oil_or_gas, fit.mirror, second)
				return over_decor
		return false
	for _try: int in preset.ore_tries:
		var x: int = clampi(home_x + rng.next_int(2 * reach + 1) - reach, 0, size - w)
		var y: int = clampi(home_y + rng.next_int(2 * reach + 1) - reach, 0, size - h)
		if fit.fits(x, y):
			_lay(r, preset, x, y, oil_or_gas, fit.mirror, second)
			return false
	return false


## Clears the woods and houses of the field at (`x`, `y`) and its ring, and their mirrors, to grass.
static func _bare(r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int) -> void:
	var size: int = r.cols
	for by: int in range(y - 1, y + preset.ore_h + 1):
		for bx: int in range(x - 1, x + preset.ore_w + 1):
			if _decor(r, preset, bx, by):
				MapSym.set_byte(r.ground, size, size, preset.symmetry, bx, by, GRASS)


## Lays the field at (`x`, `y`) and its mirror (`mirror`, the mirror's cells) as ore of `kind`.
static func _lay(
	r: MapGen.Result,
	preset: MapGenPresetDef,
	x: int,
	y: int,
	kind: int,
	mirror: PackedInt32Array,
	second: PackedInt32Array
) -> void:
	var size: int = r.cols
	for by: int in range(y, y + preset.ore_h):
		for bx: int in range(x, x + preset.ore_w):
			MapSym.set_byte(r.ground, size, size, preset.symmetry, bx, by, ORE)
			MapSym.set_byte(r.ore_kind, size, size, preset.symmetry, bx, by, kind)
	second.append_array(mirror)


## The rules a field's top-left tile must meet in `_ore`, with the block and mirror it fills.
class _Fit:
	var r: MapGen.Result
	var preset: MapGenPresetDef
	var from_a: PackedInt32Array
	var from_b: PackedInt32Array
	var near_only: bool
	var limit: int
	var gap: int
	var second: PackedInt32Array
	var block: PackedInt32Array = PackedInt32Array()
	var mirror: PackedInt32Array = PackedInt32Array()
	## Woods and houses count as clear ground (the home field's second pass).
	var decor: bool = false

	func _init(
		result: MapGen.Result,
		with_preset: MapGenPresetDef,
		a: PackedInt32Array,
		b: PackedInt32Array,
		near: bool,
		within: int,
		least_gap: int,
		taken: PackedInt32Array
	) -> void:
		r = result
		preset = with_preset
		from_a = a
		from_b = b
		near_only = near
		limit = within
		gap = least_gap
		second = taken
		block.resize(preset.ore_w * preset.ore_h)
		mirror.resize(preset.ore_w * preset.ore_h)

	## Whether a field with its top-left tile at (`x`, `y`) may be laid; fills `block` and
	## `mirror` once it reaches the seat check.
	func fits(x: int, y: int) -> bool:
		var size: int = r.cols
		var w: int = preset.ore_w
		var h: int = preset.ore_h
		var near: int = MapCheck.nearest(from_a, size, x, y, w, h)
		var other: int = MapCheck.nearest(from_b, size, x, y, w, h)
		var in_range: bool = near <= limit if near_only else near > preset.ore_safe_dist
		if near < 0 or near >= other or not in_range or near > preset.ore_far_dist:
			return false
		if not MapFeatures._free(r, preset, x, y, w, h, decor):
			return false
		var at: int = 0
		for by: int in range(y, y + h):
			for bx: int in range(x, x + w):
				block[at] = by * size + bx
				mirror[at] = MapSym.partner(by * size + bx, size, size, preset.symmetry)
				at += 1
		if MapCheck.seat_of(block, size, r.starts) != 0:
			return false
		if MapCheck.closer_than(block, mirror, size, gap):
			return false
		return not MapCheck.closer_than(block, second, size, gap)


## Whether the block and a ring of `_KEEP` free tiles round it is clear, and its mirror misses it.
@warning_ignore("integer_division")
static func _free(
	r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int, w: int, h: int, decor: bool = false
) -> bool:
	var size: int = r.cols
	if x < 1 or y < 1 or x + w >= size or y + h >= size:
		return false
	for by: int in range(y - 1, y + h + 1):
		for bx: int in range(x - 1, x + w + 1):
			if not clear(r, preset, bx, by) and not (decor and _decor(r, preset, bx, by)):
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
		if (
			x >= 0
			and y >= 0
			and x < size
			and y < size
			and clear(r, preset, x, y)
			and (r.crossings.is_empty() or not near_crossing(r, x, y))
		):
			if cells.find(y * size + x) < 0:
				cells.append(y * size + x)
	if len(cells) < least:
		return
	for cell: int in cells:
		r.ground[cell] = symbol
		r.ground[MapSym.partner(cell, size, size, preset.symmetry)] = symbol


## Whether (x, y) holds woods or a house on low ground outside the buildable squares of both starts
## and their keep: a cell the home field may clear (`_ore`).
static func _decor(r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int) -> bool:
	var cell: int = r.ground[y * r.cols + x]
	if (cell != WOODS and cell != HOUSE) or r.levels[y * r.cols + x] != MapRelief.LOW:
		return false
	return _outside_starts(r, preset, x, y)


## Whether (x, y) is plain low grass outside the buildable squares of both starts and their keep.
@warning_ignore("integer_division")
static func clear(r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int) -> bool:
	var size: int = r.cols
	if r.ground[y * size + x] != GRASS or r.levels[y * size + x] != MapRelief.LOW:
		return false
	return _outside_starts(r, preset, x, y)


## Whether (x, y) lies outside the buildable squares of both starts and their keep.
@warning_ignore("integer_division")
static func _outside_starts(r: MapGen.Result, preset: MapGenPresetDef, x: int, y: int) -> bool:
	var size: int = r.cols
	for start: int in r.starts:
		var reach: int = preset.build_reach + _KEEP
		if absi(x - start % size) <= reach and absi(y - start / size) <= reach:
			return false
	return true
