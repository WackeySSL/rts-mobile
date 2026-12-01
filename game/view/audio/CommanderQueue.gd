class_name CommanderQueue
extends RefCounted
## The one commander line at a time (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice section
## 3). Pure: no Node, no clock, no audio; the caller passes the time in ms and plays what `pick`
## names. One slot per event (`CommanderEventDef.IDS`), made once in `make`:
##  - `offer` drops an event inside its cooldown, a suppressed one and every offer in the quiet
##    start; an offer to a waiting slot joins it (a count) inside `merge_ms`, else is dropped;
##  - `pick` clears the stale slots, then names the waiting slot of the highest priority (the oldest
##    on a tie) once nothing plays and `gap_ms` has passed since the last line ended; while a line
##    plays, only a slot that `cuts_in` over a line of `cut_over_max` or lower is named;
##  - `next_line` turns through a list's lines in order (no random generator, ADR 0057 section 9).
## Offers and picks allocate nothing; `next_line` adds one entry per list the first time it plays.

const NONE: int = -1
## The priority a playing unit line counts as against `cuts_in`.
const UNIT_LINE: int = 0
const _LONG_AGO: int = -(1 << 40)

var _gap_ms: int = 0
var _start_quiet_ms: int = 0
var _cut_over_max: int = 0
var _ids: Array[StringName] = []
var _priority: PackedInt32Array = PackedInt32Array()
var _cooldown: PackedInt32Array = PackedInt32Array()
var _merge: PackedInt32Array = PackedInt32Array()
var _stale: PackedInt32Array = PackedInt32Array()
var _cuts: PackedByteArray = PackedByteArray()
var _suppress_ms: PackedInt32Array = PackedInt32Array()
## Per slot, the slots it suppresses.
var _suppresses: Array[PackedInt32Array] = []
var _pending: PackedByteArray = PackedByteArray()
var _count: PackedInt32Array = PackedInt32Array()
var _first: PackedInt64Array = PackedInt64Array()
var _played: PackedInt64Array = PackedInt64Array()
var _quiet_until: PackedInt64Array = PackedInt64Array()
var _all_quiet_until: int = _LONG_AGO
var _last_end: int = _LONG_AGO
var _picked_count: int = 0
## `CommanderLineList` instance id -> the index of its next line.
var _turns: Dictionary[int, int] = {}


## A queue with one slot per event of `settings`, in `CommanderEventDef.IDS` order. An id without a
## def gets a slot that drops every offer (priority 0, stale at once).
static func make(settings: CommanderVoiceSettings) -> CommanderQueue:
	var queue: CommanderQueue = CommanderQueue.new()
	queue._gap_ms = settings.gap_ms
	queue._start_quiet_ms = settings.start_quiet_ms
	queue._cut_over_max = settings.cut_over_max
	queue._ids = CommanderEventDef.IDS.duplicate()
	var size: int = queue._ids.size()
	queue._priority.resize(size)
	queue._cooldown.resize(size)
	queue._merge.resize(size)
	queue._stale.resize(size)
	queue._suppress_ms.resize(size)
	queue._count.resize(size)
	queue._cuts.resize(size)
	queue._pending.resize(size)
	queue._first.resize(size)
	queue._played.resize(size)
	queue._quiet_until.resize(size)
	queue._played.fill(_LONG_AGO)
	queue._quiet_until.fill(_LONG_AGO)
	for slot: int in size:
		var def: CommanderEventDef = settings.event_of(queue._ids[slot])
		var silenced: PackedInt32Array = PackedInt32Array()
		if def != null:
			queue._priority[slot] = def.priority
			queue._cooldown[slot] = def.cooldown_ms
			queue._merge[slot] = def.merge_ms
			queue._stale[slot] = def.stale_ms
			queue._cuts[slot] = 1 if def.cuts_in else 0
			queue._suppress_ms[slot] = def.suppress_ms
			for other: StringName in def.suppresses:
				var index: int = queue._ids.find(other)
				if index >= 0:
					silenced.append(index)
		else:
			queue._stale[slot] = -1
		queue._suppresses.append(silenced)
	return queue


## The slot of `id`, NONE when it is not an event id.
func index_of(id: StringName) -> int:
	return _ids.find(id)


## The id of `slot`.
func id_of(slot: int) -> StringName:
	return _ids[slot]


func priority_of(slot: int) -> int:
	return _priority[slot]


## Whether `slot` waits to be played.
func is_pending(slot: int) -> bool:
	return _pending[slot] == 1


## The count of the line `pick` named last (merged offers).
func picked_count() -> int:
	return _picked_count


## A new match (or a restore) at `now_ms`: nothing waits, and no offer is taken for the quiet start.
func begin(now_ms: int) -> void:
	clear()
	_played.fill(_LONG_AGO)
	_quiet_until.fill(_LONG_AGO)
	_all_quiet_until = now_ms + _start_quiet_ms
	_last_end = _LONG_AGO


## Nothing waits any more (muted: an ad, the background, the switch off).
func clear() -> void:
	_pending.fill(0)
	_count.fill(0)


## Offers `count` occurrences of `slot` at `now_ms`; whether it was taken (it waits, or joined the
## waiting line). An offer also clears the waiting lines `slot` suppresses.
func offer(slot: int, now_ms: int, count: int = 1) -> bool:
	if slot < 0 or slot >= _pending.size() or count < 1 or _stale[slot] < 0:
		return false
	for other: int in _suppresses[slot]:
		_pending[other] = 0
	if now_ms < _all_quiet_until or now_ms < _quiet_until[slot]:
		return false
	if now_ms - _played[slot] < _cooldown[slot]:
		return false
	if _pending[slot] == 1:
		if _merge[slot] > 0 and now_ms - _first[slot] <= _merge[slot]:
			_count[slot] += count
			return true
		return false
	_pending[slot] = 1
	_count[slot] = count
	_first[slot] = now_ms
	return true


## The slot to play at `now_ms`, NONE for none. `playing` is the priority of the line that sounds
## now (`UNIT_LINE` for a unit line), NONE when none does. The named slot is played from then on:
## it stops waiting, its cooldown starts and the slots it suppresses are cleared and silenced.
func pick(now_ms: int, playing: int = NONE) -> int:
	var best: int = NONE
	for slot: int in _pending.size():
		if _pending[slot] == 0:
			continue
		if now_ms - _first[slot] > _stale[slot]:
			_pending[slot] = 0
			continue
		if playing != NONE and (_cuts[slot] == 0 or playing > _cut_over_max):
			continue
		if (
			best == NONE
			or _priority[slot] > _priority[best]
			or (_priority[slot] == _priority[best] and _first[slot] < _first[best])
		):
			best = slot
	if best == NONE or (playing == NONE and now_ms - _last_end < _gap_ms):
		return NONE
	_pending[best] = 0
	_played[best] = now_ms
	_picked_count = _count[best]
	for other: int in _suppresses[best]:
		_pending[other] = 0
		_quiet_until[other] = now_ms + _suppress_ms[best]
	return best


## The line (commander or unit) that sounded ended at `now_ms`: the gap runs from here.
func line_ended(now_ms: int) -> void:
	_last_end = now_ms


## The next line of `slot` merged `count` times in `lines`, in turn; null when the side has none.
func next_line(lines: CommanderLineSet, slot: int, count: int) -> AudioStream:
	if lines == null:
		return null
	var list: CommanderLineList = lines.list_for(_ids[slot], count)
	if list == null:
		return null
	var key: int = list.get_instance_id()
	var turn: int = _turns.get(key, 0)
	_turns[key] = turn + 1
	return list.streams[turn % list.streams.size()]
