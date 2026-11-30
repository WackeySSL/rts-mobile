extends Node
## Developer tool (P816 look gate, proof branch only): today's oil field in its three stages (back
## row) and the brine art in the same three stages (front row) in the real main scene, fog and HUD
## off. The game does not draw brine yet (P817), so this tool lays the brine SVGs over the brine
## row's cells by hand and swaps that row's wellheads for the brine intake. Saves one shot:
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 \
##     --resolution 2560x1440 --path . res://scenes/dev/brine_shots.tscn -- --out=<file.png>

const MAIN_SCENE: String = "res://scenes/main.tscn"
const FIELDS: String = "res://assets/art/svg/fields/%s.svg"
const STAGES: Array[String] = ["full", "half", "dry"]
const OIL_ROW: int = 3
const BRINE_ROW: int = 9
const COLUMNS: Array[int] = [3, 9, 15]  ## The left column of each 3 x 3 field.
const MAP: Vector2i = Vector2i(22, 15)

var _out: String = ""
var _centre: Vector2i = Vector2i(10, 7)
var _main: Node
var _runner: MatchRunner
var _frames: int = 0
var _step: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--centre="):
			var xy: PackedStringArray = arg.trim_prefix("--centre=").split(",")
			_centre = Vector2i(xy[0].to_int(), xy[1].to_int())
	if _out.is_empty():
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_runner.scenario = _scenario()
	_runner.tick_mode = MatchRunner.TickMode.SYNC
	add_child(_main)
	(_main.get_node("FogLayer") as CanvasItem).visible = false
	(_main.get_node("Hud") as CanvasLayer).visible = false


func _process(_delta: float) -> void:
	_frames += 1
	var snap: MatchSnapshot = _runner.snapshot
	if snap == null or snap.tick < 2:
		return
	if _step == 0:
		_set_amounts()
		_step = 1
		_frames = 0
		return
	if _step == 1 and _frames > 10:
		_runner.paused = true
		_lay_brine()
		var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
		camera.zoom = Vector2.ONE
		camera.centre_on(IsoProjection.cell_centre_px(_centre.x, _centre.y))
		_step = 2
		_frames = 0
		return
	if _step == 2 and _frames > 20:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()


## Full, half and dry by column, in both rows.
func _set_amounts() -> void:
	var world: World = _runner.world
	var most: int = _runner.scenario.rules.ore_cell_max
	for index: int in world.ore_cell.size():
		var x: int = world.ore_cell[index] % MAP.x
		var column: int = COLUMNS.find(x - (x - 3) % 6)
		world.ore_amount[index] = [most, most / 2, most / 6][column]


func _lay_brine() -> void:
	var ground: Node = _main.get_node("GroundLayer")
	var layer: FieldLayer = ground.get("_fields") as FieldLayer
	var props: Node2D = layer.get_node("Props") as Node2D
	var snap: MatchSnapshot = _runner.snapshot
	for index: int in snap.ore_cell.size():
		var cell: int = snap.ore_cell[index]
		var at: Vector2i = Vector2i(cell % MAP.x, cell / MAP.x)
		if at.y < BRINE_ROW:
			continue
		var column: int = COLUMNS.find(at.x - (at.x - 3) % 6)
		layer.set_cell(at, -1)
		var tile: Sprite2D = Sprite2D.new()
		tile.texture = load(FIELDS % ("brine_" + STAGES[column]))
		tile.position = layer.map_to_local(at)
		layer.add_child(tile)
		layer.move_child(tile, 0)
	for cell: int in layer.wellhead_cells():
		var at: Vector2i = Vector2i(cell % MAP.x, cell / MAP.x)
		if at.y < BRINE_ROW:
			continue
		for sprite: Node in props.get_children():
			if (sprite as Sprite2D).position == layer.map_to_local(at):
				(sprite as Sprite2D).visible = false
		for part: Array in [["brine_intake_shadow", Vector2(56, 31)], ["brine_intake", Vector2(56, 88)]]:
			var prop: Sprite2D = Sprite2D.new()
			prop.texture = load(FIELDS % part[0])
			prop.centered = false
			prop.offset = -part[1] / 2.0
			prop.position = layer.map_to_local(at)
			props.add_child(prop)


func _scenario() -> ScenarioDef:
	var map: MapDef = MapDef.new()
	map.terrain = load("res://data/terrain/standard.tres")
	var rows: PackedStringArray = PackedStringArray()
	for y: int in MAP.y:
		var row: String = ""
		for x: int in MAP.x:
			var in_row: bool = (y >= OIL_ROW and y < OIL_ROW + 3) or (y >= BRINE_ROW and y < BRINE_ROW + 3)
			var in_col: bool = false
			for left: int in COLUMNS:
				in_col = in_col or (x >= left and x < left + 3)
			row += "o" if in_row and in_col else "."
		rows.append(row)
	map.rows = rows
	map.field_kinds = PackedStringArray(["oil", "oil", "oil", "oil", "oil", "oil"])
	var s: ScenarioDef = ScenarioDef.new()
	s.map_size_tiles = MAP
	s.map = map
	s.rules = load("res://data/rules.tres")
	s.player_count = 2
	var spawn: SpawnDef = SpawnDef.new()
	spawn.owner = 1
	spawn.unit = load("res://data/units/rifle_squad.tres")
	spawn.count = 1
	spawn.origin_tile = Vector2i(0, 0)
	var other: SpawnDef = spawn.duplicate()
	other.owner = 2
	other.origin_tile = Vector2i(MAP.x - 1, MAP.y - 1)
	s.spawns = [spawn, other]
	s.camera_start_tile = Vector2i(10, 7)
	return s
