class_name CommanderWatch
extends RefCounted
## The snapshot half of the commander voice (plan 2026-11-30-commander-voice, section 2, row CV4):
## which of the local player's base events E2, E3, E4, E8 and E9 the tick holds. Pure: it reads a
## published `MatchSnapshot` and writes only itself, so the sim is never touched and a test feeds
## it fake snapshots. `CommanderVoice` (CV5b) calls `read` once per tick and offers `counts` to the
## queue under `IDS`.
##  - E2 `structure_ready`: the head of the player's Structures queue reached its goal
##    (`ready_structure`, the rule the BUILD button's Ready chip shows), a rising edge.
##  - E3 `structure_placed`: a SPAWNED record of an own building type.
##  - E4 `unit_ready`: a SPAWNED record of an own unit type, less the free unit (the refinery's
##    harvester) of an own building SPAWNED in the same tick; `bucket` names the list of a count.
##  - E8 `building_lost`: a DIED record of an own building type with flag 0
##    (`Removal.DIED_FLAG_AT`); a cancelled site (1), boarding (2), a sale (3) and the other flags
##    are not a loss.
##  - E9 `research_done`: a bit of the player's `upgrades` that was 0 in the tick read before.
## The first snapshot of a `match_serial` (a new match, a restart or a restore) is a baseline only:
## it offers nothing. A player of -1 (a spectator scene) offers nothing. One stride pass over the
## events; the per-type tables are made when a match is first seen, so a tick allocates nothing.

enum Kind { STRUCTURE_READY, STRUCTURE_PLACED, UNIT_READY, BUILDING_LOST, RESEARCH_DONE }

## The event ids of `Kind` in order (`CommanderEventDef`'s constants).
const IDS: Array[StringName] = [
	CommanderEventDef.STRUCTURE_READY,
	CommanderEventDef.STRUCTURE_PLACED,
	CommanderEventDef.UNIT_READY,
	CommanderEventDef.BUILDING_LOST,
	CommanderEventDef.RESEARCH_DONE,
]
## The largest `unit_ready` bucket: 1, 2, 3 and "4 or more".
const MAX_BUCKET: int = 4
const UPGRADE_BITS: int = 31

## This tick's offers by `Kind`: 0 is none, more is how many (merged by the queue).
var counts: PackedInt32Array = PackedInt32Array()
## The local player's faction id (`faction_ids`), &"" until one of the player's rows names one.
var faction: StringName = &""

var _serial: int = -1
var _tick: int = -1
var _ready_type: int = -1
var _upgrades: int = 0
## Per type, in this tick: free units owed by own buildings and own units spawned of that type.
var _owed: PackedInt32Array = PackedInt32Array()
var _spawned: PackedInt32Array = PackedInt32Array()
## The types `_owed` or `_spawned` holds a count for in this tick (the first `_touched_count`).
var _touched: PackedInt32Array = PackedInt32Array()
var _touched_count: int = 0


func _init() -> void:
	counts.resize(Kind.size())


## Reads one tick of `snap` for `player` into `counts`; true when it holds an offer. A snapshot read
## twice (the same serial and tick) offers nothing the second time.
func read(snap: MatchSnapshot, player: int) -> bool:
	counts.fill(0)
	if snap == null or player < 0:
		return false
	if snap.match_serial != _serial:
		_baseline(snap, player)
		return false
	if snap.tick == _tick:
		return false
	_tick = snap.tick
	if faction == &"":
		faction = faction_of(snap, player)
	var ready: int = ready_structure(snap, player)
	if ready >= 0 and ready != _ready_type:
		counts[Kind.STRUCTURE_READY] = 1
	_ready_type = ready
	var bits: int = _entry(snap.upgrades, player)
	counts[Kind.RESEARCH_DONE] = _bit_count(bits & ~_upgrades)
	_upgrades = bits
	_read_events(snap, player)
	for kind: int in Kind.size():
		if counts[kind] > 0:
			return true
	return false


## The list of a `unit_ready` count: 1, 2, 3 or `MAX_BUCKET` for more (0 for none).
static func bucket(count: int) -> int:
	return clampi(count, 0, MAX_BUCKET)


## The finished structure at the head of `player`'s Structures queue, waiting to be placed, else
## -1: the one rule of the BUILD button's Ready chip and of `structure_ready`.
@warning_ignore("integer_division")
static func ready_structure(snap: MatchSnapshot, player: int) -> int:
	var queues: int = snap.credits.size() * World.TABS
	var queue: int = player * World.TABS + World.Tab.STRUCTURES
	if player < 0 or queues == 0 or queue >= snap.queue_count.size():
		return -1
	if snap.queue_count[queue] <= 0:
		return -1
	var type: int = snap.queue_type[queue * (snap.queue_type.size() / queues)]
	var goal: int = maxi(snap.type_build_ticks[type], 1) * Production.PROGRESS_PER_TICK
	return type if _entry(snap.queue_progress, queue) >= goal else -1


## The faction id of the first of `player`'s rows whose type names one, else &"" (the BUILD
## button's rule, without its accent filter).
static func faction_of(snap: MatchSnapshot, player: int) -> StringName:
	for row: int in snap.unit_id.size():
		if snap.owner[row] != player:
			continue
		var index: int = snap.type_faction[snap.type_index[row]]
		if index >= 0 and index < snap.faction_ids.size():
			return snap.faction_ids[index]
	return &""


## A new match (or a restore): remember its state, size the per-type tables, offer nothing.
func _baseline(snap: MatchSnapshot, player: int) -> void:
	_serial = snap.match_serial
	_tick = snap.tick
	_ready_type = ready_structure(snap, player)
	_upgrades = _entry(snap.upgrades, player)
	faction = faction_of(snap, player)
	var types: int = snap.type_ids.size()
	_owed.resize(types)
	_owed.fill(0)
	_spawned.resize(types)
	_spawned.fill(0)
	_touched.resize(types)
	_touched_count = 0


## SPAWNED and DIED records of `player`'s rows: `[kind, id, x, y, type, owner, flag, 0]`.
func _read_events(snap: MatchSnapshot, player: int) -> void:
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		var kind: int = events[at]
		if (kind != World.Event.SPAWNED and kind != World.Event.DIED) or events[at + 5] != player:
			continue
		var type: int = events[at + 4]
		if type < 0 or type >= _owed.size():
			continue
		var building: bool = snap.type_armour[type] == World.Armour.BUILDING
		if kind == World.Event.DIED:
			if building and events[at + Removal.DIED_FLAG_AT] == 0:
				counts[Kind.BUILDING_LOST] += 1
		elif building:
			counts[Kind.STRUCTURE_PLACED] += 1
			var free: int = snap.type_free_unit[type]
			if free >= 0 and free < _owed.size():
				_touch(free)
				_owed[free] += 1
		else:
			counts[Kind.UNIT_READY] += 1
			_touch(type)
			_spawned[type] += 1
	# A free unit owed and spawned in this tick is the building's, not production's.
	for index: int in _touched_count:
		var type: int = _touched[index]
		counts[Kind.UNIT_READY] -= mini(_owed[type], _spawned[type])
		_owed[type] = 0
		_spawned[type] = 0
	_touched_count = 0


func _touch(type: int) -> void:
	if _owed[type] == 0 and _spawned[type] == 0:
		_touched[_touched_count] = type
		_touched_count += 1


static func _entry(values: PackedInt32Array, index: int) -> int:
	return values[index] if index >= 0 and index < values.size() else 0


static func _bit_count(bits: int) -> int:
	var count: int = 0
	for bit: int in UPGRADE_BITS:
		if bits & (1 << bit) != 0:
			count += 1
	return count
