extends Node
## Developer tool (plan row P890): PNG shots of own and enemy buildings of every footprint (1x1, 2x2
## and 3x3) at the damage stages SKADET and KRITISK, neither selected nor hit within the bar's
## RECENT_MS, for Michael's look gate. Not part of the game.
##   xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --resolution WxH --path . \
##     res://tools/capture/bars_capture.tscn -- --out=<dir> --tag=<name>
## It opens Kestrel Flats at the default zoom, places a row of own buildings and a row of enemy
## ones, reveals the map for the local player (the fog's map reveal), sets their hp, waits past
## the hit window and writes `<name>_skadet.png` and `<name>_kritisk.png`. The PNGs are never
## committed.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const OPPONENT: String = "res://data/ai/dummy_renew.tres"
const SETTLE_FRAMES: int = 30
const WAIT_MS: int = 4000  ## Past HealthBarLayer.RECENT_MS, so no bar is a hit's.
## Footprint origins (col, row) of the own row, then the enemy row, 1x1, 2x2 and 3x3.
const OWN: Array[Array] = [
	["defence_turret", 12, 14], ["power_plant", 15, 14], ["headquarters", 19, 14]
]
## The two defences stand at opposite ends, out of each other's range, so nothing fires.
const ENEMY: Array[Array] = [
	["renew_hq", 11, 19], ["renew_power", 15, 19], ["renew_defence", 21, 20]
]
const SKADET_PERCENT: int = 50  ## Between the stage lines 67 and 34.
const KRITISK_PERCENT: int = 20  ## Under 34.

var _out: String = ""
var _tag: String = ""
var _main: Node
var _frames: int = 0
var _rows: PackedInt32Array = PackedInt32Array()
var _step: int = 0
var _since: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("bars_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = load(SCENARIO)
	var opponents: Array[AiDef] = [load(OPPONENT) as AiDef]
	runner.opponents = opponents
	runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	if _frames == SETTLE_FRAMES:
		runner.paused = true
		_place(runner)
		_stage(runner, SKADET_PERCENT)
		return
	if Time.get_ticks_msec() - _since < WAIT_MS:
		return
	if _step == 0:
		_save("skadet")
		_stage(runner, KRITISK_PERCENT)
		_step = 1
	else:
		_save("kritisk")
		get_tree().quit()


func _place(runner: MatchRunner) -> void:
	var world: World = runner.world
	for spec: Array in OWN:
		_rows.append(
			world.add_building(1, world.type_ids.find(StringName(spec[0])), spec[1], spec[2])
		)
	for spec: Array in ENEMY:
		_rows.append(
			world.add_building(2, world.type_ids.find(StringName(spec[0])), spec[1], spec[2])
		)
	world.fog.reveal(1, 1)  # The map reveal: the enemy row is in sight, with no unit to fire on.
	var camera: Camera2D = _main.get_node("Camera") as Camera2D
	camera.position = IsoProjection.cell_centre_px(17, 17)


## Sets every placed building to `percent` of its max hp (ids are kept: rows can move).
func _stage(runner: MatchRunner, percent: int) -> void:
	var world: World = runner.world
	for id: int in _rows:
		var row: int = world.unit_id.find(id)
		if row >= 0:
			world.hp[row] = world.type_max_hp[world.type_index[row]] * percent / 100
	runner.run_ticks(1)
	_since = Time.get_ticks_msec()


func _save(stage: String) -> void:
	var path: String = _out.path_join("%s_%s.png" % [_tag, stage])
	get_viewport().get_texture().get_image().save_png(path)
	print("bars_capture: wrote ", path)
