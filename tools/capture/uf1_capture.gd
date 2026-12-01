extends Node
## Developer tool (row UF1): PNG shots of the selected-only cargo bar and the bombers' ammo pips
## on Kestrel Flats for Michael's look check. Not part of the game. It adds four tankers, an
## airfield and four bombers to the local player's base, pauses the match and writes the cargo and
## the shots into the sim by hand (as the harvest and `Air` would), so each shot shows a fixed case.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 2560x1440 --path . \
##     res://tools/capture/uf1_capture.tscn -- --out=<dir> [--tag=landscape]
## 2560 x 1440 is the 1280 x 720 base at a device scale of 2; 1440 x 2560 is the portrait one.
## Writes `<tag>-tankers-<zoom>.png`, `<tag>-bombers-<zoom>.png` and
## `<tag>-bomber-rearmed-<zoom>.png` at zoom 1 and the farthest zoom (0.75).

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const OUT_ARG: String = "--out="
const TAG_ARG: String = "--tag="
const ZOOMS: Array[float] = [1.0, 0.75]
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 6  ## Frames between a change and its shot.
const TANKERS: Array[Vector2i] = [
	Vector2i(11, 3), Vector2i(14, 3), Vector2i(11, 6), Vector2i(14, 6)
]
const BOMBERS: Array[Vector2i] = [Vector2i(17, 12), Vector2i(19, 13), Vector2i(21, 14)]
const FIELD_TILE: Vector2i = Vector2i(12, 12)  ## The airfield's footprint origin.

var _out: String = ""
var _tag: String = "landscape"
var _main: Node
var _frames: int = 0
var _shots: Array[Callable] = []  ## Each step sets the scene and returns the shot's name.
var _step: int = 0
var _wait: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
		elif arg.begins_with(TAG_ARG):
			_tag = arg.trim_prefix(TAG_ARG)
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("uf1_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = scenario.spawns.duplicate()
	for tile: Vector2i in TANKERS:
		spawns.append(_spawn("harvester", tile))
	spawns.append(_spawn("fossil_airfield", FIELD_TILE))
	for tile: Vector2i in BOMBERS:
		spawns.append(_spawn("fossil_bomber", tile))
	spawns.append(_spawn("fossil_bomber", FIELD_TILE + Vector2i(4, -3)))  # The one that rearms.
	scenario.spawns = spawns
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = scenario
	runner.tick_mode = MatchRunner.TickMode.SYNC  # The tool writes the World between ticks.
	add_child(_main)
	for zoom: float in ZOOMS:
		_shots.append(_tankers.bind(zoom))
	for zoom: float in ZOOMS:
		_shots.append(_bombers.bind(zoom))
	for zoom: float in ZOOMS:
		_shots.append(_rearmed.bind(zoom))


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	if _frames == SETTLE_FRAMES:
		_runner().paused = true
	if _wait == 0:
		var shot: String = _shots[_step].call()
		_wait = SHOT_FRAMES
		set_meta(&"shot", shot)
		return
	_wait -= 1
	if _wait > 0:
		return
	var path: String = _out.path_join("%s-%s.png" % [_tag, get_meta(&"shot")])
	get_viewport().get_texture().get_image().save_png(path)
	print("uf1_capture: wrote ", path)
	_step += 1
	_wait = 0
	if _step >= _shots.size():
		get_tree().quit()


## Two tankers selected (full and half loaded) beside two unselected ones (full and half).
@warning_ignore("integer_division")
func _tankers(zoom: float) -> String:
	var world: World = _runner().world
	var rows: PackedInt32Array = _rows_of(&"harvester")
	var capacity: int = world.type_harvest[world.type_index[rows[0]]]
	var loads: Array[int] = [capacity, capacity / 2, capacity, capacity / 2]
	for i: int in rows.size():
		world.cargo[rows[i]] = loads[i]
		_place(rows[i], TANKERS[i])
		world.harvest_mode[rows[i]] = World.HarvestMode.IDLE  # Stays where it is put.
	_runner().run_ticks(2)
	_select([world.unit_id[rows[0]], world.unit_id[rows[1]]])
	_look_at(Vector2i(13, 5), zoom)
	return "tankers-%s" % _zoom_name(zoom)


## Three bombers with 2/2, 1/2 and 0/2 shots, and a fourth that flew home empty by itself and has
## rearmed one shot on its pad (1/2).
func _bombers(zoom: float) -> String:
	var rows: PackedInt32Array = _rows_of(&"fossil_bomber")
	if _runner().world.ammo[rows[3]] == 2:
		_runner().world.ammo[rows[3]] = 0  # Empty: `Air` sends it home to its pad.
	_tick_until(rows[3], 1)
	return _pose_bombers(rows, "bombers-%s" % _zoom_name(zoom), zoom)


## The fourth bomber once it has rearmed both shots on its pad (2/2), beside the other three.
func _rearmed(zoom: float) -> String:
	var rows: PackedInt32Array = _rows_of(&"fossil_bomber")
	_tick_until(rows[3], 2)
	return _pose_bombers(rows, "bomber-rearmed-%s" % _zoom_name(zoom), zoom)


## Runs ticks until bomber row `row` holds `shots` (at most 1200 ticks).
func _tick_until(row: int, shots: int) -> void:
	var guard: int = 0
	while _runner().world.ammo[row] < shots and guard < 1200:
		_runner().run_ticks(1)
		guard += 1
	print("uf1_capture: bomber at %d shots after %d ticks" % [_runner().world.ammo[row], guard])


## Puts the first three bombers back in a row with 2, 1 and 0 shots, selects all four and aims
## the camera between them and the airfield.
func _pose_bombers(rows: PackedInt32Array, shot: String, zoom: float) -> String:
	var world: World = _runner().world
	var shots: Array[int] = [2, 1, 0]
	for i: int in BOMBERS.size():
		world.ammo[rows[i]] = shots[i]
		_place(rows[i], BOMBERS[i])
	_runner().run_ticks(2)
	var ids: Array[int] = []
	for row: int in rows:
		ids.append(world.unit_id[row])
	_select(ids)
	_look_at(Vector2i(16, 13), zoom)
	return shot


## Puts row `row` on the centre of `tile`, idle.
func _place(row: int, tile: Vector2i) -> void:
	var world: World = _runner().world
	world.pos_x[row] = tile.x * World.MILLI_PER_TILE + World.TILE_CENTRE
	world.pos_y[row] = tile.y * World.MILLI_PER_TILE + World.TILE_CENTRE
	world.order[row] = World.Order.IDLE


func _runner() -> MatchRunner:
	return _main.get_node("MatchRunner") as MatchRunner


func _spawn(unit: String, tile: Vector2i) -> SpawnDef:
	var made: SpawnDef = SpawnDef.new()
	made.owner = 1
	made.unit = load("res://data/units/%s.tres" % unit)
	made.count = 1
	made.origin_tile = tile
	return made


## The rows of the local player's units of `type_id`, in row order.
func _rows_of(type_id: StringName) -> PackedInt32Array:
	var world: World = _runner().world
	var type: int = world.type_ids.find(type_id)
	var out: PackedInt32Array = PackedInt32Array()
	for row: int in world.unit_id.size():
		if world.type_index[row] == type and world.owner[row] == 1:
			out.append(row)
	return out


func _select(ids: Array[int]) -> void:
	var controller: Node = _main.get_node("PlayerController")
	controller.selection.set_ids(PackedInt32Array(ids))


func _look_at(tile: Vector2i, zoom: float) -> void:
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(zoom, zoom)
	camera.centre_on(IsoProjection.cell_centre_px(tile.x, tile.y))


func _zoom_name(zoom: float) -> String:
	return "zoom%03d" % int(round(zoom * 100.0))
