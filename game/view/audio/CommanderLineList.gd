class_name CommanderLineList
extends Resource
## The spoken lines of one commander event for one side (ADR 0057 Amendment 1), played in turn.
## `unit_ready` has one list per count bucket: the list with the largest `count_min` at or under the
## merged count answers (1, 2, 3, 4 and more). View data only, never loaded by `game/sim`.

## One of `CommanderEventDef.IDS`.
@export var event: StringName = &""
## The smallest merged count this list answers (1 for every event but the `unit_ready` buckets).
@export var count_min: int = 1
@export var streams: Array[AudioStream] = []
