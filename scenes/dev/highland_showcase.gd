extends Node
## Developer route (plan row P691, ADR 0055): the Highland showcase map on the main scene,
## `data/maps/highland_showcase.tres`. Not part of the game; without arguments it does nothing.
##   godot --path . res://scenes/dev/highland_showcase.tscn -- --play
## plays it: the Ironward on the left corner against the Facet's computer at Normal, as the dev
## menu's Skirmish routes do (`DevRoutes.open_skirmish`).
## Shots, the fog off so every piece is lit and the HUD off (add `--hud` to keep it); the picture
## has the window's size, so set it with `--resolution` (landscape 2400x1080, portrait 1080x2400):
##   xvfb-run -a -s "-screen 0 2400x2400x24" godot --rendering-driver opengl3 \
##     --resolution 2400x1080 --path . res://scenes/dev/highland_showcase.tscn -- --out=<dir>
## Writes `showcase-<width>x<height>-<spot>-z<zoom>.png` for the spots named by `--spots=a,b`
## (default `plateau`, `all` for every spot of `SPOTS`) at each zoom of `--zooms=0.75,1,2` (the
## default).

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_highland_showcase.tres"
const OUT_ARG: String = "--out="
const PLAY_ARG: String = "--play"
const HUD_ARG: String = "--hud"
const SPOTS_ARG: String = "--spots="
const ZOOMS_ARG: String = "--zooms="
const DEFAULT_ZOOMS: Array[float] = [0.75, 1.0, 2.0]
const DEFAULT_SPOT: String = "plateau"
## The cell each spot looks at (column, row): the middle of the central plateau, its corner ramp,
## the 8 wide ramp, the lake cliff (raised corner front), the bridge, the ford, the ridge, the
## hamlet, the raised corner and seat 1's base.
const SPOTS: Dictionary[String, Vector2i] = {
	"plateau": Vector2i(27, 27),
	"corner-ramp": Vector2i(33, 33),
	"wide-ramp": Vector2i(26, 34),
	"lake-cliff": Vector2i(8, 9),
	"bridge": Vector2i(9, 31),
	"ford": Vector2i(21, 43),
	"ridge": Vector2i(20, 48),
	"hamlet": Vector2i(4, 35),
	"raised-corner": Vector2i(6, 6),
	"base": Vector2i(8, 47),
}
const SETTLE_FRAMES: int = 20

var _out: String = ""
var _main: Node
var _hud: bool = false
var _zooms: Array[float] = DEFAULT_ZOOMS.duplicate()
var _spots: Array[String] = [DEFAULT_SPOT]
var _frames: int = 0
var _step: int = 0


func _ready() -> void:
	var play: bool = false
	for arg: String in OS.get_cmdline_user_args():
		_out = arg.trim_prefix(OUT_ARG) if arg.begins_with(OUT_ARG) else _out
		play = play or arg == PLAY_ARG
		_hud = _hud or arg == HUD_ARG
		if arg.begins_with(ZOOMS_ARG):
			_zooms = []
			for part: String in arg.trim_prefix(ZOOMS_ARG).split(","):
				_zooms.append(part.to_float())
		if arg.begins_with(SPOTS_ARG):
			var named: String = arg.trim_prefix(SPOTS_ARG)
			_spots.assign(SPOTS.keys() if named == "all" else named.split(","))
	if play:
		DevRoutes.open_skirmish.call_deferred(get_tree(), SCENARIO, DevRoutes.OPPONENT_RENEW)
		return
	if _out.is_empty() or _zooms.is_empty():
		# Opened without arguments (the scene scan instantiates every scene): it does nothing.
		print("highland_showcase: pass --play or --out=<dir> after -- to run it")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	(_main.get_node("MatchRunner") as MatchRunner).scenario = load(SCENARIO)
	(_main.get_node("WallLayer") as WallLayer).fog = null  # Every piece lit: a look at the relief.
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false
	(_main.get_node("Hud") as CanvasLayer).visible = _hud


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var spot: String = _spots[_step / _zooms.size()]
	var zoom: float = _zooms[_step % _zooms.size()]
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(zoom, zoom)
	var at: Vector2i = SPOTS.get(spot, SPOTS[DEFAULT_SPOT])
	camera.centre_on(IsoProjection.cell_centre_px(at.x, at.y))
	if _frames < SETTLE_FRAMES + 4 * (_step + 1):
		return
	var image: Image = get_viewport().get_texture().get_image()
	var file: String = (
		"showcase-%dx%d-%s-z%s.png" % [image.get_width(), image.get_height(), spot, zoom]
	)
	image.save_png(_out.path_join(file))
	var walls: WallLayer = _main.get_node("WallLayer") as WallLayer
	print(
		"highland_showcase: %s rows %d pieces %d" % [file, walls.row_count(), walls.piece_count()]
	)
	_step += 1
	if _step >= _spots.size() * _zooms.size():
		get_tree().quit()
