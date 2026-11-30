extends GdUnitTestSuite
## The 12 in-match tracks (plan row M3, ADR 0058 section 9): every catalog entry has its file, its
## entry in `tools/elevenmusic/manifest.json` agrees with the catalog and the file (loop start,
## loop end, whole bars, the development licence), and each loop seam plays on with no gap.

const MANIFEST: String = "res://tools/elevenmusic/manifest.json"
const TRACK_COUNT: int = 12
const RATE: float = 44100.0
## The seam check of test_music_assets.gd: the audio decoded across the loop end must match the
## audio decoded from the loop start within this drift, allowing a slip of a few frames.
const SEAM_S: float = 0.25
const SEAM_TOLERANCE: float = 0.02
const SEAM_SLIP: int = 2
## The analysis that chose each loop compares the bars before the two loop points; below this the
## seam would be audible (manifest `seam_similarity`).
const MIN_SIMILARITY: float = 0.75


func _catalog() -> MusicCatalog:
	return load(MusicCatalog.DEFAULT_PATH) as MusicCatalog


func _entries() -> Dictionary:
	var by_id: Dictionary = {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	for entry: Variant in (data as Dictionary)["files"]:
		by_id[StringName(str((entry as Dictionary)["id"]))] = entry
	return by_id


func test_every_catalog_track_has_its_file() -> void:
	var catalog: MusicCatalog = _catalog()
	assert_int(catalog.tracks.size()).is_equal(TRACK_COUNT)
	assert_int(catalog.available().size()).is_equal(TRACK_COUNT)


func test_the_manifest_agrees_with_the_catalog_and_the_files() -> void:
	var entries: Dictionary = _entries()
	for track: MusicTrackDef in _catalog().tracks:
		(
			assert_bool(entries.has(track.id))
			. override_failure_message("no entry " + track.id)
			. is_true()
		)
		if not entries.has(track.id):
			continue
		var entry: Dictionary = entries[track.id]
		assert_str("res://" + str(entry["file"])).is_equal(track.path)
		assert_int(int(entry["loop_start_ms"])).is_equal(track.loop_start_ms)
		var stream: AudioStream = load(track.path) as AudioStream
		var end: float = float(entry["loop_end_sample"]) / RATE
		assert_float(stream.get_length()).override_failure_message(track.id).is_equal_approx(
			end, 2048.0 / RATE
		)
		var bar_s: float = float(entry["bar_ms_measured"]) / 1000.0
		var bars: float = (end - track.loop_start_ms / 1000.0) / bar_s
		assert_float(bars).override_failure_message(track.id).is_equal_approx(
			float(entry["loop_bars"]), 0.02
		)
		assert_int(int(entry["loop_bars"]) % 4).override_failure_message(track.id).is_equal(0)
		assert_float(float(entry["seam_similarity"])).is_greater_equal(MIN_SIMILARITY)
		assert_str(str(entry["music_licence"])).is_equal("creator-dev")


func test_every_seam_plays_on_with_no_gap() -> void:
	var catalog: MusicCatalog = _catalog()
	for track: MusicTrackDef in catalog.tracks:
		var stream: AudioStream = catalog.stream_for(track.id)
		assert_object(stream).override_failure_message("no stream " + track.id).is_not_null()
		if stream == null:
			continue
		var drift: float = _seam_drift(stream, track.loop_start_ms / 1000.0)
		assert_float(drift).override_failure_message("%s drift %f" % [track.id, drift]).is_less(
			SEAM_TOLERANCE
		)


func _seam_drift(stream: AudioStream, loop_start: float) -> float:
	var frames: int = int(SEAM_S * RATE)
	var across: AudioStreamPlayback = stream.instantiate_playback()
	across.start(stream.get_length() - SEAM_S)
	var after: PackedVector2Array = across.mix_audio(1.0, 2 * frames).slice(frames)
	var straight: AudioStreamPlayback = stream.instantiate_playback()
	straight.start(loop_start)
	var fresh: PackedVector2Array = straight.mix_audio(1.0, frames)
	var best: float = INF
	for lag: int in range(-SEAM_SLIP, SEAM_SLIP + 1):
		var diff: float = 0.0
		var level: float = 0.0
		for i: int in range(SEAM_SLIP, frames - SEAM_SLIP):
			diff += (after[i] - fresh[i + lag]).length_squared()
			level += fresh[i + lag].length_squared()
		if level > 0.0:
			best = minf(best, sqrt(diff / level))
	return best
