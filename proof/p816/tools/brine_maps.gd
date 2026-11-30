extends Node
## Developer tool (P816 look gate, proof branch only): a shipped skirmish map with its fields laid as
## a cross match would show them (ADR 0061 amendment): a cell is oil or gas (FOSSIL) when
## `(col / n + row / n) % 2 == 0` with `--rule=n` (2 the global 2-cell grid, 1 the single-cell
## chequer), else brine (LITHIUM). One wellhead on a FOSSIL cell and one brine intake on a LITHIUM
## cell a field. The game does not draw brine yet (P817), so the tool lays the brine SVGs over the
## LITHIUM cells by hand. Fog and HUD off; the camera at `--centre=x,y`, zoom 1:
##   xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 --resolution 2560x1440 \
##     --path . res://scenes/dev/brine_maps.tscn -- --scenario=<res> --rule=2 --centre=11,11 --out=<png>

const MAIN_SCENE: String = "res://scenes/main.tscn"
const BRINE: String = "res://assets/art/svg/fields/%s.svg"
const STAGES: Array[String] = ["full", "half", "dry"]

var _out: String = ""
var _scenario: String = ""
var _rule: int = 2
var _centre: Vector2i = Vector2i.ZERO
var _main: Node
var _runner: MatchRunner
var _frames: int = 0
var _laid: bool = false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--scenario="):
			_scenario = arg.trim_prefix("--scenario=")
		elif arg.begins_with("--rule="):
			_rule = arg.trim_prefix("--rule=").to_int()
		elif arg.begins_with("--centre="):
			var xy: PackedStringArray = arg.trim_prefix("--centre=").split(",")
			_centre = Vector2i(xy[0].to_int(), xy[1].to_int())
	if _out.is_empty():
		set_process(false)
		return
	_main = (load(MAIN_SCENE) as PackedScene).instantiate()
	_runner = _main.get_node("MatchRunner") as MatchRunner
	_runner.scenario = load(_scenario)
	for child: Node in _main.get_children():
		if &"reveal_enemies" in child:
			child.set(&"reveal_enemies", true)
	add_child(_main)
	(_main.get_node("FogLayer") as CanvasItem).visible = false
	(_main.get_node("Hud") as CanvasLayer).visible = false


func _process(_delta: float) -> void:
	_frames += 1
	var snap: MatchSnapshot = _runner.snapshot
	if snap == null or snap.tick < 2:
		return
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2.ONE
	camera.centre_on(IsoProjection.cell_centre_px(_centre.x, _centre.y))
	if not _laid:
		_runner.paused = true
		_lay()
		_laid = true
		_frames = 0
		return
	if _frames > 20:
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()


func _fossil(at: Vector2i) -> bool:
	return (at.x / _rule + at.y / _rule) % 2 == 0


func _lay() -> void:
	var layer: FieldLayer = _main.get_node("GroundLayer").get("_fields") as FieldLayer
	var props: Node2D = layer.get_node("Props") as Node2D
	var snap: MatchSnapshot = _runner.snapshot
	var cols: int = _runner.scenario.map.size_tiles().x
	var most: int = _runner.scenario.rules.ore_cell_max
	for index: int in snap.ore_cell.size():
		var at: Vector2i = Vector2i(snap.ore_cell[index] % cols, snap.ore_cell[index] / cols)
		if _fossil(at):
			continue
		layer.set_cell(at, -1)
		var tile: Sprite2D = Sprite2D.new()
		tile.texture = load(BRINE % ("brine_" + STAGES[FieldLayer.stage_of(snap.ore_amount[index], most)]))
		tile.position = layer.map_to_local(at)
		layer.add_child(tile)
		layer.move_child(tile, 0)
	var fields: Array[PackedInt32Array] = layer.fields()
	var heads: PackedInt32Array = layer.wellhead_cells()
	for number: int in fields.size():
		var head: Vector2i = Vector2i(heads[number] % cols, heads[number] / cols)
		var oil: Vector2i = _nearest(fields[number], snap, cols, head, true)
		var brine: Vector2i = _nearest(fields[number], snap, cols, head, false)
		for sprite: Node in props.get_children():
			if (sprite as Sprite2D).position == layer.map_to_local(head):
				(sprite as Sprite2D).position = layer.map_to_local(oil)
		if brine.x < 0:
			continue
		for part: Array in [["brine_intake_shadow", Vector2(56, 31)], ["brine_intake", Vector2(56, 88)]]:
			var prop: Sprite2D = Sprite2D.new()
			prop.texture = load(BRINE % part[0])
			prop.centered = false
			prop.offset = -part[1] / 2.0
			prop.position = layer.map_to_local(brine)
			props.add_child(prop)


## The cell of the field nearest `head` whose kind is FOSSIL (`fossil`) or LITHIUM; (-1, -1) if none.
func _nearest(
	field: PackedInt32Array, snap: MatchSnapshot, cols: int, head: Vector2i, fossil: bool
) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var gap: int = 1 << 30
	for index: int in field:
		var at: Vector2i = Vector2i(snap.ore_cell[index] % cols, snap.ore_cell[index] / cols)
		var d: int = (at - head).length_squared()
		if _fossil(at) == fossil and d < gap:
			gap = d
			best = at
	return best
