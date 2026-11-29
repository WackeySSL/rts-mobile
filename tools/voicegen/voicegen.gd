extends SceneTree
## The GDScript half of the voice tool (ADR 0057 section 7). Never run in CI.
##
##   requests --body-dir DIR [--line ID]   validates the line files, writes one text-to-speech
##                                         request body per line to DIR and prints one row per line
##                                         for scripts/gen-voices.sh (no network call)
##   --lines DIR                           another line folder (tests use it)
##
## Exit: 0 done, 1 a line file is invalid or a body cannot be written, 2 a wrong argument or an
## unknown --line.

const VoiceLines: GDScript = preload("res://tools/voicegen/VoiceLines.gd")
const USAGE: String = "usage: voicegen.gd requests --body-dir DIR [--line ID] [--lines DIR]"
const DEFAULTS: Dictionary = {"lines": "res://tools/voicegen/lines", "body-dir": "", "line": ""}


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
	return _requests(configs, options["body-dir"])


## The options, or an empty dictionary for a wrong argument.
func _parse(args: PackedStringArray) -> Dictionary:
	if args.is_empty() or args[0] != "requests":
		return {}
	var options: Dictionary = DEFAULTS.duplicate()
	var i: int = 1
	while i < args.size():
		var key: String = args[i].trim_prefix("--")
		if args[i].begins_with("--") and DEFAULTS.has(key) and i + 1 < args.size():
			i += 1
			options[key] = args[i] if args[i].contains("://") else _path(args[i])
			if key == "line":
				options[key] = args[i]
		else:
			return {}
		i += 1
	if options["body-dir"] == "":
		return {}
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
