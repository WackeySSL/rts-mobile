extends Node
## Developer tool (row P830, proof only, not for merge): PNG shots of an oil field's prop on Kestrel
## Flats for Michael's look check, today's wellhead (run on main) against the nodding pumpjack.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2560x1440 --path . \
##     res://scenes/dev/p830_capture.tscn -- --out=<dir> [--tag=landscape] [--nod]
## 2560 x 1440 is the 1280 x 720 base at a device scale of 2; 1440 x 2560 is the portrait one.
## Writes `<tag>-field-zoomNNN.png` at zoom 1 and the nearest zoom, centred on the oil field nearest
## the local player's base; with --nod also `<tag>-nod-fNN.png`, one per pumpjack frame (the match
## stepped `pumpjack_frame_ms` of ticks between shots), at the nearest zoom.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 6

var _out: String = ""
var _tag: String = "landscape"
var _nod: bool = false
var _main: Node
var _frames: int = 0
var _shots: Array[Callable] = []
var _step: int = 0
var _wait: int = 0
var _field: Vector2i = Vector2i.ZERO


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg == "--nod":
			_nod = true
	if _out.is_empty():
		print("p830_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	# A light tank of the local player beside the field lifts the fog off it (Kestrel's field
	# nearest the base is at (17, 5)) and shows a unit's size next to the prop.
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = scenario.spawns.duplicate()
	var tank: SpawnDef = SpawnDef.new()
	tank.owner = 1
	tank.unit = load("res://data/units/light_tank.tres")
	tank.count = 1
	tank.origin_tile = Vector2i(15, 7)
	spawns.append(tank)
	scenario.spawns = spawns
	runner.scenario = scenario
	runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)


func _levels() -> Array[float]:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var levels: Array[float] = []
	levels.assign(camera.settings.zoom_levels)
	return levels


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	if _frames == SETTLE_FRAMES:
		_runner().paused = true
		_field = _pick_field()
		var nearest: float = _levels().max()
		for zoom: float in [1.0, nearest]:
			_shots.append(_field_shot.bind(zoom))
		if _nod:
			var ticks: int = _ticks_per_frame()
			for frame: int in 12:
				_shots.append(_nod_shot.bind(frame, ticks, nearest))
	if _wait == 0:
		set_meta(&"shot", _shots[_step].call())
		_wait = SHOT_FRAMES
		return
	_wait -= 1
	if _wait > 0:
		return
	var path: String = _out.path_join("%s-%s.png" % [_tag, get_meta(&"shot")])
	get_viewport().get_texture().get_image().save_png(path)
	print("p830_capture: wrote ", path)
	_step += 1
	if _step >= _shots.size():
		get_tree().quit()


## The tile of the field prop nearest the local player's base (the first spawn of owner 1).
func _pick_field() -> Vector2i:
	var ground: Node = _main.get_node("GroundLayer")
	var fields: FieldLayer = ground.get_node("Fields") as FieldLayer
	var snap: MatchSnapshot = _runner().snapshot
	var base: Vector2i = Vector2i.ZERO
	for spawn: SpawnDef in _runner().scenario.spawns:
		if spawn.owner == 1:
			base = spawn.origin_tile
			break
	var best: Vector2i = Vector2i.ZERO
	var best_gap: int = -1
	for cell: int in fields.wellhead_cells():
		var tile: Vector2i = Vector2i(cell % snap.map_cols, cell / snap.map_cols)
		var gap: int = (tile - base).length_squared()
		if best_gap < 0 or gap < best_gap:
			best = tile
			best_gap = gap
	print("p830_capture: field at ", best)
	return best


func _ticks_per_frame() -> int:
	var life: LifeSettings = load("res://data/life_settings.tres") as LifeSettings
	var frame_ms: int = int(life.get(&"pumpjack_frame_ms")) if &"pumpjack_frame_ms" in life else 400
	return maxi(1, roundi(frame_ms * Sim.TICK_RATE / 1000.0))


func _field_shot(zoom: float) -> String:
	_look_at(_field, zoom)
	return "field-zoom%03d" % roundi(zoom * 100.0)


func _nod_shot(frame: int, ticks: int, zoom: float) -> String:
	if frame > 0:
		_runner().run_ticks(ticks)
	_look_at(_field, zoom)
	return "nod-f%02d" % frame


func _runner() -> MatchRunner:
	return _main.get_node("MatchRunner") as MatchRunner


func _look_at(tile: Vector2i, zoom: float) -> void:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(zoom, zoom)
	camera.centre_on(IsoProjection.cell_centre_px(tile.x, tile.y))
