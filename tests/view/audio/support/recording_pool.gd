extends VoicePool
## A VoicePool that records each world player start (row 211 suites): the frame, the slot, the
## stream, the point, the volume, the pitch and whether the player was stopped first, in the order
## the starts happen. Not a test suite.

var starts: Array[Array] = []


func _start(
	index: int,
	stream: AudioStream,
	position: Vector2,
	volume_db: float,
	pitch_scale: float,
	stop: bool
) -> void:
	starts.append([int(frame_clock.call()), index, stream, position, volume_db, pitch_scale, stop])
	super(index, stream, position, volume_db, pitch_scale, stop)
