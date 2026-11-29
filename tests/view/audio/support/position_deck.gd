extends MusicDeck
## Test support (plan row M4): a deck whose playback position the test sets, to make a loop wrap
## without frames. It records the track it is asked for and never plays a stream. Not a test suite.

var pos: float = 0.0
var now: StringName = &""


func play_stream(id: StringName, _stream: AudioStream) -> bool:
	if id == now:
		return false
	now = id
	return true


func current() -> StringName:
	return now


func front_position() -> float:
	return pos
