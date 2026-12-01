extends LinePlayer
## A LinePlayer that counts the lines it is asked for and plays none (test_unit_voices.gd): the
## engine makes a playback object per `play()`, so the object guard watches UnitVoices' own work
## only. A file of its own: an inner class with a script base is not allowed
## (test_inner_classes_extend_engine_classes).

var plays: int = 0


func play_line(
	_stream: AudioStream,
	_volume: float = 0.0,
	_pitch: float = 1.0,
	_duck_db: float = 0.0,
	_release_ms: int = 0,
	_music_duck_db: float = 0.0
) -> bool:
	plays += 1
	return true
