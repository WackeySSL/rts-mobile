extends GdUnitTestSuite
## The voice tool's guards (plan row V2a, ADR 0057 sections 5, 7 and 8): no workflow runs it,
## every export preset leaves it out, its source holds no key and prints no headers, and every
## shipped voice line has a manifest entry and a CREDITS row. With no line shipped yet the last
## holds trivially, so its checker also runs on fixtures.

const VoiceProcess: GDScript = preload("res://tools/voicegen/VoiceProcess.gd")
const RunDir: GDScript = preload("res://tests/support/run_dir.gd")
const WORKFLOWS: String = "res://.github/workflows"
const PRESETS: String = "res://export_presets.cfg"
const VOICE_DIR: String = "res://assets/audio/voice"
const MANIFEST: String = "res://tools/voicegen/manifest.json"
const CREDITS: String = "res://assets/CREDITS.md"
## ADR 0057 section 5.
const MARK: String = (
	"AI-made with ElevenLabs (paid plan, commercial licence),"
	+ " no copyright claimed by AppCode ApS"
)
const SCRIPTS: Array[String] = ["res://scripts/gen-voices.sh", "res://scripts/process-voices.sh"]
const TOOL_DIR: String = "res://tools/voicegen"
## Anything that would hold, name or set a key, anywhere in the tool's text.
const KEY_PATTERNS: Array[String] = [
	"(?i)xi-api-key",
	"(?i)api[_-]?key",
	"(?i)\\w_(key|token|secret)\\b",
	"(?i)--(api-)?key\\b",
	"(?i)\\bkey=",
	"(?i)elevenlabs_\\w+",
]
## curl options that print headers or the transfer, send a header other than the content type,
## or read credentials from a file.
const CURL_PATTERNS: Array[String] = [
	"\\s-v\\b",
	"--verbose",
	"--trace",
	"\\s-i\\b",
	"--include",
	"\\s-D\\b",
	"--dump-header",
	"header_json",
	"\\s(-H|--header)\\s+(?!'Content-Type: application/json')",
	"\\s-K\\b",
	"--config",
	"--netrc",
	"\\s(-u|--user)\\b",
	"\\s-b\\b",
	"--cookie",
]
const ENTRY_FIELDS: Array[String] = [
	"line",
	"text",
	"voice_id",
	"voice_name",
	"voice_type",
	"model_id",
	"settings",
	"output_format",
	"edits",
	"date",
	"plan",
	"raw_sha256",
	"shipped",
	"shipped_sha256",
]

var _dir: String


func before_test() -> void:
	_dir = RunDir.make("test_voicegen_guards")


func after_test() -> void:
	RunDir.remove(_dir)


func test_no_workflow_runs_the_voice_tool() -> void:
	for name: String in DirAccess.get_files_at(WORKFLOWS):
		var text: String = FileAccess.get_file_as_string(WORKFLOWS + "/" + name)
		for word: String in ["gen-voices", "process-voices", "tools/voicegen"]:
			assert_bool(text.contains(word)).override_failure_message(name + ": " + word).is_false()


func test_every_export_preset_excludes_the_voice_tool() -> void:
	var config: ConfigFile = ConfigFile.new()
	assert_int(config.load(PRESETS)).is_equal(OK)
	var presets: int = 0
	for section: String in config.get_sections():
		if section.begins_with("preset.") and not section.ends_with(".options"):
			presets += 1
			var parts: PackedStringArray = (
				str(config.get_value(section, "exclude_filter", "")).split(", ")
			)
			assert_bool(parts.has("tools/voicegen/*")).override_failure_message(section).is_true()
	assert_int(presets).is_greater(0)


func test_the_tool_source_holds_no_key_and_prints_no_headers() -> void:
	var files: Array[String] = SCRIPTS.duplicate()
	_walk(TOOL_DIR, files)
	assert_int(files.size()).is_greater_equal(6)
	for path: String in files:
		var problems: Array[String] = _source_problems(FileAccess.get_file_as_string(path))
		assert_array(problems).override_failure_message(path).is_empty()


func test_the_source_scan_catches_each_bad_pattern() -> void:
	var bad: Array[String] = [
		'curl -H "xi-api-key: $K" https://x',
		"KEY=${ELEVENLABS_API_KEY}",
		"bash gen-voices.sh --key abc",
		"local api_token=abc",
		"curl -sS -v https://x",
		"curl -sS --trace-ascii - https://x",
		"curl -sS -i https://x",
		"curl -D headers.txt https://x",
		"curl -sS -w '%{header_json}' https://x",
		"curl -sS \\\n  -H 'Authorization: Bearer x' https://x",
		"curl --netrc https://x",
	]
	for text: String in bad:
		assert_array(_source_problems(text)).override_failure_message(text).is_not_empty()
	var good: String = "curl -sS -X POST -o x -H 'Content-Type: application/json' https://x"
	assert_array(_source_problems(good)).is_empty()


func test_every_shipped_voice_line_has_a_manifest_entry_and_a_credits_row() -> void:
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	assert_bool(manifest is Dictionary and manifest.has("entries")).is_true()
	var wavs: Array[String] = []
	_walk(VOICE_DIR, wavs)
	var problems: Array[String] = _manifest_problems(
		wavs, manifest, FileAccess.get_file_as_string(CREDITS)
	)
	assert_array(problems).is_empty()


func test_the_manifest_checker_finds_each_gap() -> void:
	var wav: String = _dir + "/voice/fossil/ack.wav"
	DirAccess.make_dir_recursive_absolute(wav.get_base_dir())
	var bytes: PackedByteArray = PackedByteArray([1, 2, 3, 4])
	var file: FileAccess = FileAccess.open(wav, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var entry: Dictionary = {"request_id": "", "history_item_id": ""}
	for key: String in ENTRY_FIELDS:
		entry[key] = "x"
	entry["text"] = "Fixture line"
	entry["shipped"] = wav
	entry["shipped_sha256"] = VoiceProcess.sha256(bytes)
	var manifest: Dictionary = {"entries": {"fossil/ack": entry}}
	var credits: String = "| `%s` | a | s | %s | Text: Fixture line. |\n" % [wav, MARK]
	assert_array(_manifest_problems([wav], manifest, credits)).is_empty()
	var cases: Dictionary = {
		"no entry": [{"entries": {}}, credits],
		"no CREDITS row": [manifest, ""],
		"another licence": [manifest, credits.replace(MARK, "All rights reserved (AppCode ApS)")],
		"text not in the row": [manifest, credits.replace("Fixture line", "Other")],
	}
	for key: String in ENTRY_FIELDS:
		var gap: Dictionary = manifest.duplicate(true)
		gap["entries"]["fossil/ack"][key] = ""
		if key != "shipped":
			cases["empty " + key] = [gap, credits]
	var wrong_hash: Dictionary = manifest.duplicate(true)
	wrong_hash["entries"]["fossil/ack"]["shipped_sha256"] = "0"
	cases["wrong hash"] = [wrong_hash, credits]
	for name: String in cases:
		var pair: Array = cases[name]
		(
			assert_array(_manifest_problems([wav], pair[0], pair[1]))
			. override_failure_message(name)
			. is_not_empty()
		)


## What the scan finds in one source text (backslash-continued lines are joined first).
func _source_problems(text: String) -> Array[String]:
	var found: Array[String] = []
	for pattern: String in KEY_PATTERNS:
		if RegEx.create_from_string(pattern).search(text) != null:
			found.append("matches " + pattern)
	for line: String in text.replace("\\\n", " ").split("\n"):
		if not RegEx.create_from_string("\\bcurl\\s").search(line):
			continue
		for pattern: String in CURL_PATTERNS:
			if RegEx.create_from_string(pattern).search(line) != null:
				found.append("curl matches %s: %s" % [pattern, line.strip_edges()])
	return found


## Gaps between the shipped `wavs`, the manifest and the CREDITS text (ADR 0057 sections 5, 7).
func _manifest_problems(
	wavs: Array[String], manifest: Dictionary, credits: String
) -> Array[String]:
	var found: Array[String] = []
	var by_path: Dictionary = {}
	for entry: Dictionary in manifest.get("entries", {}).values():
		by_path[str(entry.get("shipped", ""))] = entry
	for wav: String in wavs:
		var relative: String = wav.trim_prefix("res://")
		if not by_path.has(relative):
			found.append("no manifest entry for " + relative)
			continue
		var entry: Dictionary = by_path[relative]
		for key: String in ENTRY_FIELDS:
			if str(entry.get(key, "")) == "":
				found.append("%s: manifest field %s is empty" % [relative, key])
		for key: String in ["request_id", "history_item_id"]:
			if not entry.has(key):
				found.append("%s: manifest has no %s" % [relative, key])
		if entry.get("shipped_sha256") != VoiceProcess.sha256(FileAccess.get_file_as_bytes(wav)):
			found.append("%s: the file does not match its manifest hash" % relative)
		var row: String = ""
		for line: String in credits.split("\n"):
			if line.begins_with("| `%s` |" % relative):
				row = line
		if row == "":
			found.append("no CREDITS row for " + relative)
		elif not row.contains("| %s |" % MARK):
			found.append("%s: CREDITS row lacks the ElevenLabs marking" % relative)
		elif not row.contains(str(entry.get("text", ""))):
			found.append("%s: CREDITS row lacks the line text" % relative)
	return found


func _walk(folder: String, found: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gd", "json", "md", "sh", "wav"]:
			if folder.begins_with(VOICE_DIR) == (name.get_extension() == "wav"):
				found.append(folder + "/" + name)
	for sub: String in DirAccess.get_directories_at(folder):
		_walk(folder + "/" + sub, found)
