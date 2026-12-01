extends GdUnitTestSuite
## Plan P508 (ADR 0041 section 7, ADR 0046): the asset scan for everything under assets/audio/.
## Every file has a row in assets/CREDITS.md with a source and an allowed licence (CC0 1.0, CC BY
## 3.0 or 4.0, or "This repository (tools/sfxgen)" or "(tools/musgen)" with "All rights reserved
## (AppCode ApS)"; under assets/audio/voice/, and only there, the ElevenLabs marking of ADR 0057
## section 5; an ElevenLabs Music file marked AI-made under ADR 0058 §9, whose row carries the
## release gate); sound effects and voice lines are mono 16-bit WAV at 22,050 or 44,100 Hz that
## never reach full scale, except the commander and annoyed lines, Ogg Vorbis mono at 22,050 Hz
## without a loop (ADR 0057 Amendment 1, A4); music is Ogg Vorbis; all audio together stays inside
## the 20 MiB budget; no stream a cue names is missing and no file is left unused. The scan proves
## a row exists and is allowed; it cannot prove it true.

const AUDIO: String = "res://assets/audio"
const CREDITS: String = "res://assets/CREDITS.md"
const CUES: String = "res://data/audio_cues.tres"
## 20 MiB (plan row M3, 2026-11-30): Michael kept all 12 in-match tracks at about 1 MB each, so
## the budget follows his decision. It was 12 MiB; all audio is 16.1 MiB with the 12 tracks.
const BUDGET_BYTES: int = 20 * 1024 * 1024
## ADR 0058 §9: the marking of an ElevenLabs Music file and the release-gate text its row carries.
const ELEVEN_MUSIC_MARK: String = (
	"AI-made with ElevenLabs Music (paid plan, commercial licence),"
	+ " no copyright claimed by AppCode ApS"
)
const RELEASE_GATE: String = (
	"not for public or commercial distribution" + " until the release gate in ADR 0058 §8 is met"
)
const RATES: Array[int] = [22050, 44100]
## Files Godot or the repository keeps beside the audio that are not audio.
## ADR 0057 section 5: the unit voice lines, their source cell and their exact licence cell.
const VOICE: String = AUDIO + "/voice/"
const VOICE_SOURCE: String = "ElevenLabs API (text to speech), account of AppCode ApS"
const VOICE_MARK: String = (
	"AI-made with ElevenLabs (paid plan, commercial licence),"
	+ " no copyright claimed by AppCode ApS"
)
const SKIPPED_SUFFIXES: Array[String] = [".import", ".uid", ".gitkeep", ".md", ".txt"]


func test_every_audio_file_has_a_credits_row() -> void:
	var rows: Array[PackedStringArray] = _credit_rows()
	for file: String in _audio_files():
		var row: PackedStringArray = _row_for(rows, file)
		assert_int(row.size()).override_failure_message("no CREDITS row for " + file).is_greater(0)


func test_every_row_has_an_allowed_licence_and_a_source() -> void:
	var rows: Array[PackedStringArray] = _credit_rows()
	for file: String in _audio_files():
		var row: PackedStringArray = _row_for(rows, file)
		if row.is_empty():
			continue  # reported by the test above
		var author: String = row[1].strip_edges()
		var source: String = row[2].strip_edges()
		var licence: String = row[3].strip_edges()
		assert_str(author).override_failure_message("author missing: " + file).is_not_empty()
		if file.begins_with(VOICE):
			assert_str(source).override_failure_message("voice source: " + file).is_equal(
				VOICE_SOURCE
			)
			assert_str(licence).override_failure_message("voice licence: " + file).is_equal(
				VOICE_MARK
			)
		elif licence == ELEVEN_MUSIC_MARK:
			assert_str(source).override_failure_message("source: " + file).starts_with(
				"ElevenLabs Music, generated "
			)
			(
				assert_bool(row[4].contains(RELEASE_GATE))
				. override_failure_message("the release gate is missing: " + file)
				. is_true()
			)
		elif _is_generated(source):
			(
				assert_str(licence)
				. override_failure_message("generated audio must be all rights reserved: " + file)
				. is_equal("All rights reserved (AppCode ApS)")
			)
		else:
			(
				assert_str(source)
				. override_failure_message("source must be the file's own page URL: " + file)
				. starts_with("https://")
			)
			(
				assert_bool(_allowed_licence(licence))
				. override_failure_message("licence not allowed for " + file + ": " + licence)
				. is_true()
			)


func test_formats_follow_the_folder() -> void:
	for file: String in _audio_files():
		var extension: String = file.get_extension().to_lower()
		if file.begins_with(AUDIO + "/sfx/"):
			assert_str(extension).override_failure_message("sfx must be WAV: " + file).is_equal(
				"wav"
			)
		elif file.begins_with(VOICE):
			# ADR 0057 Amendment 1, A4: the unit lines are WAV, the commander and annoyed lines Ogg.
			(
				assert_array(["wav", "ogg"])
				. override_failure_message("voice must be WAV or OGG: " + file)
				. contains([extension])
			)
			if extension == "ogg":
				_assert_voice_ogg(file)
		elif file.begins_with(AUDIO + "/music/"):
			assert_str(extension).override_failure_message("music must be OGG: " + file).is_equal(
				"ogg"
			)
		else:
			fail("audio outside assets/audio/sfx, music and voice: " + file)


func test_sfx_wav_files_are_mono_16_bit_at_an_allowed_rate_below_full_scale() -> void:
	for file: String in _audio_files():
		if file.get_extension().to_lower() != "wav":
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(file)
		var info: Dictionary = _wav_info(bytes)
		(
			assert_bool(info.has("error"))
			. override_failure_message(file + ": " + str(info.get("error", "")))
			. is_false()
		)
		if info.has("error"):
			continue
		assert_int(int(info["format"])).override_failure_message(file + " not PCM").is_equal(1)
		assert_int(int(info["channels"])).override_failure_message(file + " not mono").is_equal(1)
		assert_int(int(info["bits"])).override_failure_message(file + " not 16 bit").is_equal(16)
		assert_array(RATES).override_failure_message(file + " rate " + str(info["rate"])).contains(
			[int(info["rate"])]
		)
		assert_int(int(info["data_size"])).override_failure_message(file + " empty").is_greater(0)
		var peak: int = _peak(bytes, int(info["data_start"]), int(info["data_size"]))
		assert_int(peak).override_failure_message(file + " reaches full scale").is_less(32767)


## The ElevenLabs marking never leaves assets/audio/voice/: a row that carries it names only
## voice files (ADR 0057 section 1: no AI audio for anything else).
func test_the_voice_marking_is_only_on_voice_rows() -> void:
	for row: PackedStringArray in _credit_rows():
		if row[3].strip_edges() == ELEVEN_MUSIC_MARK:
			# ADR 0058 section 9: ElevenLabs Music rows name one file under assets/audio/music/.
			(
				assert_str(row[0].split("`", false)[0])
				. override_failure_message("ElevenLabs Music row outside music: " + row[0])
				. starts_with(AUDIO.trim_prefix("res://") + "/music/")
			)
		elif row[3].contains("ElevenLabs") or row[2].contains("ElevenLabs"):
			var paths: PackedStringArray = row[0].split("`", false)
			for part: String in paths:
				if part.strip_edges() != "":
					(
						assert_str(part)
						. override_failure_message("ElevenLabs row outside voice: " + row[0])
						. starts_with(VOICE.trim_prefix("res://"))
					)


func test_all_audio_stays_inside_the_budget() -> void:
	var total: int = 0
	for file: String in _audio_files():
		total += FileAccess.get_file_as_bytes(file).size()
	assert_int(total).override_failure_message("audio is %d bytes" % total).is_less_equal(
		BUDGET_BYTES
	)


func test_every_stream_a_cue_names_exists() -> void:
	for path: String in _cue_audio_paths():
		(
			assert_bool(FileAccess.file_exists(path))
			. override_failure_message("missing stream " + path)
			. is_true()
		)


func test_no_audio_file_is_unused() -> void:
	var text: String = _reference_text()
	for file: String in _audio_files():
		(
			assert_bool(text.contains(file))
			. override_failure_message("unused audio file " + file)
			. is_true()
		)


## The credit rows: the cells of each table line of assets/CREDITS.md (at least four).
func _credit_rows() -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	for line: String in FileAccess.get_file_as_string(CREDITS).split("\n"):
		if not line.begins_with("| "):
			continue
		var cells: PackedStringArray = line.trim_prefix("| ").split(" | ")
		if cells.size() >= 4:
			rows.append(cells)
	return rows


## The row that names `file`: its first cell holds the path in backticks, or a folder path ending in
## a slash that the file lies under.
func _row_for(rows: Array[PackedStringArray], file: String) -> PackedStringArray:
	var relative: String = file.trim_prefix("res://")
	for row: PackedStringArray in rows:
		if row[0].contains("`" + relative + "`"):
			return row
	for row: PackedStringArray in rows:
		for part: String in row[0].split("`"):
			if (
				part.begins_with("assets/audio/")
				and part.ends_with("/")
				and relative.begins_with(part)
			):
				return row
	return PackedStringArray()


func _is_generated(source: String) -> bool:
	var lower: String = source.to_lower()
	return (
		lower.begins_with("this repository (tools/sfxgen)")
		or lower.begins_with("this repository (tools/musgen)")
	)


func _allowed_licence(licence: String) -> bool:
	var plain: String = licence.replace("-", " ").to_upper()
	return (
		plain.begins_with("CC0 1.0")
		or plain.begins_with("CC BY 3.0")
		or plain.begins_with("CC BY 4.0")
	)


func _audio_files() -> Array[String]:
	var found: Array[String] = []
	_walk(AUDIO, found)
	found.sort()
	return found


func _walk(folder: String, found: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(folder):
		var skip: bool = false
		for suffix: String in SKIPPED_SUFFIXES:
			if file.ends_with(suffix):
				skip = true
		if not skip:
			found.append(folder + "/" + file)
	for sub: String in DirAccess.get_directories_at(folder):
		_walk(folder + "/" + sub, found)


## Every res://assets/audio path the cue table names as an external resource.
func _cue_audio_paths() -> Array[String]:
	var paths: Array[String] = []
	var expression: RegEx = RegEx.create_from_string('path="(res://assets/audio/[^"]+)"')
	for hit: RegExMatch in expression.search_all(FileAccess.get_file_as_string(CUES)):
		paths.append(hit.get_string(1))
	return paths


## The text a file's path may appear in: the data resources, the audio code and the scenes.
func _reference_text() -> String:
	var text: String = ""
	for folder: String in ["res://data", "res://game/view/audio", "res://scenes"]:
		text += _text_below(folder)
	return text


func _text_below(folder: String) -> String:
	var text: String = ""
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in ["tres", "gd", "tscn"]:
			text += FileAccess.get_file_as_string(folder + "/" + file)
	for sub: String in DirAccess.get_directories_at(folder):
		text += _text_below(folder + "/" + sub)
	return text


## The Ogg check reads the header it means: a mono 22,050 Hz Vorbis file made here passes, and the
## same at 44,100 Hz or in stereo, or imported with a loop, fails. Skipped without ffmpeg.
func test_the_ogg_voice_check_reads_channels_rate_and_loop() -> void:
	var listed: Array = []
	if OS.execute("ffmpeg", ["-hide_banner", "-encoders"], listed) != OK:
		push_warning("skipped: no ffmpeg on this machine")
		return
	var dir: String = ProjectSettings.globalize_path("user://ogg_check")
	DirAccess.make_dir_recursive_absolute(dir)
	var cases: Dictionary = {"good": ["1", "22050", false], "stereo": ["2", "22050", false]}
	cases.merge({"fast": ["1", "44100", false], "looped": ["1", "22050", true]})
	for name: String in cases:
		var path: String = dir.path_join(name + ".ogg")
		var args: Array[String] = ["-loglevel", "error", "-y", "-f", "lavfi"]
		args.append_array(["-i", "sine=frequency=440:duration=0.3", "-c:a", "libvorbis"])
		args.append_array(["-ac", cases[name][0], "-ar", cases[name][1], path])
		assert_int(OS.execute("ffmpeg", args)).is_equal(0)
		var config: ConfigFile = ConfigFile.new()
		config.set_value("params", "loop", cases[name][2])
		config.save(path + ".import")
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
		var at: int = bytes.find(0x01)
		while bytes.slice(at + 1, at + 7).get_string_from_ascii() != "vorbis":
			at = bytes.find(0x01, at + 1)
		var good: bool = (
			bytes[at + 11] == 1
			and bytes.decode_u32(at + 12) == 22050
			and not config.get_value("params", "loop")
		)
		assert_bool(good).override_failure_message(name).is_equal(name == "good")
		if name == "good":
			_assert_voice_ogg(path)  # Passes without a failure.


## An Ogg voice line (ADR 0057 Amendment 1, A4): one Vorbis stream, mono, at 22,050 Hz (read from
## the identification header of the first page), imported without a loop.
func _assert_voice_ogg(file: String) -> void:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(file)
	var at: int = bytes.find(0x01)  # The identification packet: 0x01 then "vorbis".
	while at >= 0 and bytes.slice(at + 1, at + 7).get_string_from_ascii() != "vorbis":
		at = bytes.find(0x01, at + 1)
	(
		assert_bool(bytes.slice(0, 4).get_string_from_ascii() == "OggS" and at >= 0)
		. override_failure_message(file + " is not Ogg Vorbis")
		. is_true()
	)
	if at < 0:
		return
	assert_int(bytes[at + 11]).override_failure_message(file + " not mono").is_equal(1)
	assert_int(bytes.decode_u32(at + 12)).override_failure_message(file + " rate").is_equal(22050)
	var config: ConfigFile = ConfigFile.new()
	(
		assert_int(config.load(file + ".import"))
		. override_failure_message(file + " has no .import")
		. is_equal(OK)
	)
	(
		assert_bool(config.get_value("params", "loop", true))
		. override_failure_message(file + " loops")
		. is_false()
	)


## The fmt and data chunks of a RIFF WAVE file, or {"error": ...}.
func _wav_info(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return {"error": "not a RIFF file"}
	if bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return {"error": "not a WAVE file"}
	var info: Dictionary = {}
	var at: int = 12
	while at + 8 <= bytes.size():
		var tag: String = bytes.slice(at, at + 4).get_string_from_ascii()
		var size: int = bytes.decode_u32(at + 4)
		if tag == "fmt " and at + 24 <= bytes.size():
			info["format"] = bytes.decode_u16(at + 8)
			info["channels"] = bytes.decode_u16(at + 10)
			info["rate"] = bytes.decode_u32(at + 12)
			info["bits"] = bytes.decode_u16(at + 22)
		elif tag == "data":
			info["data_start"] = at + 8
			info["data_size"] = mini(size, bytes.size() - at - 8)
			break
		at += 8 + size + (size & 1)
	if not (info.has("format") and info.has("data_start")):
		return {"error": "no fmt or data chunk"}
	return info


func _peak(bytes: PackedByteArray, start: int, size: int) -> int:
	var peak: int = 0
	var at: int = start
	while at + 2 <= start + size:
		peak = maxi(peak, absi(bytes.decode_s16(at)))
		at += 2
	return peak
