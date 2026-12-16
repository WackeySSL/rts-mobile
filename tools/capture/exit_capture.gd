extends Node
## Developer tool (row 240, proof only): PNG shots of infantry leaving a Bunkhouse (or a Crew Hall)
## that faces NORTH and one that faces WEST, for Michael's look check. Not part of the game.
## Player 1 gets its Headquarters and the two halls on Kestrel Flats (64 x 64): one below the
## centre (it faces NORTH) and one right of it (it faces WEST). Each hall finishes two squads
## (`ProductionSpawn.spawn`, as a finished queue item does), the sim runs `WALK_TICKS`, and the
## tool shoots each hall with its squads selected.
##   xvfb-run -a -s "-screen 0 1440x2560x24" godot --rendering-driver opengl3 \
##     --resolution 1440x2560 --path . \
##     res://tools/capture/exit_capture.tscn -- --out=<dir> --tag=before|after [--faction=renew]
## Writes `<tag>-<faction>-north.png` and `<tag>-<faction>-west.png` at zoom 1.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const NORTH_TILE: Vector2i = Vector2i(31, 44)  ## Footprint origin below the centre: NORTH.
const WEST_TILE: Vector2i = Vector2i(44, 31)  ## Footprint origin right of the centre: WEST.
const SQUADS: int = 2
const WALK_TICKS: int = 20
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 8

var _out: String = ""
var _tag: String = "before"
var _faction: String = "fossil"
var _main: Node
var _frames: int = 0
var _phase: int = 0
var _wait: int = 0
var _shot: String = ""
var _new: Dictionary = {}  ## Shot name -> the ids of the squads its hall made.


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--faction="):
			_faction = arg.trim_prefix("--faction=")
	if _out.is_empty():
		print("exit_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	var renew: bool = _faction == "renew"
	if renew:  # Player 1 plays the Facet side; the seats keep their places.
		var factions: Array[FactionDef] = scenario.factions.duplicate()
		factions[1] = scenario.factions[2]
		factions[2] = scenario.factions[1]
		scenario.factions = factions
	var spawns: Array[SpawnDef] = []
	for spawn: SpawnDef in scenario.spawns:
		if spawn.owner == 1:
			spawns.append(_own(spawn, "renew_hq" if renew else "headquarters"))
	var hall: String = "renew_barracks" if renew else "barracks"
	spawns.append(_spawn(hall, NORTH_TILE))
	spawns.append(_spawn(hall, WEST_TILE))
	scenario.spawns = spawns
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = scenario
	runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	if _frames == SETTLE_FRAMES:
		_runner().paused = true
		_train()
		return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var path: String = _out.path_join("%s-%s-%s.png" % [_tag, _faction, _shot])
			get_viewport().get_texture().get_image().save_png(path)
			print("exit_capture: wrote ", path)
		return
	match _phase:
		0:
			_aim("north", NORTH_TILE)
		1:
			_aim("west", WEST_TILE)
		_:
			get_tree().quit()
	_phase += 1


## Each hall finishes `SQUADS` rifle squads, then the sim runs `WALK_TICKS`.
func _train() -> void:
	var world: World = _runner().world
	var rifle: int = _type(world, &"renew_rifle" if _faction == "renew" else &"rifle_squad")
	for shot: String in ["north", "west"]:
		var hall: int = _hall_at(world, NORTH_TILE if shot == "north" else WEST_TILE)
		var before: int = world.unit_id.size()
		for _squad: int in SQUADS:
			for _try: int in 40:  # A hall with a door waits out its gate first.
				if ProductionSpawn.spawn(world, 1, rifle, hall):
					break
				_runner().run_ticks(1)
		var ids: PackedInt32Array = PackedInt32Array()
		for row: int in range(before, world.unit_id.size()):
			ids.append(world.unit_id[row])
		_new[shot] = ids
		print(
			(
				"exit_capture: %s hall faces %d, %d squads"
				% [shot, Buildings.facing_of(world, hall), ids.size()]
			)
		)
	_runner().run_ticks(WALK_TICKS)


func _aim(shot: String, tile: Vector2i) -> void:
	var controller: Node = _main.get_node("PlayerController")
	controller.selection.set_ids(_new[shot])
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2.ONE
	camera.centre_on(IsoProjection.cell_centre_px(tile.x + 1, tile.y + 1))
	_shot = shot
	_wait = SHOT_FRAMES


func _hall_at(world: World, tile: Vector2i) -> int:
	for row: int in world.unit_id.size():
		if world.type_foot_w[world.type_index[row]] > 0 and world.footprint_origin(row) == tile:
			return row
	return -1


func _type(world: World, id: StringName) -> int:
	return world.type_ids.find(id)


func _runner() -> MatchRunner:
	return _main.get_node("MatchRunner") as MatchRunner


func _own(spawn: SpawnDef, unit: String) -> SpawnDef:
	var made: SpawnDef = _spawn(unit, spawn.origin_tile)
	made.count = spawn.count
	return made


func _spawn(unit: String, tile: Vector2i) -> SpawnDef:
	var made: SpawnDef = SpawnDef.new()
	made.owner = 1
	made.unit = load("res://data/units/%s.tres" % unit)
	made.count = 1
	made.origin_tile = tile
	return made
