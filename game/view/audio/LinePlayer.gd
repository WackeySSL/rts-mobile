class_name LinePlayer
extends AudioStreamPlayer
## A player of spoken lines (ADR 0057 section 9 and Amendment 1): `AudioService` makes two at its
## `_ready`, `lines` on the Voice bus (the unit lines) and `commander_lines` on Commander, and stops
## each on a mute reason or its bus at step 0. A line lowers the Sfx bus (the service's
## `sfx_duck_db`) and the Music bus (`music_duck_db`) by its own amounts for its length and lets
## them back over the release. Which line may start is `UnitVoices`' or `CommanderVoice`'s
## decision; this only plays. The two never overlap, so their ducks never stack; a player lifts
## only a duck it set.

## The `AudioService` that owns it: what may play, and the ducks.
var service: Node

var _duck_db: float = 0.0  ## The Sfx duck this line set.
var _music_duck_db: float = 0.0  ## The Music duck this line set.
var _ducking: bool = false  ## Whether this player holds a duck now.
var _hold_s: float = 0.0  ## Left of the line's length; the release follows.
var _release_s: float = 0.0
var _released_s: float = 0.0  ## Of the release, gone so far.


func _init() -> void:
	bus = &"Voice"
	set_process(false)


## Plays `stream`, replacing the line that plays, and ducks Sfx by `duck_db` and Music by
## `music_duck_db` for the line's length and `release_ms` after. Returns whether it started (false
## while muted or its bus cannot play).
func play_line(
	stream: AudioStream,
	volume: float = 0.0,
	pitch: float = 1.0,
	duck_db: float = 0.0,
	release_ms: int = 0,
	music_duck_db: float = 0.0
) -> bool:
	if stream == null or service == null or not service.call(&"can_play", bus):
		return false
	stop()
	self.stream = stream
	volume_db = volume
	pitch_scale = pitch
	play()
	if _ducking:
		_set_ducks(0.0)  # The replaced line's duck goes; the new line sets its own.
	_duck_db = duck_db
	_music_duck_db = music_duck_db
	_hold_s = stream.get_length() / maxf(pitch, 0.01)
	_release_s = maxf(release_ms / 1000.0, 0.001)
	_released_s = 0.0
	_ducking = duck_db != 0.0 or music_duck_db != 0.0
	if _ducking:
		_set_ducks(1.0)
	set_process(_ducking)
	return true


## Stops the line and lifts its duck at once.
func stop_line() -> void:
	stop()
	set_process(false)
	if service != null and _ducking:
		_set_ducks(0.0)
	_ducking = false


## The duck holds for the line and then ramps back over the release (no tween: a line allocates
## nothing).
func _process(delta: float) -> void:
	if _hold_s > 0.0:
		_hold_s -= delta
		return
	_released_s += delta
	var left: float = clampf(1.0 - _released_s / _release_s, 0.0, 1.0)
	_set_ducks(left)
	if left <= 0.0:
		_ducking = false
		set_process(false)


## The service's ducks at `share` of this line's own (1 held, 0 lifted).
func _set_ducks(share: float) -> void:
	service.set(&"sfx_duck_db", _duck_db * share)
	service.set(&"music_duck_db", _music_duck_db * share)
