class_name TimeoutLeaderDef
extends Resource
## The balance report's tiebreak for a timed-out match (row 206, Michael 2026-12-16: the standoff
## closes on the game side; report only). The instance is res://data/dev/timeout_leader.tres, read
## by tests/smoke/timeout_leader_summary.gd; no game rule reads it. Each player's score at the cap
## is `base_weight` percent of its buildings' value plus `army_weight` percent of its armed units'
## value (cost scaled by hp, the record's `end_value`); the higher score leads, unless the lower
## one is within `even_percent` of the higher, which is even.

@export var base_weight: int = 100
@export var army_weight: int = 100
@export var even_percent: int = 10
