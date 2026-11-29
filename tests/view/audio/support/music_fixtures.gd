extends RefCounted
## Test support (plan row M4): generated streams and a catalog of fixture tracks, so the in-match
## music runs without the M3 files. Not a test suite.


static func stream(loop: bool) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	var data: PackedByteArray = PackedByteArray()
	data.resize(8000)
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = 8000
	return wav


## `count` tracks `t01`.. with titles of the shipped catalog's length, every one with a stream.
static func catalog(count: int, loop: bool = true) -> MusicCatalog:
	var out: MusicCatalog = MusicCatalog.new()
	for i: int in count:
		var track: MusicTrackDef = MusicTrackDef.new()
		track.id = StringName("t%02d" % (i + 1))
		track.title = "Fixture Track %02d" % (i + 1)
		track.bpm = 90 + 5 * i
		out.tracks.append(track)
		out.put_stream_for_tests(track.id, stream(loop))
	return out


## A copy of the shipped audio settings with the fixture catalog and generated menu music.
static func settings(tracks: MusicCatalog) -> AudioSettings:
	var out: AudioSettings = (load("res://data/audio_settings.tres") as AudioSettings).duplicate()
	out.fade_ms = 0
	out.music_tracks = {
		&"menu": stream(true),
		&"battle": stream(true),
		&"victory": stream(false),
		&"defeat": stream(false),
	}
	out.match_catalog = tracks
	return out


## A fresh AudioService on `settings`, not yet in the tree.
static func service(with: AudioSettings) -> Node:
	var node: Node = (load("res://game/view/audio/audio_service.gd") as GDScript).new()
	node.set("settings", with)
	node.set("ad_service_name", &"NoAdsForMatchMusicTests")
	return node
