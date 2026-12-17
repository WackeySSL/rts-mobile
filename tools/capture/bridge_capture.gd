extends Node
## Developer tool (row 247, proof only): a shot of a generated River Valley's bridge, fog off, at
## zoom `--zoom` centred on tile `--tile=x,y`. `--half-turn` generates the map with the preset's
## symmetry set to half turn in memory (a preview of an option, nothing saved). Not part of the
## game.
##   xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --resolution WxH --path . \
##     res://tools/capture/bridge_capture.tscn -- --out=<dir> --seed=N --tile=x,y [--half-turn]

const CATALOG_PATH: String = "res://data/maps/catalog.tres"
const MAP: StringName = &"map_2"
const SETTLE_FRAMES: int = 40

var _out: String = ""
var _seed: int = 12345
var _tile: Vector2i = Vector2i(17, 17)
var _zoom: float = 1.5
var _half: bool = false
var _frames: int = 0
var _main: Node
var _preset: MapGenPresetDef


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		elif arg.begins_with("--tile="):
			var parts: PackedStringArray = arg.trim_prefix("--tile=").split(",")
			_tile = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.trim_prefix("--zoom="))
		elif arg == "--half-turn":
			_half = true
	if _out.is_empty():
		print("bridge_capture: pass --out=<dir> after -- to save the shot")
		set_process(false)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if _half:  # Held, so the cache keeps this copy until the map is made.
		_preset = GeneratedMatch.preset_of(MAP)
		_preset.symmetry = MapRelief.SYM_HALF_TURN
	var maps: MapCatalog = load(CATALOG_PATH) as MapCatalog
	var spec: MapSpec = MapSelect.spec_for(MAP, _seed)
	var setup: MatchSetup = MapSelect.make_setup(maps, MAP, MapSelect.FOSSIL, &"normal", spec)
	_main = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	if setup == null or setup.apply(_main.get_node("MatchRunner") as MatchRunner) != OK:
		push_error("bridge_capture: no match")
		get_tree().quit(1)
		return
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false


func _process(_delta: float) -> void:
	_frames += 1
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(_zoom, _zoom)
	camera.centre_on(IsoProjection.cell_centre_px(_tile.x, _tile.y))
	if _frames < SETTLE_FRAMES:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var size: Vector2i = image.get_size()
	var path: String = _out.path_join(
		(
			"bridge_seed%d_%s_%d-%d_%dx%d.png"
			% [_seed, "halfturn" if _half else "main", _tile.x, _tile.y, size.x, size.y]
		)
	)
	if image.save_png(path) != OK:
		push_error("bridge_capture: cannot write %s" % path)
	print("bridge_capture: %s" % path)
	get_tree().quit()
