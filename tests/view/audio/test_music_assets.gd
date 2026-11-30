extends GdUnitTestSuite
## The shipped music (plan row P506, ADR 0041 section 5): the four ids are in `music_tracks`, the
## loops are as long as their bars say and loop, the stings are the sting ids and do not loop.
## The `menu` track is ElevenLabs Music (ADR 0058 section 9, plan row M2): its loop points come from
## `tools/elevenmusic/manifest.json`, the loop spans whole bars, and the seam plays on with no gap.

const SETTINGS: String = "res://data/audio_settings.tres"
const PARAMS: String = "res://tools/musgen/params/%s.tres"
## One Vorbis frame at the 32 kHz the pieces are rendered at.
const FRAME_S: float = 2048.0 / 32000.0
const LOOPS: Array[StringName] = [&"menu", &"battle"]
## The loops musgen renders (their length comes from the parameters); `menu` is no longer one.
const MUSGEN_LOOPS: Array[StringName] = [&"battle"]
const MANIFEST: String = "res://tools/elevenmusic/manifest.json"
## Seam check: how much audio is decoded on each side of the loop end, and how far a frame decoded
## across the seam may drift from the same frame decoded straight from the loop start.
const SEAM_S: float = 0.25
const SEAM_TOLERANCE: float = 0.02
## Frames the decode across the seam may slip against the straight one (float start rounding).
const SEAM_SLIP: int = 2
const STINGS: Array[StringName] = [&"victory", &"defeat"]


func _settings() -> AudioSettings:
	return load(SETTINGS) as AudioSettings


func test_music_tracks_holds_the_four_pieces() -> void:
	var tracks: Dictionary[StringName, AudioStream] = _settings().music_tracks
	for id: StringName in LOOPS + STINGS:
		assert_object(tracks.get(id)).override_failure_message("no track " + id).is_not_null()
	assert_int(tracks.size()).is_equal(4)


func test_each_loop_is_as_long_as_its_bars_and_loops() -> void:
	for id: StringName in MUSGEN_LOOPS:
		var params: MusicParams = load(PARAMS % id) as MusicParams
		var stream: AudioStreamOggVorbis = _settings().music_tracks[id] as AudioStreamOggVorbis
		var expected: float = params.bars * 4.0 * 60.0 / params.bpm
		assert_float(stream.get_length()).is_equal_approx(expected, FRAME_S)
		assert_bool(stream.loop).override_failure_message(id + " must loop").is_true()
		assert_float(stream.loop_offset).is_equal(0.0)


func test_the_stings_are_listed_and_do_not_loop() -> void:
	var settings: AudioSettings = _settings()
	for id: StringName in STINGS:
		assert_bool(settings.sting_ids.has(id)).is_true()
		assert_bool((settings.music_tracks[id] as AudioStreamOggVorbis).loop).is_false()
		var length: float = settings.music_tracks[id].get_length()
		assert_float(length).is_between(6.0, 8.5)
	for id: StringName in LOOPS:
		assert_bool(settings.sting_ids.has(id)).is_false()


func _menu_entry() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	for entry: Variant in (data as Dictionary)["files"]:
		if (entry as Dictionary)["id"] == "menu":
			return entry
	return {}


func test_the_menu_theme_loops_on_whole_bars_from_its_manifest() -> void:
	var entry: Dictionary = _menu_entry()
	assert_bool(entry.is_empty()).override_failure_message("no menu entry").is_false()
	var stream: AudioStreamOggVorbis = _settings().music_tracks[&"menu"] as AudioStreamOggVorbis
	assert_str(stream.resource_path).is_equal("res://" + str(entry["file"]))
	var rate: float = float(entry["sample_rate"])
	var start: float = float(entry["loop_start_sample"]) / rate
	var end: float = float(entry["loop_end_sample"]) / rate
	assert_bool(stream.loop).is_true()
	assert_float(stream.loop_offset).is_equal_approx(start, 0.0001)
	assert_float(stream.get_length()).is_equal_approx(end, 2048.0 / rate)
	var bars: float = (end - start) / (float(entry["bar_ms_measured"]) / 1000.0)
	assert_float(bars).is_equal_approx(float(entry["loop_bars"]), 0.01)
	assert_str(str(entry["music_licence"])).is_equal("creator-dev")


## The seam: decoding across the loop end gives the same audio as decoding from the loop start,
## with no silent gap, so the menu loop never clicks or stops.
func test_the_menu_theme_seam_has_no_gap() -> void:
	var stream: AudioStreamOggVorbis = _settings().music_tracks[&"menu"] as AudioStreamOggVorbis
	var rate: float = 44100.0
	var frames: int = int(SEAM_S * rate)
	var across: AudioStreamPlayback = stream.instantiate_playback()
	across.start(stream.get_length() - SEAM_S)
	var crossed: PackedVector2Array = across.mix_audio(1.0, 2 * frames)
	var straight: AudioStreamPlayback = stream.instantiate_playback()
	straight.start(stream.loop_offset)
	var fresh: PackedVector2Array = straight.mix_audio(1.0, frames)
	assert_int(crossed.size()).is_equal(2 * frames)
	var after: PackedVector2Array = crossed.slice(frames)
	# The start point is a float of seconds, so the decode across may sit a frame or two off the
	# straight one: the seam passes when one of those small shifts matches.
	var drift: float = INF
	for lag: int in range(-SEAM_SLIP, SEAM_SLIP + 1):
		var diff: float = 0.0
		var level: float = 0.0
		for i: int in range(SEAM_SLIP, frames - SEAM_SLIP):
			diff += (after[i] - fresh[i + lag]).length_squared()
			level += fresh[i + lag].length_squared()
		assert_float(level).override_failure_message("the loop start is silent").is_greater(0.0)
		drift = minf(drift, sqrt(diff / level))
	assert_float(drift).override_failure_message("seam drift %f" % drift).is_less(SEAM_TOLERANCE)
	var silent: int = 0
	var longest: int = 0
	for i: int in crossed.size():
		silent = silent + 1 if crossed[i].length() < 0.0005 else 0
		longest = maxi(longest, silent)
	assert_int(longest).override_failure_message("a gap of %d frames" % longest).is_less(
		int(0.005 * rate)
	)
