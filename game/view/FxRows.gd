class_name FxRows
extends RefCounted
## The rows of the snapshot each effect of `AirFx` may play on, one list per use (row 274): the
## buildings with an ambient emitter, the rows with a damage point, the vehicles with an exhaust and
## the buildings. A row's type does not change while `rows_version` stands, so the lists are made
## when it moves, in one pass over the rows, and a tick walks only them. Ascending, so the effects
## visit their rows in the order a loop over the snapshot would. Allocates only then.

const AMBIENT: int = 1  ## The bits of a type's uses (`set_types`).
const DAMAGE: int = 2
const EXHAUST: int = 4
const BUILDING: int = 8

var ambient: PackedInt32Array = PackedInt32Array()
var damage: PackedInt32Array = PackedInt32Array()
var exhaust: PackedInt32Array = PackedInt32Array()
var buildings: PackedInt32Array = PackedInt32Array()
## Rows read so far: every row at each remake, then the length of each list a tick walks (`walk`).
## What a test pins, so that a loop over all rows does not come back.
var visits: int = 0
var _uses: PackedByteArray = PackedByteArray()  ## Per type: its bits.
var _version: int = -1  ## rows_version the lists follow.
var _count: int = -1


## Takes the uses of each type (a new match) and forgets the lists.
func set_types(uses: PackedByteArray) -> void:
	_uses = uses
	_version = -1


## Makes the lists again when the rows of `snap` changed.
func sync(snap: MatchSnapshot) -> void:
	var types: PackedInt32Array = snap.type_index
	if snap.rows_version == _version and types.size() == _count:
		return
	_version = snap.rows_version
	_count = types.size()
	visits += _count
	ambient.clear()
	damage.clear()
	exhaust.clear()
	buildings.clear()
	for row: int in _count:
		var uses: int = _uses[types[row]]
		if uses == 0:
			continue
		if uses & AMBIENT:
			ambient.append(row)
		if uses & DAMAGE:
			damage.append(row)
		if uses & EXHAUST:
			exhaust.append(row)
		if uses & BUILDING:
			buildings.append(row)


## `list`, counted as walked once.
func walk(list: PackedInt32Array) -> PackedInt32Array:
	visits += list.size()
	return list
