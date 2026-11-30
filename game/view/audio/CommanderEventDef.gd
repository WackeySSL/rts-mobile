class_name CommanderEventDef
extends Resource
## One commander event (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice section 2): how a
## spoken report of the local player's own match competes for the one commander line. View data
## only, never loaded by `game/sim` and not in `defs_hash`. The instances live in
## `res://data/audio_commander_settings.tres` (CLAUDE.md rule 5); the ids below are the fixed set
## the watcher (CommanderWatch), the wiring and the line files name.

const QUEUED_STRUCTURE: StringName = &"queued_structure"
const QUEUED_UNIT: StringName = &"queued_unit"
const QUEUED_RESEARCH: StringName = &"queued_research"
const STRUCTURE_READY: StringName = &"structure_ready"
const STRUCTURE_PLACED: StringName = &"structure_placed"
const UNIT_READY: StringName = &"unit_ready"
const CANT_AFFORD: StringName = &"cant_afford"
const LOW_POWER: StringName = &"low_power"
const BASE_ATTACKED: StringName = &"base_attacked"
const UNITS_ATTACKED: StringName = &"units_attacked"
const BUILDING_LOST: StringName = &"building_lost"
const RESEARCH_DONE: StringName = &"research_done"
const STRIKE_READY: StringName = &"strike_ready"
## Every event id, in the plan's order (E1 to E10).
const IDS: Array[StringName] = [
	QUEUED_STRUCTURE,
	QUEUED_UNIT,
	QUEUED_RESEARCH,
	STRUCTURE_READY,
	STRUCTURE_PLACED,
	UNIT_READY,
	CANT_AFFORD,
	LOW_POWER,
	BASE_ATTACKED,
	UNITS_ATTACKED,
	BUILDING_LOST,
	RESEARCH_DONE,
	STRIKE_READY,
]

## One of `IDS`.
@export var id: StringName = &""
## 1 (lowest) to 5: the waiting line with the highest priority plays first, the oldest on a tie.
@export var priority: int = 1
## An offer within this long of the last time a line of this event played is dropped.
@export var cooldown_ms: int = 0
## Offers within this long of the first waiting one join it (a count); 0: a later offer is dropped
## while one waits.
@export var merge_ms: int = 0
## A waiting line older than this is dropped unheard.
@export var stale_ms: int = 1000
## Whether this line may cut a playing line of `CommanderVoiceSettings.cut_over_max` or lower (a
## unit line counts as priority 0).
@export var cuts_in: bool = false
## Events this one silences: an offer of this event clears their waiting line, and their offers are
## dropped for `suppress_ms` after this event's line starts.
@export var suppresses: Array[StringName] = []
@export var suppress_ms: int = 0
