class_name UiSoundsDef
extends Resource
## The interface sounds of `UiSounds` (ADR 0041 section 4): one stream, level and priority per
## cue. The instance is `res://data/audio_ui_sounds.tres` (CLAUDE.md rule 5). A cue without a
## stream stays silent. View only, never in `defs_hash`.

@export var click_stream: AudioStream
@export var click_db: float = 0.0
@export var click_priority: int = 0
@export var back_stream: AudioStream
@export var back_db: float = 0.0
@export var back_priority: int = 0
@export var confirm_stream: AudioStream
@export var confirm_db: float = 0.0
@export var confirm_priority: int = 0
@export var refuse_stream: AudioStream
@export var refuse_db: float = 0.0
@export var refuse_priority: int = 0
## A building's repair is switched on.
@export var mend_stream: AudioStream
@export var mend_db: float = 0.0
@export var mend_priority: int = 1
## Command types whose button gives no click because a sound of their own always follows: the sim's
## cue (a building placed, a building sold), the strike's launch and the result sting (a
## surrender). Not QUEUE: the commander's line does not answer every one (cooldown, switch off), so
## the card keeps its tap. `Command.Type` values.
@export var silent_commands: PackedInt32Array = PackedInt32Array()
## Voices one cue may hold at once on the Ui bus; a new one replaces its own oldest.
@export var max_voices: int = 1
