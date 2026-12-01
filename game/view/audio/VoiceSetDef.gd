class_name VoiceSetDef
extends Resource
## One faction's spoken unit lines (ADR 0057 section 9): what `UnitVoices` plays when the local
## player selects own units of that side or gives them an order. View data only, never loaded by
## `game/sim` and not in `defs_hash`. The instances are `res://data/audio/voices_<faction id>.tres`
## (CLAUDE.md rule 5). An empty list means "no lines yet": an order then keeps the order chirp.

## Played when the selection changes to own units of this side.
@export var select_streams: Array[AudioStream] = []
## Played on a move or harvest order (and on an attack while `attack_streams` is empty).
@export var order_streams: Array[AudioStream] = []
## Played on an attack or attack-move order; empty means `order_streams` answer those too.
@export var attack_streams: Array[AudioStream] = []
## UV1: played instead of a select line when the same own unit is tapped again and again
## (`UnitVoiceSettings.annoyed_after_taps`): `annoyed_streams` by any unit, the others by a vehicle
## (wheeled or tracked) or by infantry (foot) only; a unit takes the any list and its own class's in
## one turn. All empty: repeated taps stay silent, as before.
@export var annoyed_streams: Array[AudioStream] = []
@export var annoyed_vehicle_streams: Array[AudioStream] = []
@export var annoyed_infantry_streams: Array[AudioStream] = []
@export var volume_db: float = 0.0
## Each line's pitch is 1.0 plus or minus up to this much (0 = never changed).
@export var pitch_jitter: float = 0.0


## Whether this set answers an order of `attack` kind (an attack line, else an order line).
func has_order_lines(attack: bool) -> bool:
	return not order_lines(attack).is_empty()


## The list an order of `attack` kind takes its line from.
func order_lines(attack: bool) -> Array[AudioStream]:
	return attack_streams if attack and not attack_streams.is_empty() else order_streams
