extends Node
## Developer tool (plan row P656c2a): PNG shots of Heron Fords' roads in the real game for Michael's
## look check. The main scene on the Heron Fords skirmish, its ground from the look's own kit, the
## fog hidden so the road reads, and a few tanks on and beside the road where it crosses the ford.
## Run with a 2560 x 1440 window, the 1280 x 720 base at scale 2 (a device scale factor of 2):
##   xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 2560x1440 \
##     res://scenes/dev/roads_capture.tscn -- --out=<dir>
## Writes `heron-roads-zoom-<z>.png` at zoom 1 and 0.75, landscape. With `--svg` the ground draws
## today's SVG look instead (the look kit is not read) and the files are `heron-svg-zoom-<z>.png`.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_heron_fords.tres"
const OUT_ARG: String = "--out="
const ZOOMS: Array[float] = [1.0, 0.75]
const SETTLE_FRAMES: int = 30
const CENTRE: Vector2i = Vector2i(16, 27)  ## The road where it reaches the ford.
## Tanks on the road and beside it: (column, row, type id).
const UNITS: Array = [
	[16, 24, &"light_tank"],
	[16, 26, &"heavy_tank"],
	[18, 25, &"light_tank"],
	[14, 27, &"renew_tank"]
]

var _out: String = ""
var _svg: bool = false
var _zooms: Array[float] = ZOOMS.duplicate()
var _centre: Vector2i = CENTRE
var _scenario: String = SCENARIO
var _tag: String = "heron"
var _main: Node
var _frames: int = 0
var _step: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		_svg = _svg or arg == "--svg"
		if arg.begins_with("--zoom="):
			_zooms = [float(arg.trim_prefix("--zoom="))]
		if arg.begins_with("--centre="):
			var at: PackedStringArray = arg.trim_prefix("--centre=").split(",")
			_centre = Vector2i(int(at[0]), int(at[1]))
		if arg.begins_with("--scenario="):
			_scenario = "res://data/scenarios/%s.tres" % arg.trim_prefix("--scenario=")
			_tag = arg.trim_prefix("--scenario=")
	if _out.is_empty():
		print("roads_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = load(_scenario)
	if _svg:
		(_main.get_node("GroundLayer") as GroundLayer).kit_look_root = "res://no_look_kits"
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
		runner.wait_idle()  # The world is the worker's while a job runs (ADR 0012).
		for unit: Array in UNITS:
			var type: int = runner.world.type_ids.find(unit[2])
			var at: Vector2i = Vector2i(unit[0] * 1000 + 500, unit[1] * 1000 + 500)
			runner.world.add_unit(1, type, at.x, at.y)
	if _frames < SETTLE_FRAMES:
		return
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var zoom: float = _zooms[_step]
	camera.zoom = Vector2(zoom, zoom)
	camera.centre_on(IsoProjection.cell_centre_px(_centre.x, _centre.y))
	if _frames < SETTLE_FRAMES + 6 * (_step + 1):
		return
	var image: Image = get_viewport().get_texture().get_image()
	var name: String = "%s-%s-zoom-%s.png" % [_tag, "svg" if _svg else "roads", str(zoom)]
	image.save_png(_out.path_join(name))
	print("roads_capture: %s %s" % [name, image.get_size()])
	_step += 1
	if _step >= _zooms.size():
		get_tree().quit()
