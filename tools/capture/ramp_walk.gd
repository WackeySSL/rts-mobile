extends Node
## Developer tool (row 246): a frame strip of the sandbox's tank walking up and down each straight
## ramp of `data/maps/walls_sandbox.tres` at zoom 2, for the draw order of a unit on a ramp. The
## match is paused; the tank is placed on the snapshot each step, a quarter tile apart, from a
## tile below the ramp's low edge to a tile past its high edge and back. Not part of the game.
##   xvfb-run -a godot --rendering-driver opengl3 --path . res://tools/capture/ramp_walk.tscn \
##     -- --out=<dir>
## Writes `ramp<i>-<dir>-<step>.png` per ramp (`dir` n, e, s, w), each a crop round the tank.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/walls_sandbox.tres"
const TANK: int = 0  ## The scenario's one tank.
const STEP: int = 250  ## Milli-tiles per step.
const FRAMES_PER_STEP: int = 4
const SETTLE_FRAMES: int = 30
const CROP: Vector2i = Vector2i(200, 200)  ## Screen px round the tank, at zoom 2.
const DIRS: PackedStringArray = ["n", "e", "s", "w"]

var _out: String = ""
var _main: Node
var _frames: int = 0
var _walks: Array[Array] = []  ## [ramp index, dir, [Vector2i points]] per straight ramp.
var _walk: int = 0
var _step: int = -1


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	if _out.is_empty():
		print("ramp_walk: pass --out=<dir> after -- to save the frames")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	(_main.get_node("WallLayer") as WallLayer).fog = null
	(_main.get_node("MatchRunner") as MatchRunner).scenario = load(SCENARIO)
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false
	(_main.get_node("MatchRunner") as MatchRunner).paused = true


func _process(_delta: float) -> void:
	_frames += 1
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	if _frames < SETTLE_FRAMES:
		return
	if _frames == SETTLE_FRAMES:
		_plan(runner.snapshot)
		DirAccess.make_dir_recursive_absolute(_out)
	if _walks.is_empty():
		print("ramp_walk: the map has no straight ramp")
		get_tree().quit()
		return
	if _frames % FRAMES_PER_STEP != 0:
		return
	if _step >= 0:
		_save()
	_step += 1
	var points: Array = _walks[_walk][2]
	if _step >= points.size():
		_walk += 1
		_step = 0
		if _walk >= _walks.size():
			get_tree().quit()
			return
		points = _walks[_walk][2]
	_place(runner.snapshot, points[_step])


## Every straight ramp's walk: up its middle lane from a tile below to a tile past, then back down.
func _plan(snap: MatchSnapshot) -> void:
	var ramps: PackedInt32Array = Relief.ramp_list(snap.height, snap.map_cols, snap.map_rows)
	for i: int in ramps.size() / MapRelief.RAMP_STRIDE:
		var at: int = i * MapRelief.RAMP_STRIDE
		var dir: int = ramps[at + 4]
		if ramps[at + 5] != MapRelief.SHAPE_STRAIGHT or dir < 0:
			continue
		var along_x: bool = dir == MapRelief.DIR_E or dir == MapRelief.DIR_W
		var c0: int = ramps[at]
		var r0: int = ramps[at + 1]
		var w: int = ramps[at + 2]
		var h: int = ramps[at + 3]
		var across: int = (r0 * 1000 + h * 500) if along_x else (c0 * 1000 + w * 500)
		var lo: int = ((c0 if along_x else r0) - 1) * 1000
		var hi: int = ((c0 + w if along_x else r0 + h) + 1) * 1000
		# Up the climb: N and W climb towards lower coordinates.
		var up: int = -1 if dir == MapRelief.DIR_N or dir == MapRelief.DIR_W else 1
		var start: int = hi if up == -1 else lo
		var end: int = lo if up == -1 else hi
		var points: Array[Vector2i] = []
		var pos: int = start
		while (pos - end) * up <= 0:
			points.append(Vector2i(pos, across) if along_x else Vector2i(across, pos))
			pos += up * STEP
		var back: Array[Vector2i] = points.duplicate()
		back.reverse()
		_walks.append([i, dir, points + back.slice(1)])


func _place(snap: MatchSnapshot, p: Vector2i) -> void:
	snap.pos_x[TANK] = p.x
	snap.pos_y[TANK] = p.y
	snap.prev_pos_x[TANK] = p.x
	snap.prev_pos_y[TANK] = p.y
	snap.tick += 1
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(2.0, 2.0)
	camera.centre_on(IsoProjection.ground_to_px(p.x, p.y) - Vector2(0.0, 16.0))


func _save() -> void:
	var image: Image = get_viewport().get_texture().get_image()
	var centre: Vector2i = image.get_size() / 2
	var crop: Image = image.get_region(Rect2i(centre - CROP / 2, CROP))
	var path: String = _out.path_join(
		"ramp%d-%s-%02d.png" % [_walks[_walk][0], DIRS[_walks[_walk][1]], _step]
	)
	if crop.save_png(path) != OK:
		push_error("ramp_walk: cannot write %s" % path)
