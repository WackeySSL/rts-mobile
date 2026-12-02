class_name AiCounter
extends RefCounted
## The counter after a won defence (review row AI3, off by default): while a threat stands at the
## base, every seen enemy unit within the defence radius of it is noted once with its value; when
## the threat is over, the noted units that are gone (dead, or no longer seen) are the enemy's
## loss. A loss of at least `counter_loss_percent` of the noted value, with the noted value at
## least `counter_min_value`, sets `AiMemory.counter_due`: the next launch goes at once with the
## home squad, without waiting for the wave tick or the strength (`AiArmy._launch`). Pure reads of
## the view; it sends nothing and spends no search tests, so a level with it off plays as before.


## Notes the seen enemy units within `radius` (milli-tiles) of `at` that are not noted yet.
static func watch(view: PlayerView, memory: AiMemory, at: Vector2i, radius: int) -> void:
	for id: int in memory.seen_unit_id:
		if memory.counter_ids.has(id):
			continue
		var row: int = view.row_of(id)
		if row < 0:
			continue
		var gap: Vector2i = view.row_pos(row) - at
		if gap.x * gap.x + gap.y * gap.y > radius * radius:
			continue
		memory.counter_ids.append(id)
		memory.counter_values.append(AiIntel.value_of(view, row))


## The threat is over: judges the noted units and clears them. True when a counter is now due.
static func settle(view: PlayerView, memory: AiMemory, loss_percent: int, min_value: int) -> bool:
	var noted: int = 0
	var lost: int = 0
	for at: int in memory.counter_ids.size():
		noted += memory.counter_values[at]
		if view.row_of(memory.counter_ids[at]) < 0:
			lost += memory.counter_values[at]
	memory.counter_ids = PackedInt32Array()
	memory.counter_values = PackedInt32Array()
	if noted <= 0 or noted < min_value or lost * 100 < noted * loss_percent:
		return false
	memory.counter_due = true
	return true


## One ARMY think, before the threat's own handling: a new threat clears a counter still due and
## notes the enemy near it; the end of one judges what was noted. `level` is (loss percent, least
## value).
static func run(
	view: PlayerView, memory: AiMemory, threat: int, radius: int, level: Vector2i
) -> void:
	if threat >= 0:
		if memory.threat_first_tick == AiMemory.NONE:
			memory.counter_due = false
		watch(view, memory, view.row_pos(threat), radius)
	elif not memory.counter_ids.is_empty():
		settle(view, memory, level.x, level.y)
