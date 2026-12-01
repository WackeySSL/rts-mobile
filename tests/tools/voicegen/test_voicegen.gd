extends GdUnitTestSuite
## The voice tool's processing (plan row V2a, ADR 0057 sections 5 and 7), on fixture audio: the
## same raw response and edits give the same WAV, which is mono 16-bit at the line's rate, trimmed,
## faded and peak-normalised to the line's peak; the line files are validated; the command line
## writes the WAVs and the manifest, and `process --check` catches a changed file, a stray WAV and
## a changed manifest. No network call anywhere.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const VoiceLines: GDScript = preload("res://tools/voicegen/VoiceLines.gd")
const VoiceProcess: GDScript = preload("res://tools/voicegen/VoiceProcess.gd")
const FIXTURE_LINES: String = "res://tests/tools/voicegen/fixtures/lines"
const SHIPPED_LINES: String = "res://tools/voicegen/lines"
const RATE: int = 22050

var _dir: String


func before_test() -> void:
	_dir = RunDir.make("test_voicegen")


func after_test() -> void:
	RunDir.remove(_dir)


## 0.2 s of silence, 0.4 s of a 440 Hz tone at half scale, 0.2 s of silence, as s16le at `rate`.
static func _raw(rate: int = RATE) -> PackedByteArray:
	var silence: int = rate / 5
	var tone: int = rate * 2 / 5
	var out: PackedByteArray = PackedByteArray()
	out.resize((silence * 2 + tone) * 2)
	for i: int in tone:
		out.encode_s16((silence + i) * 2, int(16000.0 * sin(TAU * 440.0 * i / rate)))
	return out


func _fixture_file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_LINES + "/fossil.json"))


func _edits(line_index: int = 0) -> Dictionary:
	var file: Dictionary = _fixture_file()
	return VoiceLines.config(file, file["lines"][line_index])["edits"]


## Runs voicegen.gd in a child Godot; returns [exit code, its output].
func _cli(args: Array[String]) -> Array:
	var full: PackedStringArray = [
		"--headless",
		"--path",
		ProjectSettings.globalize_path("res://"),
		"--script",
		"res://tools/voicegen/voicegen.gd",
		"--"
	]
	full.append_array(args)
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), full, output, true)
	return [code, "".join(output)]


func _write(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## A raw folder holding both fixture lines, as gen-voices.sh would leave it.
func _raw_dir() -> String:
	var raw: String = _dir + "/raw"
	var meta: String = JSON.stringify(
		{"date": "2026-11-29", "plan": "starter", "request_id": "r1", "history_item_id": "h1"}
	)
	for line: String in ["fixture_ack", "fixture_radio"]:
		_write(raw + "/fossil/" + line + ".pcm", _raw())
		_write(raw + "/fossil/" + line + ".meta.json", meta.to_utf8_buffer())
	return raw


func _process_args(check: bool) -> Array[String]:
	var args: Array[String] = ["process", "--lines", FIXTURE_LINES, "--raw", _dir + "/raw"]
	args.append_array(["--out", _dir + "/out", "--manifest", _dir + "/manifest.json"])
	if check:
		args.append("--check")
	return args


func test_the_same_raw_response_gives_byte_identical_wavs() -> void:
	var a: Dictionary = VoiceProcess.process(_raw(), RATE, _edits())
	var b: Dictionary = VoiceProcess.process(_raw(), RATE, _edits())
	assert_bool(a.has("wav")).is_true()
	assert_bool(a["wav"] == b["wav"]).is_true()
	var radio: Dictionary = VoiceProcess.process(_raw(), RATE, _edits(1))
	assert_bool(radio["wav"] == a["wav"]).override_failure_message("radio edit ignored").is_false()


func test_the_wav_is_mono_16_bit_trimmed_faded_and_at_the_peak() -> void:
	var edits: Dictionary = _edits()
	var wav: PackedByteArray = VoiceProcess.process(_raw(), RATE, edits)["wav"]
	assert_str(wav.slice(0, 4).get_string_from_ascii()).is_equal("RIFF")
	assert_int(wav.decode_u16(22)).is_equal(1)  # mono
	assert_int(wav.decode_u32(24)).is_equal(int(edits["out_rate"]))
	assert_int(wav.decode_u16(34)).is_equal(16)
	var count: int = wav.decode_u32(40) / 2
	assert_int(wav.size()).is_equal(44 + count * 2)
	# The tone is 0.4 s; the trim keeps it plus the pad on each side, and drops the silence.
	var pad: int = int(float(edits["trim_pad_ms"]) * RATE / 1000.0)
	assert_int(count).is_between(RATE * 2 / 5 - 2, RATE * 2 / 5 + 2 * pad + 2)
	var peak: int = 0
	for i: int in count:
		peak = maxi(peak, absi(wav.decode_s16(44 + i * 2)))
	var target: int = roundi(db_to_linear(float(edits["peak_dbfs"])) * 32767.0)
	assert_int(peak).is_between(target - 1, target)
	assert_int(wav.decode_s16(44)).is_equal(0)  # fade in starts at silence
	assert_int(absi(wav.decode_s16(44 + (count - 1) * 2))).is_less(target / 20)  # fade out


func test_a_raw_response_at_another_rate_is_resampled() -> void:
	var from_44k: Dictionary = VoiceProcess.process(_raw(44100), 44100, _edits())
	var wav: PackedByteArray = from_44k["wav"]
	assert_int(wav.decode_u32(24)).is_equal(RATE)
	assert_int(wav.decode_u32(40) / 2).is_less(RATE)


func test_silence_and_a_too_long_line_are_refused() -> void:
	var silent: PackedByteArray = PackedByteArray()
	silent.resize(RATE * 2)
	assert_bool(VoiceProcess.process(silent, RATE, _edits()).has("error")).is_true()
	var edits: Dictionary = _edits()
	edits["max_seconds"] = 0.1
	assert_bool(VoiceProcess.process(_raw(), RATE, edits).has("error")).is_true()


func test_the_shipped_and_fixture_line_files_are_valid() -> void:
	var shipped: Dictionary = VoiceLines.load_dir(SHIPPED_LINES)
	assert_array(shipped["problems"]).is_empty()
	var factions: Array[String] = []
	for file: Dictionary in shipped["files"]:
		factions.append(str(file["faction"]))
	assert_array(factions).contains_exactly(["fossil", "renew"])
	var fixture: Dictionary = VoiceLines.load_dir(FIXTURE_LINES)
	assert_array(fixture["problems"]).is_empty()
	assert_int(fixture["files"][0]["lines"].size()).is_equal(2)


func test_a_bad_line_file_is_refused() -> void:
	var cases: Dictionary = {
		"cloned voice": ["voices", "fixture_voice", "type", "cloned"],
		"professional voice": ["voices", "fixture_voice", "type", "professional"],
		"full scale": ["edits", "peak_dbfs", 0.0],
		"mp3 format": ["output_format", "mp3_44100_128"],
		"odd rate": ["edits", "out_rate", 16000],
	}
	for name: String in cases:
		var file: Dictionary = _fixture_file()
		var path: Array = cases[name]
		var target: Dictionary = file
		for i: int in path.size() - 2:
			target = target[path[i]]
		target[path[path.size() - 2]] = path[path.size() - 1]
		(
			assert_array(VoiceLines.problems(file, "fossil"))
			. override_failure_message(name)
			. is_not_empty()
		)
	var unknown_voice: Dictionary = _fixture_file()
	unknown_voice["lines"][0]["voice_id"] = "someone_else"
	assert_array(VoiceLines.problems(unknown_voice, "fossil")).is_not_empty()
	assert_array(VoiceLines.problems(_fixture_file(), "renew")).is_not_empty()  # wrong file name


## A commander line (ADR 0057 Amendment 1) names a known event, and `unit_ready` may name its
## count bucket (1 to 4) with a longer `max_seconds` of its own; a unit line names no event. Only a
## commander line's config (and so its manifest entry) carries the event.
func test_a_commander_line_names_a_known_event_and_its_count() -> void:
	var file: Dictionary = _fixture_file()
	var line: Dictionary = file["lines"][0]
	line["kind"] = "commander"
	line["event"] = "unit_ready"
	line["count_min"] = 3
	line["edits"] = {"max_seconds": 2.2}
	assert_array(VoiceLines.problems(file, "fossil")).is_empty()
	var made: Dictionary = VoiceLines.config(file, line)
	assert_array([made["event"], made["count_min"], made["edits"]["max_seconds"]]).is_equal(
		["unit_ready", 3, 2.2]
	)
	assert_bool(VoiceLines.config(file, file["lines"][1]).has("event")).is_false()
	var cases: Dictionary = {
		"no event": ["event", null],
		"unknown event": ["event", "victory_lap"],
		"count on another event": ["event", "low_power"],
		"count 0": ["count_min", 0],
		"count 5": ["count_min", 5],
		"count 2.5": ["count_min", 2.5],
	}
	for name: String in cases:
		var bad: Dictionary = _fixture_file()
		bad["lines"][0].merge({"kind": "commander", "event": "unit_ready", "count_min": 2}, true)
		if cases[name][1] == null:
			bad["lines"][0].erase(cases[name][0])
		else:
			bad["lines"][0][cases[name][0]] = cases[name][1]
		(
			assert_array(VoiceLines.problems(bad, "fossil"))
			. override_failure_message(name)
			. is_not_empty()
		)
	var unit_with_event: Dictionary = _fixture_file()
	unit_with_event["lines"][0]["event"] = "unit_ready"
	assert_array(VoiceLines.problems(unit_with_event, "fossil")).is_not_empty()


## An annoyed line (UV1) names its units (any, vehicle or infantry), which its config carries; no
## other kind names units.
func test_an_annoyed_line_names_its_units() -> void:
	var file: Dictionary = _fixture_file()
	var line: Dictionary = file["lines"][0]
	line["kind"] = "annoyed"
	line["units"] = "vehicle"
	line["edits"] = {"max_seconds": 2.5, "container": "ogg"}
	assert_array(VoiceLines.problems(file, "fossil")).is_empty()
	assert_str(VoiceLines.config(file, line)["units"]).is_equal("vehicle")
	assert_bool(VoiceLines.config(file, file["lines"][1]).has("units")).is_false()
	for units: Variant in [null, "", "aircraft"]:
		var bad: Dictionary = _fixture_file()
		bad["lines"][0]["kind"] = "annoyed"
		if units != null:
			bad["lines"][0]["units"] = units
		(
			assert_array(VoiceLines.problems(bad, "fossil"))
			. override_failure_message(str(units))
			. is_not_empty()
		)
	var select_with_units: Dictionary = _fixture_file()
	select_with_units["lines"][0]["units"] = "any"
	assert_array(VoiceLines.problems(select_with_units, "fossil")).is_not_empty()


func test_requests_write_one_body_per_line_and_refuse_an_unknown_line() -> void:
	var bodies: String = _dir + "/bodies"
	var run: Array = _cli(["requests", "--lines", FIXTURE_LINES, "--body-dir", bodies])
	assert_int(run[0]).override_failure_message(run[1]).is_equal(0)
	assert_str(run[1]).contains("REQ\tfossil\tfixture_ack\tfixture_voice\tgenerated\tpcm_22050\t")
	var body: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(bodies + "/fossil__fixture_ack.json")
	)
	assert_str(body["text"]).is_equal("Fixture line")
	assert_str(body["model_id"]).is_equal("fixture_model")
	assert_float(body["voice_settings"]["stability"]).is_equal(0.5)
	var unknown: Array = _cli(
		["requests", "--lines", FIXTURE_LINES, "--body-dir", bodies, "--line", "nope"]
	)
	assert_int(unknown[0]).is_equal(2)


## A line with the "ogg" container (ADR 0057 Amendment 1, A4) ships as Ogg Vorbis through ffmpeg;
## its record is the processed WAV's hash, so `--check` needs no encoder and passes while that hash
## and the file stand, and fails when the file is gone. A missing encoder is exit 5. Skipped, with
## the reason, where the machine has no ffmpeg with libvorbis.
func test_an_ogg_line_is_encoded_and_checked_by_its_processed_hash() -> void:
	var listed: Array = []
	if OS.execute("ffmpeg", ["-hide_banner", "-encoders"], listed) != OK:
		push_warning("skipped: no ffmpeg on this machine")
		return
	if not str(listed[0]).contains("libvorbis"):
		push_warning("skipped: ffmpeg has no libvorbis")
		return
	_raw_dir()
	var file: Dictionary = _fixture_file()
	file["lines"][0]["edits"] = {"container": "ogg"}
	_write(_dir + "/lines/fossil.json", JSON.stringify(file, "\t", true).to_utf8_buffer())
	var args: Array[String] = ["process", "--lines", _dir + "/lines", "--raw", _dir + "/raw"]
	args.append_array(["--out", _dir + "/out", "--manifest", _dir + "/manifest.json"])
	var made: Array = _cli(args)
	assert_int(made[0]).override_failure_message(made[1]).is_equal(0)
	var ogg_path: String = _dir + "/out/fossil/fixture_ack.ogg"
	var ogg: PackedByteArray = FileAccess.get_file_as_bytes(ogg_path)
	assert_str(ogg.slice(0, 4).get_string_from_ascii()).is_equal("OggS")
	assert_bool(FileAccess.file_exists(_dir + "/out/fossil/fixture_ack.wav")).is_false()
	var entry: Dictionary = _manifest_entries()["fossil/fixture_ack"]
	var processed: PackedByteArray = VoiceProcess.process(_raw(), RATE, _edits())["wav"]
	assert_str(entry["processed_sha256"]).is_equal(VoiceProcess.sha256(processed))
	assert_str(entry["shipped_sha256"]).is_equal(VoiceProcess.sha256(ogg))
	assert_str(entry["shipped"]).ends_with("fixture_ack.ogg")
	var wav_entry: Dictionary = _manifest_entries()["fossil/fixture_radio"]
	assert_bool(wav_entry.has("processed_sha256")).is_false()  # A WAV line keeps its record.
	var check: Array[String] = args.duplicate()
	check.append_array(["--check", "--ffmpeg", _dir + "/no_such_ffmpeg"])
	var checked: Array = _cli(check)
	assert_int(checked[0]).override_failure_message(checked[1]).is_equal(0)
	DirAccess.remove_absolute(ogg_path)
	assert_int(_cli(check)[0]).is_equal(4)
	var no_encoder: Array[String] = args.duplicate()
	no_encoder.append_array(["--ffmpeg", _dir + "/no_such_ffmpeg"])
	var missing: Array = _cli(no_encoder)
	assert_int(missing[0]).is_equal(5)
	assert_str(missing[1]).contains("FFMPEG MISSING")


func _manifest_entries() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_dir + "/manifest.json"))["entries"]


func test_process_writes_the_wavs_and_the_manifest_and_check_finds_changes() -> void:
	_raw_dir()
	var first: Array = _cli(_process_args(false))
	assert_int(first[0]).override_failure_message(first[1]).is_equal(0)
	var wav_path: String = _dir + "/out/fossil/fixture_ack.wav"
	var wav: PackedByteArray = FileAccess.get_file_as_bytes(wav_path)
	assert_bool(wav == VoiceProcess.process(_raw(), RATE, _edits())["wav"]).is_true()
	var manifest: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(_dir + "/manifest.json")
	)
	var entry: Dictionary = manifest["entries"]["fossil/fixture_ack"]
	for key: String in ["text", "voice_id", "voice_name", "voice_type", "model_id", "settings"]:
		assert_bool(entry.has(key)).override_failure_message(key).is_true()
	assert_str(entry["plan"]).is_equal("starter")
	assert_str(entry["date"]).is_equal("2026-11-29")
	assert_str(entry["request_id"]).is_equal("r1")
	assert_str(entry["raw_sha256"]).is_equal(VoiceProcess.sha256(_raw()))
	assert_str(entry["shipped_sha256"]).is_equal(VoiceProcess.sha256(wav))
	assert_int(_cli(_process_args(true))[0]).is_equal(0)
	# A changed WAV.
	wav[50] = wav[50] ^ 1
	_write(wav_path, wav)
	var changed: Array = _cli(_process_args(true))
	assert_int(changed[0]).is_equal(4)
	assert_str(changed[1]).contains("differs: " + wav_path)
	assert_int(_cli(_process_args(false))[0]).is_equal(0)  # restores it
	# A WAV no line or raw response explains.
	_write(_dir + "/out/fossil/stray.wav", wav)
	assert_int(_cli(_process_args(true))[0]).is_equal(4)
	DirAccess.remove_absolute(_dir + "/out/fossil/stray.wav")
	# A changed manifest.
	_write(_dir + "/manifest.json", "{}".to_utf8_buffer())
	var manifest_changed: Array = _cli(_process_args(true))
	assert_int(manifest_changed[0]).is_equal(4)
	assert_str(manifest_changed[1]).contains("manifest.json")
