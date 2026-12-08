extends Node
## Developer tool (plan row P687e): lifted buildings' shadows on plateau bases of the Highland
## showcase, before (each building's own shadow, drawn from the unsorted page inside the sort) and
## after (its footprint's blob on the sorted page), for the look gate. Six buildings stand on high
## cells near the map's centre: Derrick League's turret, barracks and vehicle factory and Lumen
## Accord's defence, power and factory (footprints 1, 2 and 3 each); the vehicle factory is at hard
## damage. Each mode also prints the frame's draw calls. Not part of the game.
##   xvfb-run -a -s "-screen 0 2000x2000x24" godot --rendering-driver opengl3 \
##     --resolution 1920x1080 --path . res://tools/capture/blob_shadow_capture.tscn \
##     -- --out=<dir> [--zoom=2]
## Writes `blob-<before|after>-z<zoom>.png` and, at zoom 2, one pair per faction.

const MAIN_SCENE: String = "res://scenes/main.tscn"
const SCENARIO: String = "res://data/scenarios/skirmish_highland_showcase.tres"
const BUILDINGS: Array[Array] = [
	[1, "defence_turret", 1],
	[1, "barracks", 2],
	[1, "vehicle_factory", 3],
	[2, "renew_defence", 1],
	[2, "renew_power", 2],
	[2, "renew_factory", 3],
]
const DAMAGED: String = "vehicle_factory"
const HARD_PERCENT: int = 20  ## Of max hp: past the hard-damage stage.
const SETTLE_FRAMES: int = 30

var _out: String = ""
var _zoom: float = 1.0
var _main: Node
var _frames: int = 0
var _placed: Array[Vector2i] = []
var _started: bool = false
var _shots: Array[Array] = []  ## [name, centre, before].
var _shot: int = 0
var _wait: int = 0
var _calls: Dictionary[String, int] = {}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--zoom="):
			_zoom = float(arg.trim_prefix("--zoom="))
	if _out.is_empty():
		print("blob_shadow_capture: pass --out=<dir> after -- to save the shots")
		set_process(false)
		return
	_open(load(SCENARIO) as ScenarioDef)


func _open(scenario: ScenarioDef) -> void:
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	(_main.get_node("MatchRunner") as MatchRunner).scenario = scenario
	(_main.get_node("UnitLayer") as UnitLayer).reveal_enemies = true
	(_main.get_node("BuildingLayer") as BuildingLayer).reveal_enemies = true
	add_child(_main)
	(_main.get_node("FogLayer") as FogLayer).visible = false
	(_main.get_node("MatchRunner") as MatchRunner).paused = true
	_frames = 0


func _process(_delta: float) -> void:
	_frames += 1
	var runner: MatchRunner = _main.get_node("MatchRunner") as MatchRunner
	if _frames == 3 and not _started:
		_started = true
		_place((_main.get_node("WorldSort") as WorldSort).relief, runner.snapshot)
		return
	if _frames == 3:
		_damage(runner.snapshot)
		_plan_shots(runner.snapshot)
	if _frames < SETTLE_FRAMES or _shots.is_empty():
		return
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(_zoom, _zoom)
	camera.centre_on(_shots[_shot][1])
	if _wait == 0:
		_set_mode(runner.snapshot, _shots[_shot][2])
		_wait = 6
		return
	_wait -= 1
	if _wait > 0:
		return
	var name: String = _shots[_shot][0]
	_calls[name] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("blob_shadow_capture: %s, draw calls %d" % [name, _calls[name]])
	_shot += 1
	if _shot >= _shots.size():
		get_tree().quit()


## Finds a spot for each building, nearest the map's centre, whose footprint and a ring of one
## cell round it are high and free, then starts the match again with them spawned there.
func _place(field: ReliefField, snap: MatchSnapshot) -> void:
	var taken: Dictionary[Vector2i, bool] = {}
	var centre: Vector2 = Vector2(snap.map_cols, snap.map_rows) / 2.0
	var scenario: ScenarioDef = (load(SCENARIO) as ScenarioDef).duplicate()
	scenario.spawns = scenario.spawns.duplicate()
	for spec: Array in BUILDINGS:
		var foot: int = spec[2]
		var best: Vector2i = Vector2i(-1, -1)
		for row: int in range(1, snap.map_rows - foot - 1):
			for col: int in range(1, snap.map_cols - foot - 1):
				if not _fits(field, taken, col, row, foot):
					continue
				var mid: Vector2 = Vector2(col, row) + Vector2.ONE * foot / 2.0
				var was: Vector2 = Vector2(best) + Vector2.ONE * foot / 2.0
				if best.x < 0 or mid.distance_to(centre) < was.distance_to(centre):
					best = Vector2i(col, row)
		if best.x < 0:
			push_error("blob_shadow_capture: no high spot for %s" % spec[1])
			get_tree().quit(1)
			return
		for dy: int in range(-1, foot + 1):
			for dx: int in range(-1, foot + 1):
				taken[best + Vector2i(dx, dy)] = true
		var spawn: SpawnDef = SpawnDef.new()
		spawn.owner = spec[0]
		spawn.unit = load("res://data/units/%s.tres" % spec[1])
		spawn.count = 1
		spawn.origin_tile = best
		scenario.spawns.append(spawn)
		_placed.append(best)
		print("blob_shadow_capture: %s at %s" % [spec[1], best])
	_main.queue_free()
	_open(scenario)


func _fits(field: ReliefField, taken: Dictionary, col: int, row: int, foot: int) -> bool:
	for dy: int in range(-1, foot + 1):
		for dx: int in range(-1, foot + 1):
			if taken.has(Vector2i(col + dx, row + dy)):
				return false
			if field.lift_at((col + dx) * 1000 + 500, (row + dy) * 1000 + 500) <= 0:
				return false
	return true


func _damage(snap: MatchSnapshot) -> void:
	for row: int in snap.unit_count():
		if snap.type_ids[snap.type_index[row]] == StringName(DAMAGED):
			snap.hp[row] = snap.type_max_hp[snap.type_index[row]] * HARD_PERCENT / 100
	# The layer reads the stages on a tick; the match is paused, so it is told once here.
	(_main.get_node("BuildingLayer") as BuildingLayer)._note_stages(snap)


## Zoom 1: one frame round all six. Zoom 2: one per faction.
func _plan_shots(_snap: MatchSnapshot) -> void:
	var groups: Array[Array] = [[0, 6, ""]]
	if _zoom >= 2.0:
		groups = [[0, 3, "-derrick"], [3, 6, "-lumen"]]
	for group: Array in groups:
		var sum: Vector2 = Vector2.ZERO
		for at: int in range(group[0], group[1]):
			var foot: int = BUILDINGS[at][2]
			var mid: Vector2 = Vector2(_placed[at]) + Vector2.ONE * foot / 2.0
			sum += IsoProjection.ground_to_px(int(mid.x * 1000), int(mid.y * 1000))
		var centre: Vector2 = sum / float(group[1] - group[0]) + Vector2(0.0, -40.0)
		var z: int = roundi(_zoom)
		_shots.append(["blob-before-z%d%s" % [z, group[2]], centre, true])
		_shots.append(["blob-after-z%d%s" % [z, group[2]], centre, false])


## Each lifted building's shadow: its own frame from the unsorted page (`before`), or its blob.
func _set_mode(snap: MatchSnapshot, before: bool) -> void:
	var sort: WorldSort = _main.get_node("WorldSort") as WorldSort
	var layer: BuildingLayer = _main.get_node("BuildingLayer") as BuildingLayer
	for row: int in snap.unit_count():
		var node: Node2D = layer.building(snap.unit_id[row])
		if node == null or node.get_child_count() == 0:
			continue
		var shadow: Sprite2D = node.get_child(0) as Sprite2D
		if shadow == null or not String(shadow.name).begins_with("Shadow"):
			continue
		var sheet: IsoSheetDef = sort.sheet(snap.type_ids[snap.type_index[row]])
		var foot: int = snap.type_foot_w[snap.type_index[row]]
		if before:
			sort.dress(shadow, sheet, IsoAtlas.SHADOW)
			sort.show_frame(shadow, sheet, IsoAtlas.SHADOW, -1, snap.owner[row])
		else:
			ShadowBlob.dress(sort, shadow, foot, snap.owner[row])
