extends Node
## Developer tool (plan row P611): PNG shots of the open build drawer with a mix of tile states,
## for Michael's look gate. Not part of the game.
##   xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --resolution WxH --path . \
##     res://tools/capture/drawer_capture.tscn -- --out=<dir> --tag=<name>
## Writes `<name>.png` (building and queued tiles, the dearer cards unaffordable) and
## `<name>_ready.png` (a finished card's Ready banner). The sidebar test helper is loaded by path at
## run time, never preloaded: the export filter leaves `tests/` out. The PNGs are never committed.

const SIDEBAR_WORLD: String = "res://tests/ui/support/sidebar_world.gd"

var _sw: GDScript
var _out: String = ""
var _tag: String = ""
var _main: Node
var _frames: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	if _out.is_empty():
		# Opened without --out (the scene scan instantiates every scene): it does nothing.
		print("drawer_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_sw = load(SIDEBAR_WORLD) as GDScript
	var scenario: ScenarioDef = (
		(load("res://data/scenarios/skirmish_kestrel_flats.tres") as ScenarioDef).duplicate()
	)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = scenario
	var opponents: Array[AiDef] = [load("res://data/ai/dummy_renew.tres") as AiDef]
	runner.opponents = opponents
	runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)


func _process(_d: float) -> void:
	_frames += 1
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	var side: BuildSidebar = _main.get_node("Hud").find_child("BuildSidebar", true, false)
	if _frames == 30:
		runner.paused = true
		side.open()
	elif _frames == 60:
		_stage(runner, side, "progress")
	elif _frames == 75:
		_save("")
		_stage(runner, side, "ready")
	elif _frames == 90:
		_save("_ready")
		get_tree().quit()


func _stage(runner: MatchRunner, side: BuildSidebar, kind: String) -> void:
	var world: World = runner.world
	var done: int = (
		world.type_build_ticks[_sw.type_of(world, "power_plant")] * Production.PROGRESS_PER_TICK
	)
	if kind == "progress":
		world.credits[1] = 1300  # The dearer cards cannot be paid.
		_sw.enqueue(world, World.Tab.STRUCTURES, ["power_plant", "power_plant"], done / 2)
	else:
		world.credits[1] = 2500
		_sw.enqueue(world, World.Tab.STRUCTURES, ["power_plant", "barracks", "barracks"], done)
	side.select_tab(World.Tab.STRUCTURES)
	runner.run_ticks(1)
	side.refresh()


func _save(suffix: String) -> void:
	var path: String = _out.path_join("%s%s.png" % [_tag, suffix])
	get_viewport().get_texture().get_image().save_png(path)
	print("drawer_capture: wrote ", path)
