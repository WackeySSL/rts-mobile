class_name LinePlayer
extends AudioStreamPlayer
## The one player of the unit voice lines (ADR 0057 section 9), on the Voice bus: `AudioService`
## makes it at its `_ready` and stops it on a mute reason or Voices step 0. A line lowers the Sfx
## bus (the service's `sfx_duck_db`) for its length and lets it back over the release. Which line
## may start is `UnitVoices`' decision; this only plays.

## The `AudioService` that owns it: what may play, and the Sfx duck.
var service: Node

var _duck_db: float = 0.0  ## The duck this line set.
var _hold_s: float = 0.0  ## Left of the line's length; the release follows.
var _release_s: float = 0.0
var _released_s: float = 0.0  ## Of the release, gone so far.


func _init() -> void:
	bus = &"Voice"
	set_process(false)


## Plays `stream`, replacing the line that plays, and ducks Sfx by `duck_db` for the line's length
## and `release_ms` after. Returns whether it started (false while muted or Voices is 0).
func play_line(
	stream: AudioStream,
	volume: float = 0.0,
	pitch: float = 1.0,
	duck_db: float = 0.0,
	release_ms: int = 0
) -> bool:
	if stream == null or service == null or not service.call(&"can_play", bus):
		return false
	stop()
	self.stream = stream
	volume_db = volume
	pitch_scale = pitch
	play()
	_duck_db = duck_db
	_hold_s = stream.get_length() / maxf(pitch, 0.01)
	_release_s = maxf(release_ms / 1000.0, 0.001)
	_released_s = 0.0
	service.set(&"sfx_duck_db", duck_db)
	set_process(duck_db != 0.0)
	return true


## Stops the line and lifts the duck at once.
func stop_line() -> void:
	stop()
	set_process(false)
	if service != null:
		service.set(&"sfx_duck_db", 0.0)


## The duck holds for the line and then ramps back over the release (no tween: a line allocates
## nothing).
func _process(delta: float) -> void:
	if _hold_s > 0.0:
		_hold_s -= delta
		return
	_released_s += delta
	var left: float = clampf(1.0 - _released_s / _release_s, 0.0, 1.0)
	service.set(&"sfx_duck_db", _duck_db * left)
	if left <= 0.0:
		set_process(false)
