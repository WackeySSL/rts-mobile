extends Node
## Developer tool (plan row P801, ADR 0060 section 10): PNG shots of a refinery's arm through one
## unload at the dock, for the lead's look check. Not part of the game. The arm is the crafted
## fixture (`tests/view/support/door_rig.gd`, plain shapes: P802 brings the art), on an Oil Works
## at (14, 3) facing SOUTH with its tanker docked (UNLOAD, `home` the refinery), the match paused
## and the published tick and alpha set by hand, so each shot is one moment of the sequence.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . \
##     res://scenes/dev/arm_capture.tscn -- --out=<dir>
## Writes `arm-<NN>-<ms>ms-<step>.png`, a crop round the refinery.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const Rig: GDScript = preload("res://tests/view/support/building_rig.gd")
const Recoil: GDScript = preload("res://tests/view/support/recoil_rig.gd")
const OUT_ARG: String = "--out="
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 6
const TICK_MS: float = 1000.0 / 15.0
const DOCK_TICK: int = 100
const LEAVE_TICK: int = 120  ## A 20-tick unload (the Oil Works').
const REFINERY: int = 1
const TANKER: int = 2
## [ms from the dock, label]; the lift shots count from LEAVE_TICK.
const SHOTS: Array[Array] = [
	[-100.0, "rest"],
	[50.0, "swing1"],
	[200.0, "swing2"],
	[300.0, "connected"],
	[480.0, "pump-lamp"],
	[650.0, "connected"],
	[830.0, "pump-lamp"],
	[1383.4, "lift-a"],
	[1513.4, "lift-b"],
	[1700.0, "folded"],
]

var _out: String = ""
var _main: Node
var _frames: int = 0
var _shot: int = 0
var _wait: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG):
			_out = arg.trim_prefix(OUT_ARG)
	if _out.is_empty():
		print("arm_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	var spawns: Array[SpawnDef] = [
		Rig.spawn(1, "refinery", 14, 3),
		Rig.spawn(1, "harvester", 15, 6),
		Rig.spawn(2, "refinery", 26, 26),
	]
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	runner.scenario = Rig.scenario(spawns)
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	var snap: MatchSnapshot = runner.snapshot
	if _frames == SETTLE_FRAMES:
		runner.paused = true
		var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
		camera.zoom = Vector2.ONE * 2.0
		camera.centre_on(IsoProjection.cell_centre_px(15, 4))
	var ms: float = SHOTS[_shot][0]
	var at: float = DOCK_TICK * TICK_MS + ms
	var tick: int = int(at / TICK_MS)
	var row: int = snap.index_of(TANKER)
	var docked: bool = tick >= DOCK_TICK and tick < LEAVE_TICK
	snap.harvest_mode[row] = World.HarvestMode.UNLOAD if docked else World.HarvestMode.SEEK
	snap.home[row] = REFINERY if docked else 0
	var dock: Vector2i = Harvest._dock(runner.world, runner.world.index_of(REFINERY))  # The sim's.
	snap.pos_x[row] = dock.x
	snap.pos_y[row] = dock.y
	snap.prev_pos_x[row] = dock.x
	snap.prev_pos_y[row] = dock.y
	if _wait == 0:
		_wait = SHOT_FRAMES
		# Walk the clock from the dock up to the shot, so the stamps are the sequence's own.
		var from: int = DOCK_TICK if ms >= 0.0 else tick
		for step: int in range(from, tick + 1):
			var during: bool = step >= DOCK_TICK and step < LEAVE_TICK
			snap.harvest_mode[row] = World.HarvestMode.UNLOAD if during else World.HarvestMode.SEEK
			snap.home[row] = REFINERY if during else 0
			Recoil.at(runner, step, 0.0)
			(_main.get_node("UnitLayer") as Node)._process(0.0)  # Its docks: the arms' bays.
			(_main.get_node("BuildingLayer") as Node)._process(0.0)
	Recoil.at(runner, tick, (at - tick * TICK_MS) / TICK_MS)
	_wait -= 1
	if _wait > 0:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	var centre: Vector2 = camera.world_to_screen(IsoProjection.cell_centre_px(15, 4))
	var box: Rect2i = Rect2i(Vector2i(centre) - Vector2i(260, 220), Vector2i(520, 400))
	box = box.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if OS.get_cmdline_user_args().has("--full"):
		box = Rect2i(Vector2i.ZERO, image.get_size())  # The whole screen, HUD included.
	var path: String = _out.path_join(
		"arm-%02d-%04dms-%s.png" % [_shot, int(maxf(ms, 0.0)), SHOTS[_shot][1]]
	)
	image.get_region(box).save_png(path)
	print("arm_capture: wrote ", path)
	_shot += 1
	if _shot >= SHOTS.size():
		get_tree().quit()
