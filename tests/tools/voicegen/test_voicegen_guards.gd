extends GdUnitTestSuite
## The voice tool's guards (plan row V2a-1, ADR 0057 sections 7 and 8): no workflow runs it, every
## export preset leaves it out, and its source holds no key and prints no headers.

const WORKFLOWS: String = "res://.github/workflows"
const PRESETS: String = "res://export_presets.cfg"
const SCRIPTS: Array[String] = ["res://scripts/gen-voices.sh"]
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


func _walk(folder: String, found: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_files_at(folder):
		if name.get_extension() in ["gd", "json", "md", "sh"]:
			found.append(folder + "/" + name)
	for sub: String in DirAccess.get_directories_at(folder):
		_walk(folder + "/" + sub, found)
