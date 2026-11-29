extends GdUnitTestSuite
## The voice tool's line files and requests (plan row V2a-1, ADR 0057 section 7): the shipped and
## fixture line files are valid, a bad one is refused, and the command line writes one request
## body per line and refuses an unknown line. No network call anywhere.

const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const VoiceLines: GDScript = preload("res://tools/voicegen/VoiceLines.gd")
const FIXTURE_LINES: String = "res://tests/tools/voicegen/fixtures/lines"
const SHIPPED_LINES: String = "res://tools/voicegen/lines"

var _dir: String


func before_test() -> void:
	_dir = RunDir.make("test_voicegen")


func after_test() -> void:
	RunDir.remove(_dir)


func _fixture_file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURE_LINES + "/fossil.json"))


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
