extends SceneTree
## The GDScript half of the voice tool (ADR 0057 section 7). Never run in CI.
##
##   requests --body-dir DIR [--line ID]   validates the line files, writes one text-to-speech
##                                         request body per line to DIR and prints one row per line
##                                         for scripts/gen-voices.sh (no network call)
##   process [--check]                     turns tools/voicegen/raw/ into assets/audio/voice/ and
##                                         writes the manifest; --check writes nothing and names
##                                         every file that differs (no network call)
##   --lines DIR, --raw DIR, --out DIR, --manifest PATH   other places (tests use them)
##   --ffmpeg PATH                         the Ogg Vorbis encoder (default `ffmpeg`, or the
##                                         VOICEGEN_FFMPEG variable)
##
## A line whose `container` edit is "ogg" (commander and annoyed lines, ADR 0057 Amendment 1, A4)
## ships as Ogg Vorbis, mono, at its `out_rate`: the processed WAV goes through `ffmpeg -c:a
## libvorbis -q:a 3` with the bitexact flags. Its record is `processed_sha256`, the processed WAV's
## hash, which the tool alone makes and so always repeats; `--check` compares that and that the Ogg
## exists, never the Ogg's bytes (another encoder build may differ by a byte), and needs no
## encoder. A processed WAV that is unchanged keeps its Ogg as it is.
##
## Exit: 0 done, 1 a line file is invalid or a raw file cannot be processed or written, 2 a wrong
## argument or an unknown --line, 4 `--check` found a difference, 5 an Ogg line needs encoding and
## ffmpeg or its libvorbis encoder is missing.

const VoiceLines: GDScript = preload("res://tools/voicegen/VoiceLines.gd")
const VoiceProcess: GDScript = preload("res://tools/voicegen/VoiceProcess.gd")
const USAGE: String = (
	"usage: voicegen.gd requests --body-dir DIR [--line ID] | process [--check]"
	+ " [--lines DIR] [--raw DIR] [--out DIR] [--manifest PATH] [--ffmpeg PATH]"
)
## The encoder's arguments after `-i <wav>` (the musgen precedent, plus bitexact for repeats).
const OGG_ARGS: Array[String] = [
	"-c:a", "libvorbis", "-q:a", "3", "-ac", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact"
]
const DEFAULTS: Dictionary = {
	"lines": "res://tools/voicegen/lines",
	"raw": "res://tools/voicegen/raw",
	"out": "res://assets/audio/voice",
	"manifest": "res://tools/voicegen/manifest.json",
	"body-dir": "",
	"line": "",
	"ffmpeg": "",
}


func _init() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(args: PackedStringArray) -> int:
	var options: Dictionary = _parse(args)
	if options.is_empty():
		print("voicegen: " + USAGE)
		return 2
	var loaded: Dictionary = VoiceLines.load_dir(options["lines"])
	for problem: String in loaded["problems"]:
		print("voicegen: invalid line file: " + problem)
	if not loaded["problems"].is_empty():
		return 1
	var configs: Array[Dictionary] = []
	for file: Dictionary in loaded["files"]:
		for line: Dictionary in file["lines"]:
			if options["line"] == "" or line["id"] == options["line"]:
				configs.append(VoiceLines.config(file, line))
	if options["line"] != "" and configs.is_empty():
		print("voicegen: no line %s" % options["line"])
		return 2
	if options["mode"] == "requests":
		return _requests(configs, options["body-dir"])
	return _process_lines(configs, options)


## The options, or an empty dictionary for a wrong argument.
func _parse(args: PackedStringArray) -> Dictionary:
	if args.is_empty() or not args[0] in ["requests", "process"]:
		return {}
	var options: Dictionary = DEFAULTS.duplicate()
	options["mode"] = args[0]
	options["check"] = false
	var env: String = OS.get_environment("VOICEGEN_FFMPEG")
	options["ffmpeg"] = env if env != "" else "ffmpeg"
	var i: int = 1
	while i < args.size():
		var key: String = args[i].trim_prefix("--")
		if args[i] == "--check" and options["mode"] == "process":
			options["check"] = true
		elif args[i].begins_with("--") and DEFAULTS.has(key) and i + 1 < args.size():
			i += 1
			options[key] = args[i] if args[i].contains("://") else _path(args[i])
			if key == "line" or key == "ffmpeg":
				options[key] = args[i]
		else:
			return {}
		i += 1
	if options["mode"] == "requests" and options["body-dir"] == "":
		return {}
	if options["mode"] == "process" and options["line"] != "":
		return {}  # the manifest always covers every line
	return options


func _path(arg: String) -> String:
	return arg if arg.is_absolute_path() else "res://" + arg


## Prints one tab-separated row per line: REQ, faction, line, voice id, voice type, output
## format, body file.
func _requests(configs: Array[Dictionary], body_dir: String) -> int:
	DirAccess.make_dir_recursive_absolute(body_dir)
	for c: Dictionary in configs:
		var body_path: String = body_dir.path_join("%s__%s.json" % [c["faction"], c["line"]])
		var file: FileAccess = FileAccess.open(body_path, FileAccess.WRITE)
		if file == null:
			print("voicegen: cannot write " + body_path)
			return 1
		file.store_string(VoiceLines.request_body(c))
		file.close()
		var row: Array = [
			c["faction"], c["line"], c["voice_id"], c["voice_type"], c["output_format"], body_path
		]
		print(
			(
				"REQ\t"
				+ "\t".join(PackedStringArray(row.map(func(v: Variant) -> String: return str(v))))
			)
		)
	return 0


func _process_lines(configs: Array[Dictionary], options: Dictionary) -> int:
	var check: bool = options["check"]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(options["manifest"]))
	var old: Dictionary = parsed.get("entries", {}) if parsed is Dictionary else {}
	var entries: Dictionary = {}
	var expected: Dictionary = {}
	var differs: int = 0
	for c: Dictionary in configs:
		var stem: String = options["raw"].path_join(c["faction"]).path_join(c["line"])
		if not FileAccess.file_exists(stem + ".pcm"):
			continue  # not fetched yet
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(stem + ".pcm")
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(stem + ".meta.json"))
		if not meta is Dictionary:
			print("voicegen: %s.meta.json is missing or not an object" % stem)
			return 1
		var result: Dictionary = VoiceProcess.process(
			raw, VoiceLines.raw_rate(c["output_format"]), c["edits"]
		)
		if result.has("error"):
			print("voicegen: %s/%s: %s" % [c["faction"], c["line"], result["error"]])
			return 1
		var wav: PackedByteArray = result["wav"]
		var key: String = "%s/%s" % [c["faction"], c["line"]]
		var ogg: bool = str(c["edits"].get("container", "wav")) == "ogg"
		var out: String = options["out"].path_join(c["faction"]).path_join(
			c["line"] + (".ogg" if ogg else ".wav")
		)
		expected[out] = true
		if ogg:
			var was: Dictionary = old.get(key, {}) if old.get(key) is Dictionary else {}
			var same: bool = (
				FileAccess.file_exists(out)
				and str(was.get("processed_sha256", "")) == VoiceProcess.sha256(wav)
			)
			if not same:
				differs += 1
				if check:
					print("voicegen: differs: " + out)
				else:
					var made: int = _encode(wav, out, options["ffmpeg"])
					if made != OK:
						return made
			var shipped: PackedByteArray = (
				FileAccess.get_file_as_bytes(out) if FileAccess.file_exists(out) else wav
			)
			entries[key] = _entry(c, meta, raw, shipped, out)
			entries[key]["processed_sha256"] = VoiceProcess.sha256(wav)
			continue
		entries[key] = _entry(c, meta, raw, wav, out)
		if FileAccess.file_exists(out) and FileAccess.get_file_as_bytes(out) == wav:
			continue
		differs += 1
		if check:
			print("voicegen: differs: " + out)
		elif _write(out, wav) != OK:
			return 1
	for stray: String in _wavs(options["out"]):
		if not expected.has(stray):
			differs += 1
			print("voicegen: no raw response or line for " + stray)
	var manifest: String = JSON.stringify({"entries": entries}, "\t", true) + "\n"
	var manifest_path: String = options["manifest"]
	if FileAccess.get_file_as_string(manifest_path) != manifest:
		differs += 1
		if check:
			print("voicegen: differs: " + manifest_path)
		elif _write(manifest_path, manifest.to_utf8_buffer()) != OK:
			return 1
	return 4 if check and differs > 0 else 0


## One manifest entry (ADR 0057 section 7).
func _entry(
	c: Dictionary, meta: Dictionary, raw: PackedByteArray, wav: PackedByteArray, out: String
) -> Dictionary:
	var entry: Dictionary = c.duplicate(true)
	for key: String in ["date", "plan", "request_id", "history_item_id", "voice_category"]:
		entry[key] = str(meta.get(key, ""))
	entry["raw_sha256"] = VoiceProcess.sha256(raw)
	entry["shipped"] = out.trim_prefix("res://")
	entry["shipped_sha256"] = VoiceProcess.sha256(wav)
	return entry


func _write(path: String, bytes: PackedByteArray) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		print("voicegen: cannot write " + path)
		return FileAccess.get_open_error()
	file.store_buffer(bytes)
	file.close()
	print("voicegen: wrote " + path)
	return OK


## Encodes the processed `wav` to the Ogg Vorbis file `out` through `ffmpeg` (OK, 1 or 5).
func _encode(wav: PackedByteArray, out: String, ffmpeg: String) -> int:
	var listed: Array = []
	if OS.execute(ffmpeg, ["-hide_banner", "-encoders"], listed) != OK:
		print(
			"voicegen: FFMPEG MISSING: '%s' did not run (set --ffmpeg or VOICEGEN_FFMPEG)" % ffmpeg
		)
		return 5
	if listed.is_empty() or not str(listed[0]).contains("libvorbis"):
		print("voicegen: LIBVORBIS MISSING: '%s' has no libvorbis encoder" % ffmpeg)
		return 5
	var temp: String = "user://voicegen_%s.wav" % out.get_file().get_basename()
	if _write(temp, wav) != OK:
		return 1
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var args: Array[String] = [
		"-loglevel", "error", "-y", "-i", ProjectSettings.globalize_path(temp)
	]
	args.append_array(OGG_ARGS)
	args.append(ProjectSettings.globalize_path(out))
	var code: int = OS.execute(ffmpeg, args)
	DirAccess.remove_absolute(temp)
	if code != 0 or not FileAccess.file_exists(out):
		print("voicegen: ffmpeg could not write " + out)
		return 1
	print("voicegen: wrote " + out)
	return OK


## Every WAV and Ogg one level of faction folders below `root`.
func _wavs(root: String) -> Array[String]:
	var found: Array[String] = []
	if not DirAccess.dir_exists_absolute(root):
		return found
	for faction: String in DirAccess.get_directories_at(root):
		for name: String in DirAccess.get_files_at(root.path_join(faction)):
			if name.ends_with(".wav") or name.ends_with(".ogg"):
				found.append(root.path_join(faction).path_join(name))
	found.sort()
	return found
