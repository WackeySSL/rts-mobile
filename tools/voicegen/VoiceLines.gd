extends RefCounted
## The line files of the voice tool (ADR 0057 section 7): one JSON file per faction under
## tools/voicegen/lines/, holding the voices, the model, the voice settings, the output format, the
## edits and the line list. Every number the processing uses comes from these files.

## The voice types ADR 0057 section 3 allows: ElevenLabs' stock voices ("premade") and Voice
## Design voices ("generated"). Checked live on 2026-11-29 (GET /v1/voices): the account lists
## "premade" and "professional" voices, and the two Voice Design voices saved that day read
## "generated"; "professional" (and any clone) is refused. The fetch script also checks each
## voice's live category against its type here.
const ALLOWED_VOICE_TYPES: Array[String] = ["premade", "generated"]
const KINDS: Array[String] = ["select", "order", "commander", "annoyed"]
## An annoyed line (UV1: the same own unit tapped again and again) names which units speak it.
const UNITS: Array[String] = ["any", "vehicle", "infantry"]
## A commander line (ADR 0057 Amendment 1) names its event; `unit_ready` lines may also name the
## smallest merged count they answer (1 to 4, 4 = four and more).
const CommanderEvents: GDScript = preload("res://game/view/audio/CommanderEventDef.gd")
const COUNT_MAX: int = 4
## The rates a shipped WAV may have (tests/project/test_audio_assets.gd).
const OUT_RATES: Array[int] = [22050, 44100]
const EDIT_KEYS: Array[String] = [
	"out_rate",
	"trim_threshold_dbfs",
	"trim_pad_ms",
	"fade_in_ms",
	"fade_out_ms",
	"peak_dbfs",
	"max_seconds",
]
const RADIO_KEYS: Array[String] = ["low_cut_hz", "high_cut_hz", "drive"]
## The shipped file's container (an optional edit, "wav" when absent): commander and annoyed lines
## ship as Ogg Vorbis (Michael, 2026-11-30; ADR 0057 Amendment 1, A4), the unit lines stay WAV.
const CONTAINERS: Array[String] = ["wav", "ogg"]
const FILE_KEYS: Array[String] = [
	"faction", "model_id", "output_format", "voices", "settings", "edits", "lines"
]


## Every *.json line file in `dir`, sorted by name: {"files": Array[Dictionary], "problems": [...]}.
static func load_dir(dir: String) -> Dictionary:
	var files: Array[Dictionary] = []
	var found: Array[String] = []
	var names: Array[String] = []
	if DirAccess.dir_exists_absolute(dir):
		for name: String in DirAccess.get_files_at(dir):
			if name.ends_with(".json"):
				names.append(name)
	names.sort()
	for name: String in names:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(name)))
		if not parsed is Dictionary:
			found.append("%s is not a JSON object" % name)
			continue
		var file: Dictionary = parsed
		var file_problems: Array[String] = problems(file, name.get_basename())
		for p: String in file_problems:
			found.append("%s: %s" % [name, p])
		if file_problems.is_empty():
			files.append(file)
	return {"files": files, "problems": found}


## What is wrong with one line file named `stem`; empty when it can be used.
static func problems(file: Dictionary, stem: String) -> Array[String]:
	var found: Array[String] = []
	for key: String in FILE_KEYS:
		if not file.has(key):
			found.append("missing '%s'" % key)
	if not found.is_empty():
		return found
	var names: RegEx = RegEx.create_from_string("^[a-z0-9_]+$")
	if str(file["faction"]) != stem or names.search(stem) == null:
		found.append("faction must match the file name and [a-z0-9_]+")
	if raw_rate(str(file["output_format"])) <= 0:
		found.append("output_format must be pcm_<rate>")
	if not (file["voices"] is Dictionary and file["settings"] is Dictionary):
		found.append("voices and settings must be objects")
		return found
	for voice_id: String in file["voices"]:
		var voice: Variant = file["voices"][voice_id]
		if not (voice is Dictionary and ALLOWED_VOICE_TYPES.has(str(voice.get("type", "")))):
			found.append("voice %s: type must be one of %s" % [voice_id, ALLOWED_VOICE_TYPES])
		elif str(voice.get("name", "")) == "":
			found.append("voice %s: no name" % voice_id)
	found.append_array(_edit_problems(file["edits"], "edits"))
	if not file["lines"] is Array:
		found.append("lines must be a list")
		return found
	var seen: Dictionary = {}
	for line: Variant in file["lines"]:
		if not line is Dictionary:
			found.append("a line is not an object")
			continue
		var id: String = str(line.get("id", ""))
		if names.search(id) == null or seen.has(id):
			found.append("line id '%s' is empty, not [a-z0-9_]+ or repeated" % id)
		seen[id] = true
		for key: String in ["text", "approved", "screen"]:
			if str(line.get(key, "")).strip_edges() == "":
				found.append("line %s: no %s (ADR 0057 sections 4 and 7)" % [id, key])
		if not KINDS.has(str(line.get("kind", ""))):
			found.append("line %s: kind must be one of %s" % [id, KINDS])
		found.append_array(_event_problems(line, id))
		var annoyed: bool = str(line.get("kind", "")) == "annoyed"
		if annoyed and not UNITS.has(str(line.get("units", ""))):
			found.append("line %s: an annoyed line's units must be one of %s" % [id, UNITS])
		if not annoyed and line.has("units"):
			found.append("line %s: only an annoyed line names its units" % id)
		if not file["voices"].has(str(line.get("voice_id", ""))):
			found.append("line %s: voice_id is not in voices" % id)
		if str(file["model_id"]) == "":
			found.append("line %s: model_id is empty" % id)
		for key: String in ["settings", "edits"]:
			if line.has(key) and not line[key] is Dictionary:
				found.append("line %s: %s must be an object" % [id, key])
		if line.get("edits") is Dictionary and file["edits"] is Dictionary:
			var merged: Dictionary = file["edits"].duplicate(true)
			merged.merge(line["edits"], true)
			found.append_array(_edit_problems(merged, "line %s edits" % id))
	return found


## The settings of one line: the file's values with the line's own "settings" and "edits" laid
## over them key by key.
static func config(file: Dictionary, line: Dictionary) -> Dictionary:
	var voice_id: String = str(line["voice_id"])
	var voice: Dictionary = file["voices"][voice_id]
	var settings: Dictionary = file["settings"].duplicate(true)
	settings.merge(line.get("settings", {}), true)
	var edits: Dictionary = file["edits"].duplicate(true)
	edits.merge(line.get("edits", {}), true)
	var out: Dictionary = {
		"faction": str(file["faction"]),
		"line": str(line["id"]),
		"text": str(line["text"]),
		"kind": str(line["kind"]),
		"approved": str(line["approved"]),
		"screen": str(line["screen"]),
		"voice_id": voice_id,
		"voice_name": str(voice["name"]),
		"voice_type": str(voice["type"]),
		"voice_description": str(voice.get("description", "")),
		"model_id": str(file["model_id"]),
		"output_format": str(file["output_format"]),
		"settings": settings,
		"edits": edits,
	}
	if out["kind"] == "annoyed":
		out["units"] = str(line["units"])
	if out["kind"] == "commander":  # Unit lines keep their manifest entries as they are.
		out["event"] = str(line["event"])
		out["count_min"] = int(line.get("count_min", 1))
	return out


## The text-to-speech request body of a line's config.
static func request_body(line_config: Dictionary) -> String:
	var body: Dictionary = {
		"text": line_config["text"],
		"model_id": line_config["model_id"],
		"voice_settings": line_config["settings"],
	}
	return JSON.stringify(body, "", true)


## The sample rate of a "pcm_<rate>" output format, or 0 for any other format.
static func raw_rate(output_format: String) -> int:
	var hit: RegExMatch = RegEx.create_from_string("^pcm_(\\d+)$").search(output_format)
	return int(hit.get_string(1)) if hit != null else 0


## A commander line names one of `CommanderEventDef.IDS` and, for `unit_ready` only, may name a
## `count_min` of 1 to `COUNT_MAX`; any other line names neither.
static func _event_problems(line: Dictionary, id: String) -> Array[String]:
	var found: Array[String] = []
	var event: String = str(line.get("event", ""))
	var commander: bool = str(line.get("kind", "")) == "commander"
	if commander and not CommanderEvents.IDS.has(StringName(event)):
		found.append("line %s: event must be one of CommanderEventDef.IDS" % id)
	if not commander and line.has("event"):
		found.append("line %s: only a commander line names an event" % id)
	if line.has("count_min"):
		var count: Variant = line["count_min"]
		var whole: bool = (count is int or count is float) and float(count) == floorf(float(count))
		if event != "unit_ready" or not whole or int(count) < 1 or int(count) > COUNT_MAX:
			found.append("line %s: count_min is 1 to %d, for unit_ready only" % [id, COUNT_MAX])
	return found


static func _edit_problems(edits: Variant, where: String) -> Array[String]:
	var found: Array[String] = []
	if not edits is Dictionary:
		return ["%s must be an object" % where]
	for key: String in EDIT_KEYS:
		if not (edits.has(key) and (edits[key] is float or edits[key] is int)):
			found.append("%s: '%s' must be a number" % [where, key])
	if not found.is_empty():
		return found
	if not OUT_RATES.has(int(edits["out_rate"])):
		found.append("%s: out_rate must be one of %s" % [where, OUT_RATES])
	if float(edits["peak_dbfs"]) >= 0.0:
		found.append("%s: peak_dbfs must be below 0 (never full scale)" % where)
	for key: String in ["trim_pad_ms", "fade_in_ms", "fade_out_ms", "max_seconds"]:
		if float(edits[key]) < 0.0:
			found.append("%s: %s must not be negative" % [where, key])
	if edits.has("container") and not CONTAINERS.has(str(edits["container"])):
		found.append("%s: container must be one of %s" % [where, CONTAINERS])
	var radio: Variant = edits.get("radio")
	if radio != null:
		if not radio is Dictionary:
			return found + ["%s: radio must be an object or null" % where]
		for key: String in RADIO_KEYS:
			if not (radio.get(key) is float or radio.get(key) is int) or float(radio[key]) < 0.0:
				found.append("%s: radio '%s' must be a number >= 0" % [where, key])
	return found
