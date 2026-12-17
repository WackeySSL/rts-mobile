extends Node
## Developer tool (row 243): a shot of the opening view of a Skirmish, upright or sideways, for the
## start camera (the local HQ in the middle). The first catalog map, generated at a seed, Fossil
## against Renew on Normal, through the same MatchSetup as the menu. Not part of the game.
##   xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --resolution WxH --path . \
##     res://tools/capture/start_capture.tscn -- --out=<dir> [--seed=N] [--map=<id>] [--fixed]
## Writes `start_<map>_<generated|fixed>_<W>x<H>.png`.

const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const SETTLE_FRAMES: int = 40

var _out: String = ""
var _seed: int = 12345
var _map: StringName = &""
var _fixed: bool = false
var _frames: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--map="):
			_map = StringName(arg.trim_prefix("--map="))
		elif arg == "--fixed":
			_fixed = true
	if _out.is_empty():
		print("start_capture: pass --out=<dir> after -- to save the shot")
		set_process(false)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	if _map == &"":
		_map = maps.map_ids()[0]
	var spec: MapSpec = null if _fixed else MapSelect.spec_for(_map, _seed)
	var setup: MatchSetup = MapSelect.make_setup(maps, _map, MapSelect.FOSSIL, &"normal", spec)
	var main: Node = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	if setup == null or setup.apply(main.get_node("MatchRunner") as MatchRunner) != OK:
		push_error("start_capture: no match for %s" % _map)
		get_tree().quit(1)
		return
	add_child(main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var size: Vector2i = image.get_size()
	var path: String = _out.path_join(
		"start_%s_%s_%dx%d.png" % [_map, "fixed" if _fixed else "generated", size.x, size.y]
	)
	if image.save_png(path) != OK:
		push_error("start_capture: cannot write %s" % path)
	print("start_capture: %s" % path)
	get_tree().quit()
