class_name FxWarmup
extends Node
## Compiles the FX uber material once per app run, under the loading card (ADR 0059 section 2, plan
## row P770): Compatibility compiles a canvas shader at its first draw, which would be the first
## flame of a match. `DeployCard` calls `start` when it shows. The node draws one pixel of every
## coded mode into a 4 x 4 viewport that updates once, waits two frames for the draw, and frees
## itself. It does nothing under the headless display server, with `reduced` on, or on a second
## call.

const FRAMES: int = 2
const SIDE: int = 4  ## The warm-up port's width and height, px.

static var started: int = 0  ## Warm-ups made this app run (0 or 1).

var _frames: int = 0


## Starts the warm-up under `host` when it is due; returns whether it did.
## `can_draw` is false under the headless display server (tests pass it).
static func start(
	host: Node, reduced: bool, can_draw: bool = DisplayServer.get_name() != "headless"
) -> bool:
	if started > 0 or reduced or not can_draw:
		return false
	started += 1
	host.add_child(FxWarmup.new())
	return true


func _ready() -> void:
	var port: SubViewport = SubViewport.new()
	port.size = Vector2i(SIDE, SIDE)
	port.transparent_bg = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(port)
	var item: Node2D = FxUber.new()
	item.material = FxUber.make_material()
	port.add_child(item)
	item.draw.connect(_paint.bind(item))
	item.queue_redraw()


func _process(_delta: float) -> void:
	_frames += 1
	if _frames >= FRAMES:
		queue_free()


## Every `FxShade.Mode` gets a quad: one pixel each, `SIDE` to a row of the 4 x 4 port.
static func mode_count() -> int:
	return FxShade.Mode.size()


@warning_ignore("integer_division")
func _paint(item: Node2D) -> void:
	for mode: int in mode_count():
		item.draw_rect(Rect2(mode % SIDE, mode / SIDE, 1, 1), FxShade.encode(mode, 0.5, 7, 1.0))
