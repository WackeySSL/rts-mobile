extends Node
## Developer tool (P754 look gate, proof branch only): six buildings, three Ironward and three Facet,
## at SKADET (55 %) and KRITISK (20 %) in the real main scene, fog and HUD off; saves 2x shots.
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 \
##     --resolution 2560x1440 --path . res://scenes/dev/burn_shots.tscn -- --out=<dir> --tag=<t>

const MAIN_SCENE: String = "res://scenes/main.tscn"
const TYPES: Array[Array] = [
	[1, "power_plant"], [1, "headquarters"], [1, "refinery"],
	[2, "renew_power"], [2, "renew_hq"], [2, "renew_factory"],
]
const STAGES: Array[int] = [55, 20]
## The shots: centre tile, zoom, name.
const VIEWS: Array[Array] = [
	[Vector2i(9, 11), 1.0, "ironward"], [Vector2i(24, 11), 1.0, "facet"], [Vector2i(16, 11), 0.75, "all"]
]
const SETTLE: int = 150  ## Frames before the first shot: the fires have lit.

var _out: String = ""
var _tag: String = "shot"
var _main: Node
var _runner: MatchRunner
var _frames: int = 0
var _set: bool = false
var _shot: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	if _out.is_empty():
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_runner.scenario = _scenario()
	_runner.tick_mode = MatchRunner.TickMode.SYNC
	for child: Node in _main.get_children():
		if &"reveal_enemies" in child:
			child.set(&"reveal_enemies", true)
	add_child(_main)
	(_main.get_node("FogLayer") as CanvasItem).visible = false
	(_main.get_node("Hud") as CanvasLayer).visible = false


func _process(_delta: float) -> void:
	_frames += 1
	var snap: MatchSnapshot = _runner.snapshot
	if snap == null or snap.tick < 2:
		return
	if not _set:
		_set = true
		var world: World = _runner.world
		for row: int in world.hp.size():
			var y: int = world.pos_y[row] / 1000
			var percent: int = 55 if y < 12 else 20
			world.hp[row] = world.type_max_hp[world.type_index[row]] * percent / 100
		_frames = 0
		return
	if _frames < SETTLE + 30 * _shot:
		return
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var view: Array = VIEWS[_shot]
	camera.zoom = Vector2(view[1], view[1])
	camera.centre_on(IsoProjection.cell_centre_px(view[0].x, view[0].y))
	if _frames < SETTLE + 30 * _shot + 5:
		return
	get_viewport().get_texture().get_image().save_png(_out.path_join("%s_%s.png" % [_tag, view[2]]))
	_shot += 1
	if _shot >= VIEWS.size():
		get_tree().quit()


func _scenario() -> ScenarioDef:
	var s: ScenarioDef = ScenarioDef.new()
	s.map_size_tiles = Vector2i(30, 24)
	s.rules = load("res://data/rules.tres")
	s.player_count = 2
	s.factions = [null, load("res://data/factions/fossil.tres"), load("res://data/factions/renew.tres")]
	s.team_triads = PackedInt32Array([0, 0, 3])
	for k: int in TYPES.size():
		for stage: int in 2:
			var spawn: SpawnDef = SpawnDef.new()
			spawn.owner = TYPES[k][0]
			spawn.unit = load("res://data/units/%s.tres" % TYPES[k][1])
			spawn.count = 1
			# Columns by type, SKADET in the rows above y 12, KRITISK below.
			spawn.origin_tile = Vector2i(2 + (k % 3) * 5 + (k / 3) * 15, 4 + stage * 10)
			s.spawns.append(spawn)
	s.camera_start_tile = Vector2i(12, 12)
	return s
