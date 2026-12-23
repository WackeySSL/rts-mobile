class_name RowDrops
extends RefCounted
## The common change of the rows, unit deaths, without a walk over every row (row 274): `find` says
## which rows of a layer went when that is all that happened, `cut` takes them out of a per-row
## array and `follow` out of a list of rows. What is left costs a search for each row that went and
## the engine's own array moves.
## Every layer that keeps something per row asks `gone` when `rows_version` moves (part 9): they all
## had the same rows, so the first one that asks searches and the others get its answer. The answer
## depends on the two lists of ids alone, which are compared, so it cannot be another match's.
## A layer that walks every row instead says so in `walks`.

static var on: bool = true  ## False makes every layer walk its rows (the tests' reference).
static var walks: int = 0  ## Walks over every row by a layer that follows them (a test hook).
static var steps: int = 0  ## Rows renumbered one by one by `follow` (a test hook).
static var searches: int = 0  ## Searches of `gone` (a test hook).
static var _before: PackedInt32Array = PackedInt32Array()
static var _after: PackedInt32Array = PackedInt32Array()
static var _gone: PackedInt32Array = PackedInt32Array()


## The rows of (`old_ids`, `old_owners`) that `snap` no longer has (`gone`); empty as well when a
## row changed its owner. With an empty answer the unit layer walks.
static func find(
	old_ids: PackedInt32Array, old_owners: PackedInt32Array, snap: MatchSnapshot
) -> PackedInt32Array:
	var rows: PackedInt32Array = gone(old_ids, snap.unit_id)
	if not rows.is_empty():
		var owners: PackedInt32Array = old_owners.duplicate()
		cut(owners, rows)
		if owners == snap.owner:
			return rows
	walks += 1
	return PackedInt32Array()


## The rows of `old_ids` that `ids` no longer has, ascending, when its rows are the others
## unchanged; empty when a row came or nothing went. Not to be written: the layers share it.
static func gone(old_ids: PackedInt32Array, ids: PackedInt32Array) -> PackedInt32Array:
	if not on or old_ids.size() <= ids.size():
		return PackedInt32Array()
	if ids != _after or old_ids != _before:
		searches += 1
		_before = old_ids.duplicate()
		_after = ids.duplicate()
		_gone = _search(old_ids, ids)
	return _gone


# The ids ascend, so the first row that differs is searched for, and the whole arrays are compared
# at the end, which is what makes the answer sure.
static func _search(old_ids: PackedInt32Array, ids: PackedInt32Array) -> PackedInt32Array:
	var rows: PackedInt32Array = PackedInt32Array()
	var left: PackedInt32Array = old_ids.duplicate()
	var count: int = old_ids.size() - ids.size()
	var low: int = 0
	for taken: int in count:
		var high: int = ids.size()
		while low < high:
			var mid: int = (low + high) >> 1
			if left[mid] == ids[mid]:
				low = mid + 1
			else:
				high = mid
		rows.append(low + taken)
		left.remove_at(low)
	return rows if left == ids else PackedInt32Array()


## Takes the rows `went` (ascending) out of `list`, an Array or a packed one of `stride` entries a
## row, in place.
static func cut(list: Variant, went: PackedInt32Array, stride: int = 1) -> void:
	for at: int in range(went.size() - 1, -1, -1):
		for _part: int in stride:
			list.remove_at(went[at] * stride)


## Takes the rows `went` (ascending) out of the ascending list of rows `rows` and gives the others
## their new numbers, in place: only those behind a row that went are touched.
static func follow(rows: PackedInt32Array, went: PackedInt32Array) -> void:
	for index: int in range(went.size() - 1, -1, -1):
		var at: int = rows.bsearch(went[index])
		if at < rows.size() and rows[at] == went[index]:
			rows.remove_at(at)
		steps += rows.size() - at
		for behind: int in range(at, rows.size()):
			rows[behind] -= 1


## Takes the rows `went` out of every table of `layer`, whose rigs of them are in the pool.
static func cut_units(layer: UnitLayer, went: PackedInt32Array) -> void:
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
		cut(list, went)
	cut(layer._layers, went, UnitLayer.PARTS)
	cut(layer._frames, went, 2)
	cut(layer._walk, went, RigLife.WALK_INTS)
	layer._live = layer._rigs.size() - layer._rigs.count(null)
	layer._ringed.sort()  # Ascending, as a merge lists them.
	follow(layer._ringed, went)
	follow(layer._cargo_rows, went)
