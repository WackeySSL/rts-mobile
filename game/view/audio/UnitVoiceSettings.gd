class_name UnitVoiceSettings
extends Resource
## Every number of `UnitVoices` (ADR 0057 section 9): the cooldowns, the order-over-select window,
## the duck of the effects under a line, which Commands speak and which faction speaks with which
## set. View only, never loaded by `game/sim` and not in `defs_hash`; the faction map lives here, so
## `FactionDef` and the sim's data stay untouched. The instance is
## `res://data/audio_voice_settings.tres` (CLAUDE.md rule 5).

## No select line within this long of the last one (a re-tap, a quick reselect).
@export var select_cooldown_ms: int = 1200
## No order line within this long of the last one; the target marker still shows.
@export var order_cooldown_ms: int = 800
## An order line may replace a select line that started less than this long ago; any other new
## line is dropped while one plays (never cut in).
@export var order_replaces_select_ms: int = 150
## The Sfx bus is lowered by this much while a line plays, and comes back over the release.
@export var duck_db: float = 4.0
@export var duck_release_ms: int = 120
## UV1: the tap on the same own unit, each within `annoyed_window_ms` of the one before, from which
## on an annoyed line answers instead of a select line; a longer pause, another unit or a new
## selection starts the count again.
@export var annoyed_after_taps: int = 4
@export var annoyed_window_ms: int = 3000
## `Command.Type` values that speak an order line (one per frame, whatever the count).
@export var order_commands: PackedInt32Array = PackedInt32Array()
## The subset of `order_commands` that speaks an attack line.
@export var attack_commands: PackedInt32Array = PackedInt32Array()
## Faction id (as the sim's `faction_ids`, `fossil`, `renew`) -> its line set.
@export var sets: Dictionary[StringName, VoiceSetDef] = {}


## The set of `faction`, or null when none is mapped.
func set_of(faction: StringName) -> VoiceSetDef:
	return sets.get(faction) as VoiceSetDef
