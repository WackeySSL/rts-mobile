extends Node
## Dev capture (P817 and P825 look gates, not committed): the game itself draws the fields.

const MAIN_SCENE: String = "res://scenes/main.tscn"

var _out: String = ""
var _scenario: String = ""
var _zoom: float = 1.0
var _centre: Vector2i = Vector2i.ZERO
var _main: Node
var _runner: MatchRunner
var _frames: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--scenario="):
			_scenario = arg.trim_prefix("--scenario=")
		elif arg.begins_with("--zoom="):
			_zoom = arg.trim_prefix("--zoom=").to_float()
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
	_runner.paused = true
	var camera: RtsCamera = _main.get_node("Camera") as RtsCamera
	camera.zoom = Vector2(_zoom, _zoom)
	camera.centre_on(IsoProjection.cell_centre_px(_centre.x, _centre.y))
	if _frames > 40:
		print("zoom ", camera.zoom, " mixed ", snap.ore_mixed, " cap ", snap.ore_cell_max)
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()
