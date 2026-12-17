extends Node
## Developer tool (row 255 CRUSH2, proof branch only): an enemy rifle squad dies next to an own tank;
## with --crush its death tick carries a CRUSHED record (ADR 0070 section 5) before the DIED, as
## CRUSH1 will write it. Shots at the death tick and 2, 5 and 9 ticks after it.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 \
##     --path . res://tools/capture/crush_capture.tscn -- --out=<dir> --tag=<name> [--crush] [--reduced]

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const TANK_TILE: Vector2i = Vector2i(14, 14)
const SQUAD_TILE: Vector2i = Vector2i(16, 14)
const SETTLE_FRAMES: int = 30
const SHOTS: Array[int] = [0, 2, 5, 9]

var _out: String = ""
var _tag: String = "crush"
var _crush: bool = false
var _reduced: bool = false
var _main: Node
var _frames: int = 0
var _victim: int = -1
var _after: int = -1  ## Ticks since the death tick, -1 before it.
var _save: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg == "--crush":
			_crush = true
		elif arg == "--reduced":
			_reduced = true
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	var spawns: Array[SpawnDef] = []
	for spawn: SpawnDef in scenario.spawns:
		if spawn.owner == 1 and spawn.unit.resource_path.get_file().get_basename() == "headquarters":
			spawns.append(spawn)
	spawns.append(_spawn("light_tank", TANK_TILE, 1))
	spawns.append(_spawn("rifle_squad", SQUAD_TILE, 2))
	scenario.spawns = spawns
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = scenario
	runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _save != "":
		var path: String = _out.path_join("%s-t%s.png" % [_tag, _save])
		get_viewport().get_texture().get_image().save_png(path)
		print("crush_capture: wrote ", path)
		_save = ""
		if _after >= SHOTS[-1]:
			get_tree().quit()
		return
	if _frames < SETTLE_FRAMES:
		return
	if _frames == SETTLE_FRAMES:
		_setup()
		return
	_runner().run_ticks(1)
	if _after >= 0:
		_after += 1
	if _after in SHOTS:
		_save = str(_after)


func _setup() -> void:
	var runner: MatchRunner = _runner()
	runner.paused = true
	var effects: EffectsLayer = _main.get_node("EffectsLayer") as EffectsLayer
	effects.life = effects.life.duplicate() as LifeSettings
	effects.life.reduced = _reduced
	# The injection runs before the layers read the tick.
	runner.ticked.disconnect(effects._on_ticked)
	runner.ticked.disconnect(effects.crush._on_ticked)
	runner.ticked.connect(_inject)
	runner.ticked.connect(effects._on_ticked)
	runner.ticked.connect(effects.crush._on_ticked)
	var world: World = runner.world
	for row: int in world.unit_id.size():
		if world.owner[row] == 2 and world.type_ids[world.type_index[row]] == &"rifle_squad":
			_victim = world.unit_id[row]
			world.hp[row] = 0  # REMOVE writes its DIED in the next tick.
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2.ONE * 2.0
	camera.centre_on(IsoProjection.cell_centre_px(15, 14))


func _inject(_tick: int) -> void:
	var snap: MatchSnapshot = _runner().snapshot
	var events: PackedInt32Array = snap.events
	for at: int in range(0, events.size(), World.EVENT_STRIDE):
		if events[at] == World.Event.DIED and events[at + 1] == _victim:
			_after = 0
			_save = "0"
			if _crush:
				var crushed: PackedInt32Array = PackedInt32Array([CrushFx.CRUSHED_EVENT])
				crushed.append_array(events.slice(at + 1, at + 6))
				crushed.append_array(PackedInt32Array([0, 1]))
				crushed.append_array(events)
				snap.events = crushed
			return


func _runner() -> MatchRunner:
	return _main.get_node("MatchRunner") as MatchRunner


func _spawn(unit: String, tile: Vector2i, owner_id: int) -> SpawnDef:
	var made: SpawnDef = SpawnDef.new()
	made.owner = owner_id
	made.unit = load("res://data/units/%s.tres" % unit)
	made.count = 1
	made.origin_tile = tile
	return made
