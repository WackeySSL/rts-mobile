class_name MusicCatalog
extends Resource
## The in-match music tracks of the picker (plan row M4): `res://data/music/match_tracks.tres`,
## reached through `AudioSettings.match_catalog`. A track whose file is not in the build is left
## out, so the catalog can list the tracks before their asset PR lands. View only.

const DEFAULT_PATH: String = "res://data/music/match_tracks.tres"

@export var tracks: Array[MusicTrackDef] = []
## Shuffle moves to the next track when the current one has looped this many times. 1: each track
## is heard once through (about 2 min: its intro, then its A and B sections), which keeps a
## 15-minute match varied without cutting a track short; a second pass would add no new material.
@export var shuffle_loops: int = 1

## Loaded streams by id: copies, so the loop flags set here never change the shared resource.
var _streams: Dictionary[StringName, AudioStream] = {}


## The tracks that can play in this build, in catalog order.
func available() -> Array[MusicTrackDef]:
	var out: Array[MusicTrackDef] = []
	for track: MusicTrackDef in tracks:
		if (
			_streams.has(track.id)
			or (not track.path.is_empty() and ResourceLoader.exists(track.path))
		):
			out.append(track)
	return out


func find(id: StringName) -> MusicTrackDef:
	for track: MusicTrackDef in available():
		if track.id == id:
			return track
	return null


## The track's stream, looping from its loop start; null when it is not in the build.
func stream_for(id: StringName) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var track: MusicTrackDef = find(id)
	if track == null:
		return null
	var stream: AudioStream = (load(track.path) as AudioStream).duplicate()
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.set(&"loop", true)
		stream.set(&"loop_offset", track.loop_start_ms / 1000.0)
	_streams[id] = stream
	return stream


## Tests: a fixture stream for `id`, so no file is needed.
func put_stream_for_tests(id: StringName, stream: AudioStream) -> void:
	_streams[id] = stream
