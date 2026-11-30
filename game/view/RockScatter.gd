class_name RockScatter
extends RefCounted
## Where the rock outcrops of a map look lie (plan row P656c2b round 4, Michael 2026-11-30: rocks
## scattered across the rock ground, no grid). Pure: static functions of the static map cells (the
## terrain grid, its size and symmetry), no Node, no World, no randomness (rule 3): a cell's fixed
## hash and `TerrainKit.cluster_noise` decide, so a map shows the same rocks in every match.
##
## Each rock cell of the map's canonical half offers 0 to `PER_CELL_MAX` outcrops, more where the
## noise is high, so a band has tight groups and bare gaps. An outcrop may stand anywhere in its
## cell, on a border too; it is kept only when every cell its footprint plus `CLEAR` touches is rock
## (on the map), so no rock lies on, or within `CLEAR` of, ground a unit may cross. Its image in the
## mirrored half is placed by the map's symmetry (kept only when it is clear too), so both players
## see the same rocks.
##
## Small outcrops (Michael, 2026-11-30, round 4b) stand where a large one does not fit: a spot too
## tight for a large one tries a small one there, then near its cell's centre; and a rock line one
## cell wide (rock between two cells that are not, on one axis) gets a small one near the centre
## of about one cell in `THIN_EVERY` (by hash, no rhythm), and of any thin cell with no such cell
## beside it, so every thin cell has a rock in itself or beside it. A small one reaches
## `SMALL_REACH`, so with `CLEAR` it fits inside its own cell.

const OUTCROP: StringName = &"outcrop"  ## The kit kind: `rock/outcrop/<n>`.
const OUTCROP_SMALL: StringName = &"outcrop_small"  ## `rock/outcrop_small/<n>`.
const ROCK: StringName = &"rock"
const MILLI: int = 1000
const REACH: int = 360  ## Milli-tiles an outcrop reaches from its point (its pieces stay inside).
const CLEAR: int = 200  ## Milli-tiles kept from any cell that is not rock (the ragged rock edge).
const SMALL_REACH: int = 250  ## A small outcrop's reach: with `CLEAR`, 450, inside its cell.
const THIN_EVERY: int = 3
const PER_CELL_MAX: int = 2
const NOISE_CELLS: int = 5  ## The noise lattice, in cells: the size of a group or a gap.


## The outcrops of a map: per outcrop x and y its point in milli-tiles (cell (c, r) spans c * 1000
## to c * 1000 + 999) and z its variant: 0 to `variants` - 1 a large one, `variants` to `variants`
## + `small` - 1 a small one (none without small variants). `terrain` holds a terrain index per
## cell, `rock` the index of rock (-1: none), `symmetry` a `MapRelief.SYM_*`. Sorted back to front
## (by x + y, then x), so an outcrop in front is drawn last.
static func places(
	terrain: PackedByteArray,
	cols: int,
	rows: int,
	rock: int,
	symmetry: int,
	variants: int,
	small: int = 0
) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if rock < 0 or variants <= 0 or cols <= 0 or terrain.size() != cols * rows:
		return out
	for cell: int in terrain.size():
		var partner: int = MapSym.partner(cell, cols, rows, symmetry)
		if terrain[cell] != rock or partner < cell:
			continue  # The canonical half decides; its image is placed below.
		var col: int = cell % cols
		var row: int = cell / cols
		var centre: Vector3i = Vector3i(col * MILLI + MILLI / 2, row * MILLI + MILLI / 2, 0)
		var spots: Array[Vector3i] = _cell_spots(col, row, variants)
		var thin: bool = small > 0 and _thin(terrain, cols, rows, rock, col, row)
		if thin and _thin_rock(terrain, cols, rows, rock, symmetry, col, row):
			var j: int = TerrainKit.cell_hash(col + 211, row + 503)
			var room: int = MILLI / 2 - SMALL_REACH - CLEAR
			var jx: int = j % (2 * room + 1) - room
			var jy: int = (j >> 8) % (2 * room + 1) - room
			spots.append(Vector3i(centre.x + jx, centre.y + jy, -1))  # The thin line's own rock.
		for spot: Vector3i in spots:
			var placed: Vector3i = spot
			if spot.z < 0 or not _pair_clear(terrain, cols, rows, rock, symmetry, spot, REACH):
				if small <= 0:
					continue
				var h: int = TerrainKit.cell_hash(spot.x, spot.y)
				placed = Vector3i(spot.x, spot.y, variants + h % small)
				if not _pair_clear(terrain, cols, rows, rock, symmetry, placed, SMALL_REACH):
					var room: int = MILLI / 2 - SMALL_REACH - CLEAR  # Inside the cell, cleared.
					placed.x = centre.x + clampi(spot.x - centre.x, -room, room)
					placed.y = centre.y + clampi(spot.y - centre.y, -room, room)
					if not _pair_clear(terrain, cols, rows, rock, symmetry, placed, SMALL_REACH):
						continue
			out.append(placed)
			var image: Vector3i = _mirror(placed, cols, rows, symmetry)
			if image != placed:
				out.append(image)
	out.sort_custom(_in_front)
	return out


## The candidate outcrops of rock cell (`col`, `row`): how many by the noise and the cell's hash,
## each at a hashed point inside the cell and with a hashed variant.
static func _cell_spots(col: int, row: int, variants: int) -> Array[Vector3i]:
	var spots: Array[Vector3i] = []
	var h: int = TerrainKit.cell_hash(col + 7001, row + 3307)
	var noise: int = TerrainKit.cluster_noise(col, row, NOISE_CELLS)
	var count: int = clampi((noise + h % 500 - 250) * (PER_CELL_MAX + 1) / 1000, 0, PER_CELL_MAX)
	for k: int in count:
		var s: int = TerrainKit.cell_hash(h % 65521 + k * 131, col * 17 + row)
		spots.append(
			Vector3i(col * MILLI + s % MILLI, row * MILLI + (s >> 10) % MILLI, (s >> 20) % variants)
		)
	return spots


## Whether `spot` and its mirror image are both clear for an outcrop of `reach`: both or neither,
## so the halves stay images of each other.
static func _pair_clear(
	terrain: PackedByteArray,
	cols: int,
	rows: int,
	rock: int,
	symmetry: int,
	spot: Vector3i,
	reach: int
) -> bool:
	var image: Vector3i = _mirror(spot, cols, rows, symmetry)
	return (
		_clear(terrain, cols, rows, rock, spot.x, spot.y, reach)
		and _clear(terrain, cols, rows, rock, image.x, image.y, reach)
	)


## Whether thin rock cell (`col`, `row`) gets the line's own small rock: when it is a hit (about one
## cell in `THIN_EVERY`, by hash), or when no thin rock cell beside it is one, so every thin cell
## has a rock in itself or beside it.
static func _thin_rock(
	terrain: PackedByteArray, cols: int, rows: int, rock: int, symmetry: int, col: int, row: int
) -> bool:
	if _hit(cols, rows, symmetry, col, row):
		return true
	for step: Vector2i in TerrainKit.EDGE_STEPS:
		var c: int = col + step.x
		var r: int = row + step.y
		if (
			_is_rock(terrain, cols, rows, rock, c, r)
			and _thin(terrain, cols, rows, rock, c, r)
			and _hit(cols, rows, symmetry, c, r)
		):
			return false
	return true


## Whether cell (`col`, `row`) is a hit: about one in `THIN_EVERY`, by the hash of the canonical one
## of it and its mirror partner, so a cell and its image always agree and the spacing has no rhythm.
static func _hit(cols: int, rows: int, symmetry: int, col: int, row: int) -> bool:
	var cell: int = row * cols + col
	var canonical: int = mini(cell, MapSym.partner(cell, cols, rows, symmetry))
	return TerrainKit.cell_hash(canonical % cols + 4409, canonical / cols + 911) % THIN_EVERY == 0


## Whether rock cell (`col`, `row`) lies on a line one cell wide: the cells on both sides of it, on
## one axis, are not rock (or off the map).
static func _thin(
	terrain: PackedByteArray, cols: int, rows: int, rock: int, col: int, row: int
) -> bool:
	var across_x: bool = (
		not _is_rock(terrain, cols, rows, rock, col - 1, row)
		and not _is_rock(terrain, cols, rows, rock, col + 1, row)
	)
	var across_y: bool = (
		not _is_rock(terrain, cols, rows, rock, col, row - 1)
		and not _is_rock(terrain, cols, rows, rock, col, row + 1)
	)
	return across_x or across_y


static func _is_rock(
	terrain: PackedByteArray, cols: int, rows: int, rock: int, col: int, row: int
) -> bool:
	return col >= 0 and row >= 0 and col < cols and row < rows and terrain[row * cols + col] == rock


## Whether every cell the outcrop at (`x`, `y`) touches, with `CLEAR` around its `reach`, is rock.
static func _clear(
	terrain: PackedByteArray, cols: int, rows: int, rock: int, x: int, y: int, reach_in: int
) -> bool:
	var reach: int = reach_in + CLEAR
	for row: int in range(floori(float(y - reach) / MILLI), floori(float(y + reach) / MILLI) + 1):
		for col: int in range(
			floori(float(x - reach) / MILLI), floori(float(x + reach) / MILLI) + 1
		):
			if col < 0 or row < 0 or col >= cols or row >= rows:
				return false
			if terrain[row * cols + col] != rock:
				return false
	return true


## The image of `spot` in the other half: a half turn about the map's centre, or the transpose.
static func _mirror(spot: Vector3i, cols: int, rows: int, symmetry: int) -> Vector3i:
	if symmetry == MapRelief.SYM_TRANSPOSE:
		return Vector3i(spot.y, spot.x, spot.z)
	return Vector3i(cols * MILLI - 1 - spot.x, rows * MILLI - 1 - spot.y, spot.z)


static func _in_front(a: Vector3i, b: Vector3i) -> bool:
	if a.x + a.y != b.x + b.y:
		return a.x + a.y < b.x + b.y
	return a.x < b.x
