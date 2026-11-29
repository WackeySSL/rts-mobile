extends Node2D
## SPIKE (FX1, not for merge): a grid of every `FxPaint` code at ages 0 to 1 on the ground colour,
## to tune the looks fast:
##   xvfb-run -a godot --rendering-driver opengl3 --path . --fixed-fps 30 \
##     --write-movie <dir>/p.png \
##     res://scenes/dev/fx1_preview.tscn -- --fx=a
## Columns: age 0, 0.15 ... 0.9. Rows: smoke, soot, dust, steam, fire, glow, blast.

const CELL: float = 150.0
const COLS: int = 7
const CODES: Array[int] = [1, 2, 3, 7, 4, 5, 6]

var _paint: FxPaint
var _frame: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fx="):
			FxLook.route = arg.trim_prefix("--fx=")
	if not FxLook.changed():
		set_process(false)
		return
	RenderingServer.set_default_clear_color(Color8(150, 146, 108))
	_paint = FxPaint.new(self)


func _process(_delta: float) -> void:
	_frame += 1
	_paint.begin(float(_frame) * 1000.0 / 30.0)
	for row: int in CODES.size():
		for col: int in COLS:
			var t: float = float(col) * 0.15
			var size: Vector2 = Vector2(56.0, 56.0)
			if CODES[row] == FxPaint.Code.FIRE:
				size = Vector2(52.0, 68.0)
			var centre: Vector2 = Vector2(80.0 + col * CELL * 0.6, 50.0 + row * 96.0)
			var alpha: float = 1.0 if CODES[row] >= 4 else 0.9 * (1.0 - t * 0.6)
			_paint.quad(
				CODES[row], Rect2(centre - size * 0.5, size), t, float(col) / 7.0, alpha, centre
			)
	if _frame > 12:
		get_tree().quit()
