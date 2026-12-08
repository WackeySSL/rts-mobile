extends Node
## Developer tool (plan row NS20b, proof only): the sell question (the command bar's SellCard) over
## the real battle scene at the floor of ADR 0066, 2 window px per dp. Not part of the game.
##   xvfb-run -a -s "-screen 0 1280x1280x24" godot --rendering-driver opengl3 \
##     --resolution 720x1280 --path . res://tools/capture/sell_capture.tscn -- --out=<dir>

const DPI_2X: int = 320
const SETTLE: int = 30

var _out: String = ""
var _frames: int = 0
var _main: Node


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_out = arg.trim_prefix("--out=") if arg.begins_with("--out=") else _out
	var size: Vector2i = DisplayServer.window_get_size()
	UiScale.set_override(UiMetrics.create("Android", DPI_2X, 1.0, 1.0, size, Rect2i()))
	_main = (load(DevRoutes.MAIN_SCENE) as PackedScene).instantiate()
	var runner: MatchRunner = _main.get_node("MatchRunner")
	runner.scenario = load(DevRoutes.SKIRMISH_DERRICK)
	var opponents: Array[AiDef] = [load(DevRoutes.DUMMY_RENEW) as AiDef]
	runner.opponents = opponents
	add_child(_main)


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 5:
		(_main.get_node("Hud/SellCard") as ConfirmDialog).open()
	if _frames < SETTLE:
		return
	var image: Image = get_viewport().get_texture().get_image()
	var name: String = "sell-%dx%d.png" % [image.get_width(), image.get_height()]
	image.save_png(_out.path_join(name))
	print("sell_capture: ", name)
	get_tree().quit()
