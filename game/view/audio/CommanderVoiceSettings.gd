class_name CommanderVoiceSettings
extends Resource
## Every number of the commander voice (ADR 0057 Amendment 1, plan 2026-11-30-commander-voice
## sections 2 and 3): the events, the gap between lines, the quiet start of a match, the duck of the
## music and the effects under a line, the cut rule and which faction speaks with which set. View
## only, never loaded by `game/sim` and not in `defs_hash`. The instance is
## `res://data/audio_commander_settings.tres` (CLAUDE.md rule 5).

## One def per id of `CommanderEventDef.IDS`.
@export var events: Array[CommanderEventDef] = []
## A waiting line starts no sooner than this after the last line (commander or unit) ended.
@export var gap_ms: int = 300
## No offer is taken this long after a match's first tick.
@export var start_quiet_ms: int = 2000
## The Music and Sfx buses are lowered by these while a commander line plays (Ui is not), and come
## back over the release.
@export var music_duck_db: float = 8.0
@export var sfx_duck_db: float = 6.0
@export var duck_release_ms: int = 250
## A line whose event `cuts_in` may cut a playing line of this priority or lower (a unit line is 0).
@export var cut_over_max: int = 3
## Faction id (as the sim's `faction_ids`, `fossil`, `renew`) -> its commander lines.
@export var sets: Dictionary[StringName, CommanderLineSet] = {}


## The def of `id`, null when none.
func event_of(id: StringName) -> CommanderEventDef:
	for def: CommanderEventDef in events:
		if def.id == id:
			return def
	return null


## The set of `faction`, or null when none is mapped.
func set_of(faction: StringName) -> CommanderLineSet:
	return sets.get(faction) as CommanderLineSet
