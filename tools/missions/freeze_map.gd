extends Node
## The command line of MapFreeze (plan row P713; docs/MISSION_AUTHORING.md, "Map workflow"). A
## scene, not a `-s` script, so the `DetRng` autoload is there:
##   godot --headless --path . res://tools/missions/freeze_map.tscn -- \
##     --type=kestrel_flats --seed=1234 --size=48 --out=res://data/maps/mission_c1m3.tres
## It prints the file written, or why it wrote none, and quits with 0 or 1.

const MapFreeze: GDScript = preload("res://tools/missions/MapFreeze.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: Dictionary[String, String] = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			args[arg.substr(2, arg.find("=") - 2)] = arg.substr(arg.find("=") + 1)
	for key: String in ["type", "seed", "size", "out"]:
		if not args.has(key):
			printerr("freeze_map: --%s is missing" % key)
			get_tree().quit(1)
			return
	var map: MapDef = MapFreeze.freeze(
		StringName(args["type"]), args["seed"].to_int(), args["size"].to_int()
	)
	if map == null:
		printerr("freeze_map: no map for that code (refused spec or a failed generation)")
		get_tree().quit(1)
		return
	var error: Error = MapFreeze.save(map, args["out"])
	if error != OK:
		printerr("freeze_map: could not write %s (error %d)" % [args["out"], error])
		get_tree().quit(1)
		return
	print("freeze_map: wrote %s (%d x %d)" % [args["out"], map.rows[0].length(), map.rows.size()])
	get_tree().quit(0)
