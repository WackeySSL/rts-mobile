class_name RowDrops
extends RefCounted
## The common change of the rows, unit deaths, without a walk over every row (row 274): `find` says
## which rows of a layer went when that is all that happened, `cut` takes them out of a per-row
## array and `shift` out of a list of rows. What is left costs a search for each row that went and
## the engine's own array moves. Pure helpers.


## The rows of (`old_ids`, `old_owners`) that `snap` no longer has, ascending, when its rows are the
## others unchanged; empty when a row came, changed its owner or nothing went. The ids ascend, so
## the first row that differs is searched for, and the whole arrays are compared at the end, which
## is what makes the answer sure.
static func find(
	old_ids: PackedInt32Array, old_owners: PackedInt32Array, snap: MatchSnapshot
) -> PackedInt32Array:
	var gone: PackedInt32Array = PackedInt32Array()
	var ids: PackedInt32Array = snap.unit_id
	var count: int = old_ids.size() - ids.size()
	if count <= 0:
		return gone
	var left: PackedInt32Array = old_ids.duplicate()
	var owners: PackedInt32Array = old_owners.duplicate()
	var low: int = 0
	for taken: int in count:
		var high: int = ids.size()
		while low < high:
			var mid: int = (low + high) >> 1
			if left[mid] == ids[mid]:
				low = mid + 1
			else:
				high = mid
		gone.append(low + taken)
		left.remove_at(low)
		owners.remove_at(low)
	if left != ids or owners != snap.owner:
		return PackedInt32Array()
	return gone


## Takes the rows `gone` (ascending) out of `list`, an Array or a packed one of `stride` entries a
## row, in place.
static func cut(list: Variant, gone: PackedInt32Array, stride: int = 1) -> void:
	for at: int in range(gone.size() - 1, -1, -1):
		for _part: int in stride:
			list.remove_at(gone[at] * stride)


## The list of rows `rows` without the rows `gone` (ascending) and with the others' new numbers.
static func shift(rows: PackedInt32Array, gone: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for row: int in rows:
		var before: int = gone.bsearch(row)  # How many went from before it.
		if before == gone.size() or gone[before] != row:
			out.append(row - before)
	return out


## Takes the rows `gone` out of every table of `layer`, whose rigs of them are in the pool.
static func cut_units(layer: UnitLayer, gone: PackedInt32Array) -> void:
	layer._flips.owed.resize(layer._ids.size())
	for list: Variant in [
		layer._ids,
		layer._owners,
		layer._rigs,
		layer._sheets,
		layer._rings,
		layer._heading,
		layer._aim,
		layer._turret,
		layer._last_hp,
		layer._hit_ms,
		layer._flips.owed,
	]:
		cut(list, gone)
	cut(layer._layers, gone, UnitLayer.PARTS)
	cut(layer._frames, gone, 2)
	cut(layer._walk, gone, RigLife.WALK_INTS)
	layer._live = layer._rigs.size() - layer._rigs.count(null)
	layer._ringed = shift(layer._ringed, gone)
	layer._ringed.sort()  # Ascending, as a merge lists them.
	layer._cargo_rows = shift(layer._cargo_rows, gone)
