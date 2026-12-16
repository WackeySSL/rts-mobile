class_name BuildingStages
extends RefCounted
## The damage stages of the buildings in the match view, kept out of `BuildingLayer` (as
## `BuildingDoors` and `BuildingCollapse` are): once per tick each entry's stage of the tick is
## worked out from its row (0 for a site, else `BuildingDamage.stage_of` its hp against
## `life.building_stage_percent`), and an entry that is shown and shows another picture is queued
## (`queue`, oldest first) for `BuildingLayer._write_stages`, which writes the queue within the
## frame's write budget. An enemy building that is shown notes its stage (`remembered`) for its
## ghost; a change of the local player forgets what the last one saw. View state only.

var queue: Array[BuildingLayer.Entry] = []  ## Stage changes to write, oldest first.
var _last_seen: Dictionary[int, int] = {}  ## Enemy building id -> its stage when last shown.
var _player: int = -1  ## The local player the remembered stages belong to.


## A new match: nothing queued, nothing remembered.
func clear() -> void:
	queue.clear()
	_last_seen.clear()


## The stage of building `id` when `player` last saw it, 0 for an id it has no entry for.
func remembered(id: int, player: int, entries: Array[BuildingLayer.Entry]) -> int:
	follow(player, entries)
	return _last_seen.get(id, 0)


## A change of the local player forgets what the last one saw.
func follow(player: int, entries: Array[BuildingLayer.Entry]) -> void:
	if player != _player:
		_player = player
		_last_seen.clear()
		for entry: BuildingLayer.Entry in entries:
			entry.c_hp = -1  # The ghosts are noted again.


## Once per tick: every entry's stage of this tick is queued if it moved (a shown one only), and
## with `note` an enemy building that is shown notes its stage for its ghost. A frame that plays
## two ticks notes both. The columns are read into locals once.
func note_ticks(
	snap: MatchSnapshot,
	entries: Array[BuildingLayer.Entry],
	player: int,
	lines: PackedInt32Array,
	note: bool = true
) -> void:
	follow(player, entries)
	var builds: PackedInt32Array = snap.build_left
	var hps: PackedInt32Array = snap.hp
	var types: PackedInt32Array = snap.type_index
	var max_hps: PackedInt32Array = snap.type_max_hp
	var owners: PackedInt32Array = snap.owner
	for entry: BuildingLayer.Entry in entries:
		var row: int = entry.row
		if (
			note
			and entry.c_hp == hps[row]
			and entry.c_build == builds[row]
			and entry.c_shown == entry.shown
		):
			continue  # The same inputs: the same stage, queued and noted (P211).
		var raw: int = stage_at(entry, builds[row], hps[row], max_hps[types[row]], lines)
		entry.c_hp = hps[row] if note else -1
		entry.c_build = builds[row]
		entry.c_shown = entry.shown
		if note and entry.shown and owners[row] != _player:
			_last_seen[entry.id] = raw


## `stage_at` for one entry, reading the snapshot itself.
func queue_stage(entry: BuildingLayer.Entry, snap: MatchSnapshot, lines: PackedInt32Array) -> int:
	var row: int = entry.row
	var max_hp: int = snap.type_max_hp[snap.type_index[row]]
	return stage_at(entry, snap.build_left[row], snap.hp[row], max_hp, lines)


## The stage of an entry whose row has `build_left`, `hp` and `max_hp` (0 for a site, whatever its
## hp), kept as the picture it wants; queued when it is shown and its sprites show another.
## Returns the raw stage.
func stage_at(
	entry: BuildingLayer.Entry, build_left: int, hp: int, max_hp: int, lines: PackedInt32Array
) -> int:
	entry.site = build_left != 0
	var raw: int = 0 if entry.site else BuildingDamage.stage_of(hp, max_hp, lines)
	if entry.patch != null:
		entry.stage_want = BuildingDamage.picture(entry.sheet, raw)
		if entry.shown and not entry.queued and entry.stage_want != entry.stage_shown:
			entry.queued = true
			queue.append(entry)
	return raw
