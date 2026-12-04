extends Node
## Developer tool (row P800, proof branch only): PNG shots of a tanker docking at its refinery for
## Michael's look check. Not part of the game. Player 1 gets a refinery of its faction by its
## Headquarters and a full tanker a few tiles off in RETURN; the sim drives it home and unloads it,
## and the tool shoots it on the way in and while it unloads (docked, side-on, selected so the
## cargo bar shows).
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 \
##     --resolution 2560x1440 --path . \
##     res://tools/capture/dock_capture.tscn -- --out=<dir> --faction=fossil|renew [--tag=landscape]
## The Xvfb screen must match the resolution (1440x2560 for portrait): the HUD keeps to the
## display's safe area, and Xvfb's default 1280x1024 screen squeezes it mid-window.
## Writes `<tag>-<faction>-arriving.png` and `<tag>-<faction>-docked.png` at zoom 1. `--block` (B40)
## makes the dock tile impassable first, so the tanker unloads on a ring tile (P697e).

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_kestrel_flats.tres"
const REFINERY_TILE: Vector2i = Vector2i(12, 7)  ## Footprint origin: SOUTH facing on this map.
const TANKER_TILE: Vector2i = Vector2i(18, 13)
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 8

var _out: String = ""
var _tag: String = "landscape"
var _faction: String = "fossil"
var _main: Node
var _frames: int = 0
var _phase: int = 0
var _wait: int = 0
var _shot: String = ""
var _block: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg == "--block":
			_block = true
		elif arg.begins_with("--faction="):
			_faction = arg.trim_prefix("--faction=")
	if _out.is_empty():
		print("dock_capture: pass --out=<dir> after -- to save the shots")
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
	spawns.append(_spawn("renew_refinery" if renew else "refinery", REFINERY_TILE))
	spawns.append(_spawn("renew_tanker" if renew else "harvester", TANKER_TILE))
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
		_start()
		return
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var path: String = _out.path_join("%s-%s-%s.png" % [_tag, _faction, _shot])
			get_viewport().get_texture().get_image().save_png(path)
			print("dock_capture: wrote ", path)
		return
	match _phase:
		0:
			_tick_while(func() -> bool: return _distance() > 2600, 600)
			_take("arriving")
		1:
			_tick_while(func() -> bool: return _mode() != World.HarvestMode.UNLOAD, 600)
			_runner().run_ticks(6)  # 400 ms into the unload: past the blend.
			_take("docked")
		_:
			print("dock_capture: mode %d cargo %d" % [_mode(), _runner().world.cargo[_tanker()]])
			get_tree().quit()
	_phase += 1


func _start() -> void:
	var world: World = _runner().world
	var row: int = _tanker()
	if _block:  # The first terrain the tanker cannot cross, on the dock tile.
		var cell: int = (REFINERY_TILE.y + 3) * world.map_cols + REFINERY_TILE.x + 1
		var move_class: int = world.type_move_class[world.type_index[row]]
		for kind: int in world.terrain_ids.size():
			world.set_terrain(cell, kind)
			if not world.is_passable(cell, move_class):
				break
		print("dock_capture: dock tile blocked: ", not world.is_passable(cell, move_class))
	world.cargo[row] = world.type_harvest[world.type_index[row]]
	world.harvest_mode[row] = World.HarvestMode.RETURN
	_runner().run_ticks(1)
	var controller: Node = _main.get_node("PlayerController")
	controller.selection.set_ids(PackedInt32Array([world.unit_id[row]]))
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2.ONE
	var bay: Vector2 = IsoProjection.cell_centre_px(REFINERY_TILE.x + 1, REFINERY_TILE.y + 3)
	var shift: Vector2 = Vector2(260.0, -40.0) if _tag == "landscape" else Vector2(40.0, 40.0)
	camera.centre_on(bay + shift)  # Landscape: the refinery left of the HUD's column.


func _take(shot: String) -> void:
	_shot = shot
	_wait = SHOT_FRAMES


func _tick_while(more: Callable, guard: int) -> void:
	var ticks: int = 0
	while more.call() and ticks < guard:
		_runner().run_ticks(1)
		ticks += 1
	print("dock_capture: %d ticks, mode %d" % [ticks, _mode()])


func _distance() -> float:
	var world: World = _runner().world
	var row: int = _tanker()
	var dock: Vector2 = Vector2(
		(REFINERY_TILE.x + 1) * 1000 + 500, (REFINERY_TILE.y + 3) * 1000 + 500
	)
	return Vector2(world.pos_x[row], world.pos_y[row]).distance_to(dock)


func _mode() -> int:
	return _runner().world.harvest_mode[_tanker()]


func _tanker() -> int:
	var world: World = _runner().world
	for row: int in world.unit_id.size():
		if world.owner[row] == 1 and world.type_harvest[world.type_index[row]] > 0:
			return row
	return -1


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
