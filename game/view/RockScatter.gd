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

const OUTCROP: StringName = &"outcrop"  ## The kit kind: `rock/outcrop/<n>`.
const ROCK: StringName = &"rock"
const MILLI: int = 1000
const REACH: int = 360  ## Milli-tiles an outcrop reaches from its point (its pieces stay inside).
const CLEAR: int = 200  ## Milli-tiles kept from any cell that is not rock (the ragged rock edge).
const PER_CELL_MAX: int = 2
const NOISE_CELLS: int = 5  ## The noise lattice, in cells: the size of a group or a gap.


## The outcrops of a map: per outcrop x and y its point in milli-tiles (cell (c, r) spans c * 1000
## to c * 1000 + 999) and z its variant, 0 to `variants` - 1. `terrain` holds a terrain index per
## cell, `rock` the index of rock (-1: none), `symmetry` a `MapRelief.SYM_*`. Sorted back to front
## (by x + y, then x), so an outcrop in front is drawn last.
static func places(
	terrain: PackedByteArray, cols: int, rows: int, rock: int, symmetry: int, variants: int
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
		for spot: Vector3i in _cell_spots(col, row, variants):
			var image: Vector3i = _mirror(spot, cols, rows, symmetry)
			if not _clear(terrain, cols, rows, rock, spot.x, spot.y):
				continue
			if not _clear(terrain, cols, rows, rock, image.x, image.y):
				continue  # Both or neither: the halves stay images of each other.
			out.append(spot)
			if image != spot:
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


## Whether every cell the outcrop at (`x`, `y`) touches, with `CLEAR` around its reach, is rock.
static func _clear(
	terrain: PackedByteArray, cols: int, rows: int, rock: int, x: int, y: int
) -> bool:
	var reach: int = REACH + CLEAR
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
