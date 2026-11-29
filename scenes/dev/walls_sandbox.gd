extends Node
## Developer sandbox (plan row P686): the relief of ADR 0055 on a small map, with the walls flag
## FORCED ON here and nowhere else. `data/maps/walls_sandbox.tres` has a plateau with interior high
## cells and a ramp, a cliff into a lake, water behind a second plateau and a rock outcrop; since
## P686b also ramps in four directions (A climbs N, B climbs W, C an 8-wide S and a 2-wide E) and
## the corner ramps n, e, w and s on plateau D. The corner art (P688c) is not in the kit yet, so the
## corner squares draw the arm's plain piece (16 counted fallbacks, printed with the shots).
## Not part of the game.
##   godot --path . res://scenes/dev/walls_sandbox.tscn -- --play
## Shots (the kit's own pieces, the fog off so every piece is lit):
##   xvfb-run -a godot --rendering-driver opengl3 --path . res://scenes/dev/walls_sandbox.tscn \
##     -- --out=<dir>
## Writes `sandbox-<name>-<zoom>.png` for each of `SHOTS` (landscape 1280 x 720).

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/walls_sandbox.tres"
const OUT_ARG: String = "--out="
const PLAY_ARG: String = "--play"
## Name, cell looked at, zoom: the first plateaus, then C's ramps and D's corners.
const SHOTS: Array[Array] = [
	["ab", Vector2i(14, 9), 0.75],
	["ab", Vector2i(14, 9), 2.0],
	["c", Vector2i(8, 30), 1.25],
	["d", Vector2i(22, 30), 1.25],
	["corner-n", Vector2i(26, 34), 2.5],
	["corner-e", Vector2i(18, 34), 2.5],
	["corner-w", Vector2i(26, 26), 2.5],
	["corner-s", Vector2i(17, 25), 2.5],
]
const SETTLE_FRAMES: int = 20
const LOOK_AT: Vector2i = Vector2i(14, 9)

var _out: String = ""
var _main: Node
var _frames: int = 0
var _step: int = 0


func _ready() -> void:
	var play: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		play = play or arg == PLAY_ARG
	if _out.is_empty() and not play:
		# Opened without arguments (the scene scan instantiates every scene): it does nothing.
		print("walls_sandbox: pass --play or --out=<dir> after -- to run it")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = load(SCENARIO)
	var walls: WallLayer = _main.get_node("WallLayer") as WallLayer
	walls.fog = null  # Every piece lit: a look at the relief, not at the fog.
	walls.walls_enabled = true  # The one place the flag is forced on.
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.centre_on(IsoProjection.cell_centre_px(LOOK_AT.x, LOOK_AT.y))
	set_process(not _out.is_empty())


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var shot: Array = SHOTS[_step]
	var at: Vector2i = shot[1]
	var zoom: float = shot[2]
	camera.zoom = Vector2(zoom, zoom)
	camera.centre_on(IsoProjection.cell_centre_px(at.x, at.y))
	if _frames < SETTLE_FRAMES + 4 * (_step + 1):
		return
	var file: String = "sandbox-%s-%s.png" % [shot[0], zoom]
	get_viewport().get_texture().get_image().save_png(_out.path_join(file))
	var walls: WallLayer = _main.get_node("WallLayer") as WallLayer
	print(
		(
			"walls_sandbox: %s rows %d sprites %d ramp fallbacks %d"
			% [file, walls.row_count(), walls.sprite_count(), walls.ramp_fallbacks()]
		)
	)
	_step += 1
	if _step >= SHOTS.size():
		get_tree().quit()
