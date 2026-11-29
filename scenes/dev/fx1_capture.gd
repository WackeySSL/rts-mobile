extends Node
# gdlint: disable=max-returns
## SPIKE (FX1, not for merge): stages the five fire, smoke and crater scenes of the FX1 look check
## in the real main scene, on `dev_strikes`, the fog and the HUD off. Run it under the movie maker
## so every frame is one fixed step of match time:
##   xvfb-run -a godot --rendering-driver opengl3 --path . --fixed-fps 30 \
##     --write-movie <dir>/f.png res://scenes/dev/fx1_capture.tscn -- --scene=N --zoom=Z --fx=before
## Scenes: 1 buildings at SKADET and KRITISK, 2 a burning vehicle, 3 shell impacts, 4 a Deep Bore
## rupture (bomb) and its crater, 5 a building collapse and its crater. `--fx` picks the look
## (`FxLook`): before, a (shaders) or b (baked flipbooks). It quits after `--frames` frames.
## Scene 6 is the marker sheet: every building at `--stage=1` (SKADET) or 2 (KRITISK), the effects
## hidden, each sheet emitter drawn as a cross (damage red, dmg_gas cyan, dmg_spark yellow, smoke
## white), the camera on the first building of `--type=<type id>`.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/dev_strikes.tres"
const KRITISK_PERCENT: int = 20
const SKADET_PERCENT: int = 55

var _scene: int = 1
var _zoom: float = 1.0
var _frames_max: int = 240
var _frame: int = 0
var _main: Node
var _runner: MatchRunner
var _staged: bool = false
var _fired: bool = false
var _stage_of: int = 1
var _type: StringName = &"power_plant"


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene = int(arg.trim_prefix("--scene="))
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.trim_prefix("--zoom="))
		elif arg.begins_with("--frames="):
			_frames_max = int(arg.trim_prefix("--frames="))
		elif arg.begins_with("--stage="):
			_stage_of = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--type="):
			_type = StringName(arg.trim_prefix("--type="))
		elif arg == "--broken":
			FxLook.broken = true
		elif arg.begins_with("--fx="):
			FxLook.route = arg.trim_prefix("--fx=")
	if OS.get_cmdline_user_args().is_empty():
		set_process(false)  # The scene scan: do nothing.
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_runner.scenario = load(SCENARIO)
	_runner.tick_mode = MatchRunner.TickMode.SYNC
	for child: Node in _main.get_children():
		if &"reveal_enemies" in child:
			child.set(&"reveal_enemies", true)
	# The movie maker steps frames, not real time: the effects' frame clock follows the frames.
	(_main.get_node("EffectsLayer") as EffectsLayer).clock = func() -> int:
		return _frame * 1000 / 30
	add_child(_main)
	(_main.get_node("FogLayer") as CanvasItem).visible = false
	(_main.get_node("Hud") as CanvasLayer).visible = false
	if _scene == 6:
		(_main.get_node("LifeFx") as CanvasItem).visible = false
		var marks: Markers = Markers.new()
		marks.capture = self
		_main.add_child(marks)


func _process(_delta: float) -> void:
	_frame += 1
	var snap: MatchSnapshot = _runner.snapshot
	if snap == null or snap.tick < 1:
		return
	if not _staged:
		_stage()
		_staged = true
	if not _fired and snap.tick >= 15:
		_fire()
		_fired = true
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(_zoom, _zoom)
	camera.centre_on(_focus())
	if _frame >= _frames_max:
		get_tree().quit()


func _focus() -> Vector2:
	match _scene:
		1:
			return IsoProjection.cell_centre_px(8, 9)
		2:
			return IsoProjection.cell_centre_px(23, 12)
		3:
			return IsoProjection.cell_centre_px(33, 14)
		4:
			return IsoProjection.cell_centre_px(20, 18)
		6:
			var world: World = _runner.world
			for owner: int in [1, 2]:
				var rows: PackedInt32Array = _rows(owner, _type)
				if not rows.is_empty():
					var at: Vector2 = IsoProjection.ground_to_px(
						world.pos_x[rows[0]], world.pos_y[rows[0]]
					)
					return at - Vector2(0.0, 40.0)
			return Vector2.ZERO
		_:
			return IsoProjection.cell_centre_px(29, 16)


func _rows(owner: int, type: StringName) -> PackedInt32Array:
	var world: World = _runner.world
	var found: PackedInt32Array = PackedInt32Array()
	for row: int in world.unit_id.size():
		if world.owner[row] == owner and world.type_ids[world.type_index[row]] == type:
			found.append(row)
	return found


func _set_percent(row: int, percent: int) -> void:
	var world: World = _runner.world
	world.hp[row] = maxi(1, world.type_max_hp[world.type_index[row]] * percent / 100)


func _stage() -> void:
	var world: World = _runner.world
	var plants: PackedInt32Array = _rows(1, &"power_plant")
	if _scene == 1 and plants.size() >= 2:
		_set_percent(plants[0], SKADET_PERCENT)
		_set_percent(plants[1], KRITISK_PERCENT)
	if _scene == 3:  # Two tanks put down in range of a rifle squad standing on open ground.
		var tanks: PackedInt32Array = _rows(1, &"light_tank")
		for k: int in 2:
			var row: int = tanks[k]
			world.pos_x[row] = 30500
			world.pos_y[row] = 13500 + k * 1500
	if _scene == 2:
		var tanks: PackedInt32Array = _rows(1, &"light_tank")
		_set_percent(tanks[0], KRITISK_PERCENT)
		_set_percent(tanks[1], 40)
	if _scene == 6:
		for row: int in world.unit_id.size():
			if world.type_foot_w[world.type_index[row]] > 0:
				_set_percent(row, SKADET_PERCENT if _stage_of == 1 else KRITISK_PERCENT)
	print("fx1_capture: scene %d staged at tick %d" % [_scene, _runner.snapshot.tick])


func _fire() -> void:
	var world: World = _runner.world
	if _scene == 3:
		var tanks: PackedInt32Array = _rows(1, &"light_tank")
		var rifles: PackedInt32Array = _rows(2, &"renew_rifle")
		var ids: PackedInt32Array = PackedInt32Array(
			[world.unit_id[tanks[0]], world.unit_id[tanks[1]]]
		)
		CommandQueue.submit(Command.attack(1, ids, world.unit_id[rifles[0]]))
	if _scene == 5:
		world.hp[_rows(2, &"renew_barracks")[0]] = 0
	if _scene == 4:
		var bore: PackedInt32Array = _rows(1, &"fossil_strike")
		CommandQueue.submit(Command.superweapon(1, world.unit_id[bore[0]], 20500, 18500))


## The marker sheet's overlay: a cross on every emitter point of every building's sheet.
class Markers:
	extends Node2D

	const COLOURS: Dictionary = {
		"damage": Color(1.0, 0.15, 0.1),
		"dmg_gas": Color(0.1, 0.9, 1.0),
		"dmg_spark": Color(1.0, 0.9, 0.1),
	}
	var capture: Node

	func _ready() -> void:
		z_index = 200
		z_as_relative = false

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var runner: MatchRunner = capture.get("_runner")
		var sort: WorldSort = capture.get("_main").get_node("WorldSort")
		var world: World = runner.world
		if world == null:
			return
		for row: int in world.unit_id.size():
			var type: int = world.type_index[row]
			if world.type_foot_w[type] <= 0:
				continue
			var sheet: IsoSheetDef = sort.sheet(world.type_ids[type])
			if sheet == null:
				continue
			var centre: Vector2 = IsoProjection.ground_to_px(world.pos_x[row], world.pos_y[row])
			for index: int in sheet.emitters.size():
				var kind: String = sheet.emitters[index]
				var at: Vector2 = centre + sheet.emitter_point(index, -1) * WorldSort.ART_SCALE
				var colour: Color = COLOURS.get(kind, Color(1.0, 1.0, 1.0, 0.8))
				var arm: float = 7.0 if COLOURS.has(kind) else 4.0
				draw_line(at - Vector2(arm, 0), at + Vector2(arm, 0), Color.BLACK, 3.0)
				draw_line(at - Vector2(0, arm), at + Vector2(0, arm), Color.BLACK, 3.0)
				draw_line(at - Vector2(arm, 0), at + Vector2(arm, 0), colour, 1.5)
				draw_line(at - Vector2(0, arm), at + Vector2(0, arm), colour, 1.5)
			var stage: int = capture.get("_stage_of")
			for moved: Vector2 in FxPoints.POINTS.get(world.type_ids[type], {}).get(stage, []):
				draw_arc(centre + moved, 5.0, 0.0, TAU, 16, Color.BLACK, 3.0)
				draw_arc(centre + moved, 5.0, 0.0, TAU, 16, Color(0.2, 1.0, 0.3), 1.5)
